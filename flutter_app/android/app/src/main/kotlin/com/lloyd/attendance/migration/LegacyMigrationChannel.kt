package com.lloyd.attendance.migration

import android.content.Context
import android.util.Base64
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.security.KeyStore
import javax.crypto.Cipher
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

/**
 * One-time migration bridge from Kotlin v1.0.x SharedPreferences + Keystore to Flutter v2.0.0.
 *
 * Safety invariants:
 * 1. Canonical device_id prefers lloyd_telemetry_prefs.telemetry_device_uuid to preserve ban continuity.
 * 2. Never migrates plaintext or legacy encrypted passwords.
 * 3. Decryption failures degrade gracefully (null refresh token) without throwing or wiping device_id.
 * 4. Plaintext personal data prefs are wiped ONLY after Dart explicitly calls acknowledgeMigration().
 */
object LegacyMigrationChannel {
    const val CHANNEL_NAME = "com.lloyd.attendance/legacy_migration"

    private const val MIGRATION_PREFS = "lloyd_v2_migration_state"
    private const val KEY_MIGRATION_DONE = "v2_migration_done"

    private const val LEGACY_APP_PREFS = "lloyd_attendance_secure_prefs"
    private const val LEGACY_VAULT_PREFS = "lloyd_secure_vault"
    private const val LEGACY_TELEMETRY_PREFS = "lloyd_telemetry_prefs"
    private const val LEGACY_BIO_PREFS = "lloyd_biometric_vault_prefs"
    private const val LEGACY_ACCESS_PREFS = "lloyd_fleet_access_prefs"
    private const val LEGACY_KEY_ALIAS = "lloyd_erp_auth_token_key"

    fun register(context: Context, messenger: BinaryMessenger) {
        MethodChannel(messenger, CHANNEL_NAME).setMethodCallHandler { call, result ->
            when (call.method) {
                "readLegacyState" -> result.success(readLegacyState(context))
                "acknowledgeMigration" -> {
                    acknowledgeMigration(context)
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun readLegacyState(context: Context): Map<String, Any?> {
        val statePrefs = context.getSharedPreferences(MIGRATION_PREFS, Context.MODE_PRIVATE)
        if (statePrefs.getBoolean(KEY_MIGRATION_DONE, false)) {
            return mapOf("alreadyMigrated" to true)
        }

        val appPrefs = context.getSharedPreferences(LEGACY_APP_PREFS, Context.MODE_PRIVATE)
        val vaultPrefs = context.getSharedPreferences(LEGACY_VAULT_PREFS, Context.MODE_PRIVATE)
        val telemetryPrefs = context.getSharedPreferences(LEGACY_TELEMETRY_PREFS, Context.MODE_PRIVATE)
        val bioPrefs = context.getSharedPreferences(LEGACY_BIO_PREFS, Context.MODE_PRIVATE)
        val accessPrefs = context.getSharedPreferences(LEGACY_ACCESS_PREFS, Context.MODE_PRIVATE)

        val hasAnyLegacy = appPrefs.all.isNotEmpty() ||
            vaultPrefs.all.isNotEmpty() ||
            telemetryPrefs.all.isNotEmpty() ||
            accessPrefs.all.isNotEmpty()

        if (!hasAnyLegacy) {
            return mapOf("alreadyMigrated" to false, "hasLegacyData" to false)
        }

        // Ban/fleet continuity: telemetry_device_uuid MUST take precedence over login device_id.
        val canonicalDeviceId = telemetryPrefs.getString("telemetry_device_uuid", null)?.takeIf { it.isNotBlank() }
            ?: appPrefs.getString("device_id", null)?.takeIf { it.isNotBlank() }

        val refreshToken = decryptLegacyRefreshToken(
            vaultPrefs.getString("enc_r_token", null),
            vaultPrefs.getString("enc_iv", null)
        )

        val verifiedStudentId = vaultPrefs.getInt("verified_student_id", 0)
            .takeIf { it > 0 }
            ?: appPrefs.getInt("student_id", 0)

        val seenSet = mutableSetOf<String>().apply {
            appPrefs.getStringSet("seen_attendance_ids_set", emptySet())?.let { addAll(it) }
            appPrefs.getStringSet("detected_attendance_ids_set", emptySet())?.let { addAll(it) }
        }
        val deliveredSet = appPrefs.getStringSet("delivered_attendance_ids_set", emptySet())
            ?.toList()
            ?: emptyList()

        return mapOf(
            "alreadyMigrated" to false,
            "hasLegacyData" to true,
            "canonicalDeviceId" to canonicalDeviceId,
            "refreshToken" to refreshToken,
            "verifiedStudentId" to verifiedStudentId,
            "username" to appPrefs.getString("username", ""),
            "selectedSection" to appPrefs.getString("selected_section", ""),
            "notificationEnabled" to appPrefs.getBoolean("notification_enabled", true),
            "onboardingCompleted" to appPrefs.getBoolean("onboarding_completed", false),
            "lastDismissedUpdateVersion" to appPrefs.getString("last_dismissed_update_version", ""),
            "bootstrapComplete" to (
                appPrefs.getBoolean("bootstrap_complete", false) ||
                    appPrefs.getBoolean("initialized_attendance_history", false)
                ),
            "bootstrapTimestamp" to appPrefs.getLong("bootstrap_timestamp", 0L),
            "lastEmptyBootstrapAttempt" to appPrefs.getLong("last_empty_bootstrap_attempt", 0L),
            "lastSeenAttendanceId" to appPrefs.getLong("last_seen_attendance_id", 0L),
            "seenAttendanceIds" to seenSet.toList(),
            "deliveredAttendanceIds" to deliveredSet,
            "notificationEventsJson" to appPrefs.getString("notification_events_log", "[]"),
            "appLockEnabled" to bioPrefs.getBoolean("vault_app_lock_enabled", false),
            "biometricLoginEnabled" to bioPrefs.getBoolean("vault_bio_login_enabled", false),
            "cachedFleetConfig" to accessPrefs.getString("cached_fleet_config", null),
            "localBannedDevices" to (accessPrefs.getStringSet("local_banned_devices_set", emptySet())?.toList() ?: emptyList()),
            "localBannedStudents" to (accessPrefs.getStringSet("local_banned_students_set", emptySet())?.toList() ?: emptyList())
        )
    }

    private fun decryptLegacyRefreshToken(cipherB64: String?, ivB64: String?): String? {
        if (cipherB64.isNullOrBlank() || ivB64.isNullOrBlank()) return null
        return try {
            val keyStore = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
            val entry = keyStore.getEntry(LEGACY_KEY_ALIAS, null) as? KeyStore.SecretKeyEntry ?: return null
            val secretKey: SecretKey = entry.secretKey
            val cipher = Cipher.getInstance("AES/GCM/NoPadding")
            val iv = Base64.decode(ivB64, Base64.NO_WRAP)
            cipher.init(Cipher.DECRYPT_MODE, secretKey, GCMParameterSpec(128, iv))
            val decoded = cipher.doFinal(Base64.decode(cipherB64, Base64.NO_WRAP))
            String(decoded, Charsets.UTF_8).takeIf { it.isNotBlank() }
        } catch (_: Exception) {
            null
        }
    }

    private fun acknowledgeMigration(context: Context) {
        val statePrefs = context.getSharedPreferences(MIGRATION_PREFS, Context.MODE_PRIVATE)
        statePrefs.edit().putBoolean(KEY_MIGRATION_DONE, true).commit()

        // Wipe legacy unencrypted personal data blobs AND migrated vault secrets while keeping migration marker & ban sets.
        context.getSharedPreferences(LEGACY_APP_PREFS, Context.MODE_PRIVATE).edit()
            .remove("username")
            .remove("user_profile")
            .remove("cached_stats")
            .remove("monthly_json")
            .remove("weekly_json")
            .remove("attendance_logs_json")
            .remove("last_good_subject_model")
            .remove("notification_events_log")
            .commit()

        context.getSharedPreferences(LEGACY_VAULT_PREFS, Context.MODE_PRIVATE).edit()
            .remove("enc_r_token")
            .remove("enc_iv")
            .remove("verified_student_id")
            .commit()
    }
}
