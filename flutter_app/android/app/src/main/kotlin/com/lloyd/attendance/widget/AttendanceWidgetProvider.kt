package com.lloyd.attendance.widget

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.RectF
import android.view.View
import android.widget.RemoteViews
import com.lloyd.attendance.MainActivity
import com.lloyd.attendance.R

/**
 * Minimal 2x2 / 3x1 glass-gradient capsule home widget.
 * Displays ONLY crisp tabular %, micro status dot, optional goal-notched slim bar,
 * and a tiny refresh button. Zero clutter.
 */
class AttendanceWidgetProvider : AppWidgetProvider() {

    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
        val pendingResult = goAsync()
        try {
            for (appWidgetId in appWidgetIds) {
                appWidgetManager.updateAppWidget(appWidgetId, buildViews(context))
            }
        } finally {
            pendingResult.finish()
        }
    }

    private data class MiniPalette(
        val bgRes: Int,
        val ink: Int,
        val track: Int,
        val pin: Int,
        val healthy: Int,
        val borderline: Int,
        val critical: Int,
        val unrecorded: Int
    )

    companion object {
        const val ACTION_REFRESH_WIDGET = "com.lloyd.attendance.ACTION_REFRESH_WIDGET"
        const val HOME_WIDGET_PREFS = "HomeWidgetPreferences"

        fun updateAll(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(ComponentName(context, AttendanceWidgetProvider::class.java))
            if (ids.isEmpty()) return
            val views = buildViews(context)
            for (id in ids) {
                manager.updateAppWidget(id, views)
            }
        }

        private fun paletteFor(tint: String): MiniPalette = when (tint) {
            "mint" -> MiniPalette(
                bgRes = R.drawable.mini_widget_mint,
                ink = Color.parseColor("#132D26"),
                track = Color.parseColor("#33132D26"),
                pin = Color.parseColor("#132D26"),
                healthy = Color.parseColor("#176455"),
                borderline = Color.parseColor("#9B510A"),
                critical = Color.parseColor("#B32D2D"),
                unrecorded = Color.parseColor("#546B65")
            )
            "amber" -> MiniPalette(
                bgRes = R.drawable.mini_widget_amber,
                ink = Color.parseColor("#332306"),
                track = Color.parseColor("#30332306"),
                pin = Color.parseColor("#332306"),
                healthy = Color.parseColor("#1A6655"),
                borderline = Color.parseColor("#9A4F07"),
                critical = Color.parseColor("#B22929"),
                unrecorded = Color.parseColor("#755E34")
            )
            "sky" -> MiniPalette(
                bgRes = R.drawable.mini_widget_sky,
                ink = Color.parseColor("#16233E"),
                track = Color.parseColor("#2E16233E"),
                pin = Color.parseColor("#16233E"),
                healthy = Color.parseColor("#1B6456"),
                borderline = Color.parseColor("#A15308"),
                critical = Color.parseColor("#B62E2E"),
                unrecorded = Color.parseColor("#596885")
            )
            "obsidian" -> MiniPalette(
                bgRes = R.drawable.mini_widget_obsidian,
                ink = Color.parseColor("#F4F1EC"),
                track = Color.parseColor("#38FFFFFF"),
                pin = Color.parseColor("#F4F1EC"),
                healthy = Color.parseColor("#7FD1B9"),
                borderline = Color.parseColor("#F2C16D"),
                critical = Color.parseColor("#F2928E"),
                unrecorded = Color.parseColor("#A8A29A")
            )
            else -> MiniPalette(
                bgRes = R.drawable.mini_widget_pearl,
                ink = Color.parseColor("#201F1C"),
                track = Color.parseColor("#2B201F1C"),
                pin = Color.parseColor("#201F1C"),
                healthy = Color.parseColor("#1F6F60"),
                borderline = Color.parseColor("#B45309"),
                critical = Color.parseColor("#C13535"),
                unrecorded = Color.parseColor("#676E78")
            )
        }

        private fun dotBitmap(color: Int, density: Float): Bitmap {
            val s = (10f * density).toInt().coerceAtLeast(18)
            val bmp = Bitmap.createBitmap(s, s, Bitmap.Config.ARGB_8888)
            val c = Canvas(bmp)
            c.drawCircle(s / 2f, s / 2f, s * 0.42f, Paint(Paint.ANTI_ALIAS_FLAG).apply { this.color = color })
            return bmp
        }

        private fun barBitmap(
            pct: Int,
            goal: Int,
            hasData: Boolean,
            fillColor: Int,
            trackColor: Int,
            pinColor: Int,
            density: Float
        ): Bitmap {
            val w = (190f * density).toInt().coerceAtLeast(240)
            val h = (8f * density).toInt().coerceAtLeast(14)
            val bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
            val c = Canvas(bmp)
            val top = h * 0.25f
            val bottom = h * 0.75f
            val r = (bottom - top) / 2f
            c.drawRoundRect(RectF(0f, top, w.toFloat(), bottom), r, r, Paint(Paint.ANTI_ALIAS_FLAG).apply { color = trackColor })
            if (hasData && pct > 0) {
                val fillW = (w * (pct.coerceIn(0, 100) / 100f)).coerceAtLeast(h * 0.5f)
                c.drawRoundRect(RectF(0f, top, fillW, bottom), r, r, Paint(Paint.ANTI_ALIAS_FLAG).apply { color = fillColor })
            }
            val gx = (w * (goal.coerceIn(0, 100) / 100f)).coerceIn(3f, w - 3f)
            c.drawLine(
                gx,
                0f,
                gx,
                h.toFloat(),
                Paint(Paint.ANTI_ALIAS_FLAG).apply {
                    color = pinColor
                    strokeWidth = density * 1.8f
                    strokeCap = Paint.Cap.ROUND
                }
            )
            return bmp
        }

        private fun buildViews(context: Context): RemoteViews {
            val prefs = context.getSharedPreferences(HOME_WIDGET_PREFS, Context.MODE_PRIVATE)
            val density = context.resources.displayMetrics.density
            val tint = prefs.getString("mini_widget_tint", "pearl") ?: "pearl"
            val showDot = prefs.getBoolean("mini_widget_show_dot", true)
            val showBar = prefs.getBoolean("mini_widget_show_bar", true)
            val showRefresh = prefs.getBoolean("mini_widget_show_refresh", true)
            val showDecimal = prefs.getBoolean("mini_widget_show_decimal", false)

            val progressPct = prefs.getInt("widget_progress_pct", 0).coerceIn(0, 100)
            val goalPct = prefs.getInt("goal_pct", 75).coerceIn(0, 100)
            val rawPct = prefs.getString("percentage_display", null)?.takeIf { it.isNotBlank() } ?: "--.-%"
            val hasData = rawPct != "--.-%"
            val displayPct = if (!hasData) {
                "--%"
            } else if (showDecimal) {
                rawPct
            } else {
                "$progressPct%"
            }
            val health = prefs.getString("health_level", "unrecorded") ?: "unrecorded"

            val pal = paletteFor(tint)
            val statusColor = when (health) {
                "healthy" -> pal.healthy
                "borderline" -> pal.borderline
                "critical" -> pal.critical
                else -> pal.unrecorded
            }

            val views = RemoteViews(context.packageName, R.layout.widget_attendance)
            views.setInt(R.id.widget_root, "setBackgroundResource", pal.bgRes)

            views.setTextViewText(R.id.tv_mini_pct, displayPct)
            views.setTextColor(R.id.tv_mini_pct, pal.ink)

            views.setViewVisibility(R.id.iv_mini_dot, if (showDot) View.VISIBLE else View.GONE)
            if (showDot) views.setImageViewBitmap(R.id.iv_mini_dot, dotBitmap(statusColor, density))

            views.setViewVisibility(R.id.btn_mini_refresh, if (showRefresh) View.VISIBLE else View.GONE)
            views.setInt(R.id.btn_mini_refresh, "setColorFilter", pal.ink)

            views.setViewVisibility(R.id.iv_mini_bar, if (showBar) View.VISIBLE else View.GONE)
            if (showBar) {
                views.setImageViewBitmap(
                    R.id.iv_mini_bar,
                    barBitmap(progressPct, goalPct, hasData, statusColor, pal.track, pal.pin, density)
                )
            }

            val openIntent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            views.setOnClickPendingIntent(
                R.id.widget_root,
                PendingIntent.getActivity(
                    context,
                    0,
                    openIntent,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )
            )

            val refreshIntent = Intent(context, AttendanceWidgetRefreshReceiver::class.java).apply {
                action = ACTION_REFRESH_WIDGET
                `package` = context.packageName
            }
            views.setOnClickPendingIntent(
                R.id.btn_mini_refresh,
                PendingIntent.getBroadcast(
                    context,
                    1,
                    refreshIntent,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )
            )

            return views
        }
    }
}
