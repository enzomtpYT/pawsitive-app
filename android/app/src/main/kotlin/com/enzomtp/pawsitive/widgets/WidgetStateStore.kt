package com.enzomtp.pawsitive.widgets

import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import org.json.JSONArray
import org.json.JSONObject

object WidgetStateStore {
    private const val PREFS_NAME = "pawsitive_widget_state"
    private const val KEY_TODAY_SCORE = "today_score"
    private const val KEY_TODAY_LABEL = "today_label"
    private const val KEY_TODAY_DATE = "today_date"
    private const val KEY_STREAK_DAYS = "streak_days"
    private const val KEY_WEEK_SUMMARY = "week_summary"
    private const val KEY_LATEST_BPM = "latest_bpm"
    private const val KEY_LATEST_HRV = "latest_hrv"
    private const val KEY_PENDING_MOODS = "pending_widget_moods"

    @Volatile
    var onPendingMoodAdded: (() -> Unit)? = null

    fun saveState(
        context: Context,
        todayScore: Int?,
        todayLabel: String?,
        todayDate: String?,
        streakDays: Int,
        weekSummary: String,
        latestBpm: Int?,
        latestHrv: Double?,
    ) {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        prefs.edit().apply {
            if (todayScore != null) putInt(KEY_TODAY_SCORE, todayScore) else remove(KEY_TODAY_SCORE)
            putString(KEY_TODAY_LABEL, todayLabel ?: "Tap to log")
            putString(KEY_TODAY_DATE, todayDate ?: "")
            putInt(KEY_STREAK_DAYS, streakDays)
            putString(KEY_WEEK_SUMMARY, weekSummary)
            if (latestBpm != null && latestBpm > 0) {
                putInt(KEY_LATEST_BPM, latestBpm)
            } else {
                remove(KEY_LATEST_BPM)
            }
            if (latestHrv != null && latestHrv > 0) {
                putFloat(KEY_LATEST_HRV, latestHrv.toFloat())
            } else {
                remove(KEY_LATEST_HRV)
            }
            apply()
        }
        updateAllWidgets(context)
    }

    fun getTodayLabel(context: Context): String {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        return prefs.getString(KEY_TODAY_LABEL, "Tap to log") ?: "Tap to log"
    }

    fun getStreakDays(context: Context): Int {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        return prefs.getInt(KEY_STREAK_DAYS, 0)
    }

    fun getWeekSummary(context: Context): String {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        return prefs.getString(KEY_WEEK_SUMMARY, "Last 7d: --") ?: "Last 7d: --"
    }

    fun getLatestBpm(context: Context): Int? {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        return if (prefs.contains(KEY_LATEST_BPM)) prefs.getInt(KEY_LATEST_BPM, 0) else null
    }

    fun getLatestHrv(context: Context): Double? {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        return if (prefs.contains(KEY_LATEST_HRV)) prefs.getFloat(KEY_LATEST_HRV, 0f).toDouble() else null
    }

    @Synchronized
    fun enqueuePendingWidgetMood(context: Context, score: Int, timestampMs: Long) {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val raw = prefs.getString(KEY_PENDING_MOODS, "[]") ?: "[]"
        val arr = try {
            JSONArray(raw)
        } catch (_: Exception) {
            JSONArray()
        }
        arr.put(
            JSONObject().apply {
                put("score", score.coerceIn(1, 5))
                put("timestamp_ms", timestampMs)
            }
        )
        val moodLabel = when (score) {
            1 -> "Awful (1/5)"
            2 -> "Bad (2/5)"
            3 -> "Okay (3/5)"
            4 -> "Good (4/5)"
            else -> "Great (5/5)"
        }
        prefs.edit()
            .putString(KEY_PENDING_MOODS, arr.toString())
            .putInt(KEY_TODAY_SCORE, score.coerceIn(1, 5))
            .putString(KEY_TODAY_LABEL, moodLabel)
            .apply()
        updateAllWidgets(context)
        onPendingMoodAdded?.invoke()
    }

    @Synchronized
    fun drainPendingWidgetMoods(context: Context): List<Map<String, Any>> {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val raw = prefs.getString(KEY_PENDING_MOODS, "[]") ?: "[]"
        val out = mutableListOf<Map<String, Any>>()
        try {
            val arr = JSONArray(raw)
            for (i in 0 until arr.length()) {
                val obj = arr.optJSONObject(i) ?: continue
                val score = obj.optInt("score", 0)
                val ts = obj.optLong("timestamp_ms", System.currentTimeMillis())
                if (score in 1..5) {
                    out.add(mapOf("score" to score, "timestamp_ms" to ts))
                }
            }
        } catch (_: Exception) {
            // Ignore malformed queue
        }
        if (out.isNotEmpty()) {
            prefs.edit().putString(KEY_PENDING_MOODS, "[]").apply()
        }
        return out
    }

    fun updateAllWidgets(context: Context) {
        val manager = AppWidgetManager.getInstance(context)
        val todayIds = manager.getAppWidgetIds(
            ComponentName(context, TodayMoodWidgetProvider::class.java)
        )
        if (todayIds.isNotEmpty()) {
            TodayMoodWidgetProvider.updateWidgets(context, manager, todayIds)
        }
        val streakIds = manager.getAppWidgetIds(
            ComponentName(context, StreakMoodWidgetProvider::class.java)
        )
        if (streakIds.isNotEmpty()) {
            StreakMoodWidgetProvider.updateWidgets(context, manager, streakIds)
        }
        val hrIds = manager.getAppWidgetIds(
            ComponentName(context, LiveHrWidgetProvider::class.java)
        )
        if (hrIds.isNotEmpty()) {
            LiveHrWidgetProvider.updateWidgets(context, manager, hrIds)
        }
    }
}
