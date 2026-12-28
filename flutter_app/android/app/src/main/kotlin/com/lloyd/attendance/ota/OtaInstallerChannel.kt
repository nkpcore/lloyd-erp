package com.lloyd.attendance.ota

import android.app.Activity
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageInstaller
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileInputStream
import java.io.FileOutputStream
import java.lang.ref.WeakReference
import java.security.MessageDigest
import java.util.Locale
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicBoolean
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import okhttp3.OkHttpClient
import okhttp3.Request
import okhttp3.Response

/**
 * Hardened native APK downloader & installer:
 * - Strict HTTPS host+path allowlist checked BEFORE connecting on initial URL and every redirect hop.
 * - Single-flight download guard (AtomicBoolean) prevents concurrent writes to the .part file.
 * - Mandatory SHA-256 verification (fail-closed if hash missing or mismatched).
 * - Dynamic signing certificate pinning against running app signer certs.
 * - Size limit (80 MB for v2.0.0+ future updates), throttled UI progress, WeakReference<Activity>.
 */
object OtaInstallerChannel {
    const val CHANNEL_NAME = "com.lloyd.attendance/ota"
    const val ACTION_INSTALL_RESULT = "com.lloyd.attendance.ACTION_OTA_INSTALL_RESULT"
    const val EXTRA_APK_PATH = "com.lloyd.attendance.EXTRA_OTA_APK_PATH"
    private const val MAX_APK_BYTES = 80L * 1024L * 1024L
    private const val MAX_REDIRECTS = 5
    private const val PROGRESS_INTERVAL_MS = 150L

    private val downloadInFlight = AtomicBoolean(false)
    private val scope = CoroutineScope(Dispatchers.IO + SupervisorJob())
    private val mainHandler = Handler(Looper.getMainLooper())
    @Volatile
    private var channelRef: WeakReference<MethodChannel>? = null

    // Disable automatic redirects so disallowed targets are rejected BEFORE DNS/TCP/TLS connect.
    private val client = OkHttpClient.Builder()
        .connectTimeout(15, TimeUnit.SECONDS)
        .readTimeout(30, TimeUnit.SECONDS)
        .followRedirects(false)
        .followSslRedirects(false)
        .build()

    fun register(activity: Activity, messenger: BinaryMessenger) {
        val activityRef = WeakReference(activity)
        val appContext = activity.applicationContext
        val channel = MethodChannel(messenger, CHANNEL_NAME)
        channelRef = WeakReference(channel)
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "downloadAndInstall" -> {
                    val downloadUrl = call.argument<String>("downloadUrl")
                    val expectedSha256 = call.argument<String>("expectedSha256")
                    if (!OtaUrlValidator.isAllowedUrl(downloadUrl)) {
                        result.error("INVALID_URL", "Update URL is not from an allowed HTTPS release host.", null)
                        return@setMethodCallHandler
                    }
                    if (!OtaUrlValidator.isValidSha256(expectedSha256)) {
                        result.error("MISSING_HASH", "Update checksum missing or invalid; refusing unverified APK.", null)
                        return@setMethodCallHandler
                    }
                    if (!downloadInFlight.compareAndSet(false, true)) {
                        result.error("OTA_BUSY", "An update download is already in progress.", null)
                        return@setMethodCallHandler
                    }

                    scope.launch {
                        try {
                            val apkFile = downloadAndVerify(
                                context = appContext,
                                downloadUrl = downloadUrl!!.trim(),
                                expectedSha256 = expectedSha256!!.trim().lowercase(Locale.ROOT)
                            ) { progress ->
                                activityRef.get()?.runOnUiThread {
                                    channel.invokeMethod("onProgress", progress)
                                }
                            }
                            withContext(Dispatchers.Main) {
                                val target = activityRef.get() ?: appContext
                                val status = promptInstall(target, apkFile)
                                result.success(status)
                            }
                        } catch (e: Exception) {
                            withContext(Dispatchers.Main) {
                                result.error("OTA_FAILED", e.message ?: "Update download failed.", null)
                            }
                        } finally {
                            downloadInFlight.set(false)
                        }
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun openValidatedResponse(initialUrl: String): Response {
        var currentUrl = initialUrl
        repeat(MAX_REDIRECTS + 1) { hop ->
            if (!OtaUrlValidator.isAllowedUrl(currentUrl)) {
                throw SecurityException("Blocked disallowed OTA host/path")
            }
            val request = Request.Builder()
                .url(currentUrl)
                .header("User-Agent", "LloydERP-Android/2.0.0")
                .build()
            val response = client.newCall(request).execute()
            if (response.isRedirect) {
                val location = response.header("Location")
                val resolved = location?.let { response.request.url.resolve(it)?.toString() }
                response.close()
                if (resolved.isNullOrBlank() || hop >= MAX_REDIRECTS) {
                    throw SecurityException("Invalid or excessive OTA redirect.")
                }
                currentUrl = resolved
            } else {
                return response
            }
        }
        throw SecurityException("Exceeded maximum OTA redirect hops.")
    }

    private fun downloadAndVerify(
        context: Context,
        downloadUrl: String,
        expectedSha256: String,
        onProgress: (Double) -> Unit
    ): File {
        val updatesDir = File(context.cacheDir, "updates").apply { mkdirs() }
        val finalFile = File(updatesDir, "LloydAttendance-update.apk")
        val partFile = File(updatesDir, "LloydAttendance-update.apk.part")
        partFile.delete()

        val digest = MessageDigest.getInstance("SHA-256")
        try {
            openValidatedResponse(downloadUrl).use { response ->
                if (!response.isSuccessful) {
                    throw IllegalStateException("Download failed (HTTP ${response.code}).")
                }
                val body = response.body ?: throw IllegalStateException("Empty download body.")
                val totalLength = body.contentLength()
                if (totalLength > MAX_APK_BYTES) {
                    throw IllegalStateException("Update file exceeds 80 MB safety limit.")
                }

                var downloaded = 0L
                var lastReportMs = 0L
                var lastReportPct = -1
                body.byteStream().use { input ->
                    FileOutputStream(partFile).use { output ->
                        val buffer = ByteArray(16 * 1024)
                        while (true) {
                            val read = input.read(buffer)
                            if (read == -1) break
                            downloaded += read
                            if (downloaded > MAX_APK_BYTES) {
                                throw IllegalStateException("Update file exceeded 80 MB safety limit.")
                            }
                            output.write(buffer, 0, read)
                            digest.update(buffer, 0, read)
                            if (totalLength > 0) {
                                val fraction = (downloaded.toDouble() / totalLength.toDouble()).coerceIn(0.0, 1.0)
                                val pct = (fraction * 100).toInt()
                                val now = System.currentTimeMillis()
                                if (pct >= 100 || pct > lastReportPct && (now - lastReportMs) >= PROGRESS_INTERVAL_MS) {
                                    lastReportMs = now
                                    lastReportPct = pct
                                    onProgress(fraction)
                                }
                            }
                        }
                        output.flush()
                    }
                }
            }

            val actualHash = digest.digest().joinToString("") { "%02x".format(Locale.ROOT, it) }
            if (actualHash != expectedSha256) {
                throw SecurityException("SHA-256 checksum mismatch; update discarded.")
            }

            if (!verifyApkSigningCertMatches(context, partFile)) {
                throw SecurityException("Update signature does not match installed app.")
            }

            finalFile.delete()
            if (!partFile.renameTo(finalFile)) {
                partFile.copyTo(finalFile, overwrite = true)
                partFile.delete()
            }
            return finalFile
        } catch (e: Exception) {
            partFile.delete()
            throw e
        }
    }

    private fun verifyApkSigningCertMatches(context: Context, apkFile: File): Boolean {
        return try {
            val pm = context.packageManager
            val installedCerts = getCertDigestsForPackage(pm, context.packageName)
            val archiveCerts = getCertDigestsForArchive(pm, apkFile.absolutePath)
            installedCerts.isNotEmpty() && archiveCerts.isNotEmpty() && installedCerts.intersect(archiveCerts).isNotEmpty()
        } catch (_: Exception) {
            false
        }
    }

    @Suppress("DEPRECATION")
    private fun getCertDigestsForPackage(pm: PackageManager, packageName: String): Set<String> {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            val info = pm.getPackageInfo(packageName, PackageManager.GET_SIGNING_CERTIFICATES)
            val signers = info.signingInfo?.apkContentsSigners ?: emptyArray()
            signers.map { sha256Hex(it.toByteArray()) }.toSet()
        } else {
            val info = pm.getPackageInfo(packageName, PackageManager.GET_SIGNATURES)
            (info.signatures ?: emptyArray()).map { sha256Hex(it.toByteArray()) }.toSet()
        }
    }

    @Suppress("DEPRECATION")
    private fun getCertDigestsForArchive(pm: PackageManager, archivePath: String): Set<String> {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            val info = pm.getPackageArchiveInfo(archivePath, PackageManager.GET_SIGNING_CERTIFICATES) ?: return emptySet()
            val signers = info.signingInfo?.apkContentsSigners ?: emptyArray()
            signers.map { sha256Hex(it.toByteArray()) }.toSet()
        } else {
            val info = pm.getPackageArchiveInfo(archivePath, PackageManager.GET_SIGNATURES) ?: return emptySet()
            (info.signatures ?: emptyArray()).map { sha256Hex(it.toByteArray()) }.toSet()
        }
    }

    private fun sha256Hex(bytes: ByteArray): String =
        MessageDigest.getInstance("SHA-256").digest(bytes).joinToString("") { "%02x".format(Locale.ROOT, it) }

    fun notifyInstallStatus(status: String, message: String?) {
        val ch = channelRef?.get() ?: return
        mainHandler.post {
            val payload = hashMapOf<String, Any?>("status" to status)
            if (message != null) payload["message"] = message
            try {
                ch.invokeMethod("onInstallStatus", payload)
            } catch (_: Exception) {
                // Engine may have detached while PackageInstaller finished.
            }
        }
    }

    fun launchFallbackFromReceiver(context: Context, stagedPath: String?) {
        val file = stagedPath?.takeIf { it.isNotBlank() }?.let(::File)?.takeIf { it.isFile }
        if (file == null) {
            notifyInstallStatus("failed", "Update confirmation could not be opened.")
            return
        }
        try {
            launchActionViewFallback(context, file)
            notifyInstallStatus("pending_user_action", null)
        } catch (_: Exception) {
            notifyInstallStatus("failed", "Unable to open installer prompt.")
        }
    }

    private fun promptInstall(context: Context, apkFile: File): String {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && !context.packageManager.canRequestPackageInstalls()) {
            val settingsIntent = Intent(
                Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                Uri.parse("package:${context.packageName}")
            ).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            context.startActivity(settingsIntent)
            return "permission_required"
        }

        return try {
            commitPackageInstallerSession(context, apkFile)
        } catch (_: Exception) {
            launchActionViewFallback(context, apkFile)
            "started"
        }
    }

    private fun commitPackageInstallerSession(context: Context, apkFile: File): String {
        val installer = context.packageManager.packageInstaller
        val params = PackageInstaller.SessionParams(PackageInstaller.SessionParams.MODE_FULL_INSTALL).apply {
            setAppPackageName(context.packageName)
            setSize(apkFile.length())
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                setRequireUserAction(PackageInstaller.SessionParams.USER_ACTION_NOT_REQUIRED)
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                setPackageSource(PackageInstaller.PACKAGE_SOURCE_DOWNLOADED_FILE)
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                setRequestUpdateOwnership(true)
            }
        }

        val sessionId = installer.createSession(params)
        var session: PackageInstaller.Session? = null
        try {
            session = installer.openSession(sessionId)
            session.openWrite("lloyd_update.apk", 0, apkFile.length()).use { out ->
                FileInputStream(apkFile).use { input ->
                    val buf = ByteArray(64 * 1024)
                    while (true) {
                        val read = input.read(buf)
                        if (read == -1) break
                        out.write(buf, 0, read)
                    }
                }
                session.fsync(out)
            }

            // Explicit intent targeting our non-exported receiver (required with FLAG_MUTABLE on API 34+).
            val callbackIntent = Intent(context, OtaInstallResultReceiver::class.java).apply {
                action = ACTION_INSTALL_RESULT
                `package` = context.packageName
                putExtra(EXTRA_APK_PATH, apkFile.absolutePath)
            }
            val flags = PendingIntent.FLAG_UPDATE_CURRENT or
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) PendingIntent.FLAG_MUTABLE else 0
            val pendingIntent = PendingIntent.getBroadcast(context, sessionId, callbackIntent, flags)
            session.commit(pendingIntent.intentSender)
            return "session_committed"
        } catch (e: Exception) {
            try {
                installer.abandonSession(sessionId)
            } catch (_: Exception) {
                // Best effort cleanup.
            }
            throw e
        } finally {
            try {
                session?.close()
            } catch (_: Exception) {
                // Ignore close error after commit/abandon.
            }
        }
    }

    private fun launchActionViewFallback(context: Context, apkFile: File) {
        val uri = FileProvider.getUriForFile(context, "${context.packageName}.fileprovider", apkFile)
        val installIntent = Intent(Intent.ACTION_VIEW).apply {
            setDataAndType(uri, "application/vnd.android.package-archive")
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        context.startActivity(installIntent)
    }
}
