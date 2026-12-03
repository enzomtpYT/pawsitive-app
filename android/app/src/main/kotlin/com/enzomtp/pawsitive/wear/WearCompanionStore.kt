package com.enzomtp.pawsitive.wear

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject

object WearCompanionStore {
    private const val PREFS_NAME = "pawsitive_wear_queue"
    private const val KEY_MOOD_QUEUE = "pending_mood_checkins"
    private const val KEY_TELEMETRY_QUEUE = "pending_telemetry_relays"

    @Volatile
    var onMoodCheckinReceived: ((String, String) -> Unit)? = null

    @Volatile
    var onTelemetryRelayReceived: ((String, String) -> Unit)? = null

    @Synchronized
    fun enqueueMoodCheckin(context: Context, nodeId: String, payloadJson: String) {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val arr = parseArray(prefs.getString(KEY_MOOD_QUEUE, "[]"))
        arr.put(
            JSONObject().apply {
                put("node_id", nodeId)
                put("payload", payloadJson)
            }
        )
        prefs.edit().putString(KEY_MOOD_QUEUE, arr.toString()).apply()
        onMoodCheckinReceived?.invoke(nodeId, payloadJson)
    }

    @Synchronized
    fun drainMoodCheckins(context: Context): List<Map<String, String>> {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val arr = parseArray(prefs.getString(KEY_MOOD_QUEUE, "[]"))
        val out = mutableListOf<Map<String, String>>()
        for (i in 0 until arr.length()) {
            val obj = arr.optJSONObject(i) ?: continue
            val payload = obj.optString("payload", "")
            val nodeId = obj.optString("node_id", "")
            if (payload.isNotEmpty()) {
                out.add(mapOf("node_id" to nodeId, "payload" to payload))
            }
        }
        if (out.isNotEmpty()) {
            prefs.edit().putString(KEY_MOOD_QUEUE, "[]").apply()
        }
        return out
    }

    @Synchronized
    fun enqueueTelemetryRelay(context: Context, nodeId: String, payloadJson: String) {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val arr = parseArray(prefs.getString(KEY_TELEMETRY_QUEUE, "[]"))
        arr.put(
            JSONObject().apply {
                put("node_id", nodeId)
                put("payload", payloadJson)
            }
        )
        prefs.edit().putString(KEY_TELEMETRY_QUEUE, arr.toString()).apply()
        onTelemetryRelayReceived?.invoke(nodeId, payloadJson)
    }

    @Synchronized
    fun drainTelemetryRelays(context: Context): List<Map<String, String>> {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val arr = parseArray(prefs.getString(KEY_TELEMETRY_QUEUE, "[]"))
        val out = mutableListOf<Map<String, String>>()
        for (i in 0 until arr.length()) {
            val obj = arr.optJSONObject(i) ?: continue
            val payload = obj.optString("payload", "")
            val nodeId = obj.optString("node_id", "")
            if (payload.isNotEmpty()) {
                out.add(mapOf("node_id" to nodeId, "payload" to payload))
            }
        }
        if (out.isNotEmpty()) {
            prefs.edit().putString(KEY_TELEMETRY_QUEUE, "[]").apply()
        }
        return out
    }

    private fun parseArray(raw: String?): JSONArray {
        return try {
            JSONArray(raw ?: "[]")
        } catch (_: Exception) {
            JSONArray()
        }
    }
}
