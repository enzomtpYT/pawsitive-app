package com.enzomtp.pawsitive.widgets

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews
import com.enzomtp.pawsitive.MainActivity
import com.enzomtp.pawsitive.R

class TodayMoodWidgetProvider : AppWidgetProvider() {
    companion object {
        const val ACTION_LOG_MOOD = "com.enzomtp.pawsitive.WIDGET_LOG_MOOD"
        const val EXTRA_SCORE = "extra_score"

        fun updateWidgets(
            context: Context,
            appWidgetManager: AppWidgetManager,
            appWidgetIds: IntArray
        ) {
            val statusText = WidgetStateStore.getTodayLabel(context)
            val buttonIds = listOf(
                R.id.btn_mood_1 to 1,
                R.id.btn_mood_2 to 2,
                R.id.btn_mood_3 to 3,
                R.id.btn_mood_4 to 4,
                R.id.btn_mood_5 to 5,
            )

            for (widgetId in appWidgetIds) {
                val views = RemoteViews(context.packageName, R.layout.widget_today_mood)
                views.setTextViewText(R.id.widget_today_status, statusText)

                val openIntent = Intent(context, MainActivity::class.java).apply {
                    action = "com.enzomtp.pawsitive.SHORTCUT_LOG_MOOD"
                    flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
                }
                val openPending = PendingIntent.getActivity(
                    context,
                    1000,
                    openIntent,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )
                views.setOnClickPendingIntent(R.id.widget_today_title, openPending)

                for ((viewId, score) in buttonIds) {
                    val intent = Intent(context, TodayMoodWidgetProvider::class.java).apply {
                        action = ACTION_LOG_MOOD
                        putExtra(EXTRA_SCORE, score)
                    }
                    val pi = PendingIntent.getBroadcast(
                        context,
                        2000 + score,
                        intent,
                        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                    )
                    views.setOnClickPendingIntent(viewId, pi)
                }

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

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        if (intent.action == ACTION_LOG_MOOD) {
            val score = intent.getIntExtra(EXTRA_SCORE, 0)
            if (score in 1..5) {
                WidgetStateStore.enqueuePendingWidgetMood(
                    context,
                    score,
                    System.currentTimeMillis()
                )
            }
        }
    }
}
