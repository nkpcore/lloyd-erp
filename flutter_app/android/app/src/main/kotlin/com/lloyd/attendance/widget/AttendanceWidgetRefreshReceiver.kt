package com.lloyd.attendance.widget

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/**
 * Unexported signature-protected receiver handling widget refresh taps.
 * Re-renders the latest synced snapshot safely inside goAsync().
 */
class AttendanceWidgetRefreshReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context?, intent: Intent?) {
        if (context == null || intent == null) return
        if (intent.action != AttendanceWidgetProvider.ACTION_REFRESH_WIDGET) return
        val pkg = intent.`package` ?: return
        if (pkg != context.packageName) return

        val pendingResult = goAsync()
        try {
            AttendanceWidgetProvider.updateAll(context)
        } finally {
            pendingResult.finish()
        }
    }
}
