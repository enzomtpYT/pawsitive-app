package com.enzomtp.pawsitive.widgets

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews
import com.enzomtp.pawsitive.MainActivity
import com.enzomtp.pawsitive.R
import java.util.Locale

class LiveHrWidgetProvider : AppWidgetProvider() {
    companion object {
        fun updateWidgets(
            context: Context,
            appWidgetManager: AppWidgetManager,
            appWidgetIds: IntArray
        ) {
            val bpm = WidgetStateStore.getLatestBpm(context)
            val hrv = WidgetStateStore.getLatestHrv(context)
            val bpmText = if (bpm != null && bpm > 0) "$bpm BPM" else "-- BPM"
            val hrvText = if (hrv != null && hrv > 0) {
                String.format(Locale.US, "HRV: %.1f ms", hrv)
            } else {
                "HRV: -- ms"
            }

            for (widgetId in appWidgetIds) {
                val views = RemoteViews(context.packageName, R.layout.widget_live_hr)
                views.setTextViewText(R.id.widget_hr_bpm, bpmText)
                views.setTextViewText(R.id.widget_hr_hrv, hrvText)

                val openIntent = Intent(context, MainActivity::class.java).apply {
                    action = "com.enzomtp.pawsitive.SHORTCUT_LIVE_HR"
                    flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
                }
                val openPending = PendingIntent.getActivity(
                    context,
                    1002,
                    openIntent,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )
                views.setOnClickPendingIntent(R.id.widget_hr_root, openPending)
                appWidgetManager.updateAppWidget(widgetId, views)
            }
        }
    }

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        updateWidgets(context, appWidgetManager, appWidgetIds)
    }
}
