package com.enzomtp.pawsitive.widgets

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews
import com.enzomtp.pawsitive.MainActivity
import com.enzomtp.pawsitive.R

class StreakMoodWidgetProvider : AppWidgetProvider() {
    companion object {
        fun updateWidgets(
            context: Context,
            appWidgetManager: AppWidgetManager,
            appWidgetIds: IntArray
        ) {
            val streak = WidgetStateStore.getStreakDays(context)
            val weekSummary = WidgetStateStore.getWeekSummary(context)
            val streakLabel = "$streak ${if (streak == 1) "day" else "days"} streak"

            for (widgetId in appWidgetIds) {
                val views = RemoteViews(context.packageName, R.layout.widget_streak_mood)
                views.setTextViewText(R.id.widget_streak_value, streakLabel)
                views.setTextViewText(R.id.widget_streak_week, weekSummary)

                val openIntent = Intent(context, MainActivity::class.java).apply {
                    flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
                }
                val openPending = PendingIntent.getActivity(
                    context,
                    1001,
                    openIntent,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )
                views.setOnClickPendingIntent(R.id.widget_streak_root, openPending)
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
