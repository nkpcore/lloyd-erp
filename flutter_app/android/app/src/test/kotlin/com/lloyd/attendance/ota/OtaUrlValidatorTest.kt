package com.lloyd.attendance.ota

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class OtaUrlValidatorTest {
    @Test
    fun acceptsExpectedHttpsReleaseUrls() {
        assertTrue(OtaUrlValidator.isAllowedUrl("https://lloyd-erp-sand.vercel.app/api/ota/download"))
        assertTrue(OtaUrlValidator.isAllowedUrl("https://github.com/nkpcore/lloyd-erp/releases/download/v2.0.0/LloydAttendance-v2.0.0.apk"))
        assertTrue(OtaUrlValidator.isAllowedUrl("https://objects.githubusercontent.com/github-production-release-asset/123"))
        assertTrue(OtaUrlValidator.isAllowedUrl("https://releases.githubusercontent.com/asset/123"))
        assertTrue(OtaUrlValidator.isAllowedUrl("https://release-assets.githubusercontent.com/github-production-release-asset/123"))
    }

    @Test
    fun rejectsSubstringBypassHttpOtherReposAndPathTraversal() {
        assertFalse(OtaUrlValidator.isAllowedUrl("https://evil.com/?github.com/nkpcore/lloyd-erp/releases/"))
        assertFalse(OtaUrlValidator.isAllowedUrl("https://github.com/attacker/other-repo/releases/download/v1/app.apk"))
        assertFalse(OtaUrlValidator.isAllowedUrl("https://github.com/nkpcore/lloyd-erp/releases/../blob/main/foo.apk"))
        assertFalse(OtaUrlValidator.isAllowedUrl("https://github.com/nkpcore/lloyd-erp/releases/%2e%2e/blob/main/foo.apk"))
        assertFalse(OtaUrlValidator.isAllowedUrl("https://github.com:8443/nkpcore/lloyd-erp/releases/download/v2/a.apk"))
        assertFalse(OtaUrlValidator.isAllowedUrl("https://github.com/nkpcore/lloyd-erp/releases/download%2fv2/a.apk"))
        assertFalse(OtaUrlValidator.isAllowedUrl("https://github.com/nkpcore/lloyd-erp/releases/..\\a.apk"))
        assertFalse(OtaUrlValidator.isAllowedUrl("http://lloyd-erp-sand.vercel.app/api/ota/download"))
        assertFalse(OtaUrlValidator.isAllowedUrl("https://user:pass@github.com/nkpcore/lloyd-erp/releases/download/v2/a.apk"))
        assertFalse(OtaUrlValidator.isAllowedUrl("https://github.com/nkpcore/lloyd-erp/releases/tag/v2.0.0"))
        assertFalse(OtaUrlValidator.isAllowedUrl("https://github.com/nkpcore/lloyd-erp/releases/download/v2.0.0/notes.txt"))
        assertFalse(OtaUrlValidator.isAllowedUrl("https://lloyd-erp-sand.vercel.app/admin"))
        assertFalse(OtaUrlValidator.isAllowedUrl("https://github.com.evil.com/nkpcore/lloyd-erp/releases/"))
        assertFalse(OtaUrlValidator.isAllowedUrl(""))
        assertFalse(OtaUrlValidator.isAllowedUrl(null))
    }

    @Test
    fun validatesSha256HexStrictly() {
        assertTrue(OtaUrlValidator.isValidSha256("966c0caddc2e1e4ceda4e7835dc3d2d76f94c31a8ba13b5600550c15d3038406"))
        assertTrue(OtaUrlValidator.isValidSha256("966C0CADDC2E1E4CEDA4E7835DC3D2D76F94C31A8BA13B5600550C15D3038406"))
        assertFalse(OtaUrlValidator.isValidSha256("short"))
        assertFalse(OtaUrlValidator.isValidSha256("z".repeat(64)))
        assertFalse(OtaUrlValidator.isValidSha256(null))
    }
}
