package com.lloyd.attendance.ota

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageInstaller
import android.os.Build
import java.io.File

/**
 * Receives explicit PackageInstaller commit results for self-updates.
 * - On STATUS_PENDING_USER_ACTION: launches the OS confirmation intent immediately.
 * - On STATUS_SUCCESS / terminal failures: cleans up staged APK and notifies Flutter if attached.
 */
class OtaInstallResultReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        if (intent == null || intent.action != OtaInstallerChannel.ACTION_INSTALL_RESULT) return

        val status = intent.getIntExtra(PackageInstaller.EXTRA_STATUS, PackageInstaller.STATUS_FAILURE)
        val message = intent.getStringExtra(PackageInstaller.EXTRA_STATUS_MESSAGE)
        val stagedPath = intent.getStringExtra(OtaInstallerChannel.EXTRA_APK_PATH)

        when (status) {
            PackageInstaller.STATUS_PENDING_USER_ACTION -> {
                val confirmIntent: Intent? = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                    intent.getParcelableExtra(Intent.EXTRA_INTENT, Intent::class.java)
                } else {
                    @Suppress("DEPRECATION")
                    intent.getParcelableExtra(Intent.EXTRA_INTENT)
                }
                if (confirmIntent != null) {
                    try {
                        confirmIntent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        context.startActivity(confirmIntent)
                        OtaInstallerChannel.notifyInstallStatus("pending_user_action", null)
                    } catch (_: Exception) {
                        OtaInstallerChannel.launchFallbackFromReceiver(context, stagedPath)
                    }
                } else {
                    OtaInstallerChannel.launchFallbackFromReceiver(context, stagedPath)
                }
            }

            PackageInstaller.STATUS_SUCCESS -> {
                if (!stagedPath.isNullOrBlank()) {
                    File(stagedPath).delete()
                }
                OtaInstallerChannel.notifyInstallStatus("success", null)
            }

            else -> {
                if (!stagedPath.isNullOrBlank()) {
                    File(stagedPath).delete()
                }
                OtaInstallerChannel.notifyInstallStatus(
                    "failed",
                    message?.takeIf { it.isNotBlank() } ?: "Update installation failed (status $status)."
                )
            }
        }
    }
}
