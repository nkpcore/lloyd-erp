package com.lloyd.attendance.ota

import java.net.URL
import java.util.Locale

/**
 * Pure JVM validator enforcing HTTPS-only allowlisted hosts, standard port,
 * zero encoded path traversal, and exact repository path for github.com.
 */
object OtaUrlValidator {
    private val EXACT_RELEASE_HOSTS = setOf(
        "lloyd-erp-sand.vercel.app",
        "objects.githubusercontent.com",
        "objects.githubassets.com",
        "releases.githubusercontent.com",
        "release-assets.githubusercontent.com",
        "github-releases.githubusercontent.com"
    )

    private const val GITHUB_HOST = "github.com"
    private const val ALLOWED_GITHUB_PATH_PREFIX = "/nkpcore/lloyd-erp/releases/download/"

    fun isAllowedUrl(rawUrl: String?): Boolean {
        if (rawUrl.isNullOrBlank()) return false
        val parsed = try {
            URL(rawUrl.trim())
        } catch (_: Exception) {
            return false
        }
        if (!parsed.protocol.equals("https", ignoreCase = true)) return false
        if (!parsed.userInfo.isNullOrEmpty()) return false
        if (parsed.port != -1 && parsed.port != 443) return false

        val host = parsed.host.lowercase(Locale.ROOT)
        val rawPath = parsed.path ?: ""
        val lowerPath = rawPath.lowercase(Locale.ROOT)

        if (
            rawPath.contains("..") ||
            rawPath.contains("\\") ||
            lowerPath.contains("%2e") ||
            lowerPath.contains("%2f") ||
            lowerPath.contains("%5c")
        ) {
            return false
        }

        if (host == GITHUB_HOST) {
            return rawPath.startsWith(ALLOWED_GITHUB_PATH_PREFIX) && lowerPath.endsWith(".apk")
        }
        if (host == "lloyd-erp-sand.vercel.app") {
            return lowerPath == "/api/ota/download" ||
                lowerPath == "/ota/download" ||
                lowerPath.endsWith(".apk")
        }
        return EXACT_RELEASE_HOSTS.contains(host)
    }

    fun isValidSha256(hash: String?): Boolean {
        if (hash.isNullOrBlank()) return false
        val normalized = hash.trim().lowercase(Locale.ROOT)
        return normalized.length == 64 && normalized.all { it in '0'..'9' || it in 'a'..'f' }
    }
}
