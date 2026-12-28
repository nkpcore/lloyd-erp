package com.lloyd.attendance.auth

import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.MethodChannel.MethodCallHandler
import io.flutter.plugin.common.MethodChannel.Result
import java.util.UUID
import java.util.concurrent.atomic.AtomicReference
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withContext

/**
 * Registered as a proper FlutterPlugin so BOTH MainActivity's FlutterEngine AND
 * WorkManager's headless FlutterEngine share the same process-wide mutex via
 * GeneratedPluginRegistrant. Always replies on Dispatchers.Main (@UiThread).
 */
class AuthLockPlugin : FlutterPlugin, MethodCallHandler {
    private var channel: MethodChannel? = null

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel = MethodChannel(binding.binaryMessenger, CHANNEL_NAME).apply {
            setMethodCallHandler(this@AuthLockPlugin)
        }
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel?.setMethodCallHandler(null)
        channel = null
    }

    override fun onMethodCall(call: MethodCall, result: Result) {
        when (call.method) {
            "acquire" -> {
                val timeoutMs = (call.argument<Number>("timeoutMs")?.toLong() ?: 15_000L)
                    .coerceIn(1_000L, 45_000L)
                scope.launch {
                    val token = acquireWithTimeout(timeoutMs)
                    withContext(Dispatchers.Main) {
                        result.success(token)
                    }
                }
            }
            "release" -> {
                val token = call.argument<String>("token")
                result.success(release(token))
            }
            else -> result.notImplemented()
        }
    }

    companion object {
        const val CHANNEL_NAME = "com.lloyd.attendance/auth_lock"
        // Must exceed Dio total timeout (15s connect + 25s receive = 40s).
        private const val MAX_LEASE_MS = 50_000L

        private val mutex = Mutex()
        private val holderToken = AtomicReference<String?>(null)
        private val holderSinceMs = AtomicReference<Long>(0L)
        private val scope = CoroutineScope(Dispatchers.Default + SupervisorJob())

        private suspend fun acquireWithTimeout(timeoutMs: Long): String? {
            val deadline = System.currentTimeMillis() + timeoutMs
            while (System.currentTimeMillis() < deadline) {
                val acquired = mutex.withLock {
                    val now = System.currentTimeMillis()
                    val existing = holderToken.get()
                    val expired = existing != null && (now - holderSinceMs.get()) > MAX_LEASE_MS
                    if (existing == null || expired) {
                        val lease = UUID.randomUUID().toString()
                        holderToken.set(lease)
                        holderSinceMs.set(now)
                        lease
                    } else {
                        null
                    }
                }
                if (acquired != null) return acquired
                delay(100L)
            }
            return null
        }

        private fun release(token: String?): Boolean {
            if (token.isNullOrBlank()) return false
            return if (holderToken.compareAndSet(token, null)) {
                holderSinceMs.set(0L)
                true
            } else {
                false
            }
        }
    }
}
