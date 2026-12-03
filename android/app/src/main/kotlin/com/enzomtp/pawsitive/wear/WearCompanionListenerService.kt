package com.enzomtp.pawsitive.wear

import android.content.Context
import com.google.android.gms.wearable.MessageEvent
import com.google.android.gms.wearable.PutDataMapRequest
import com.google.android.gms.wearable.Wearable
import com.google.android.gms.wearable.WearableListenerService
import org.json.JSONObject

class WearCompanionListenerService : WearableListenerService() {
    companion object {
        const val PATH_CONFIG = "/pawsitive/config"
        const val PATH_REQUEST_CONFIG = "/pawsitive/request_config"
        const val PATH_MOOD_CHECKIN = "/pawsitive/mood_checkin"
        const val PATH_MOOD_ACK = "/pawsitive/mood_ack"
        const val PATH_TELEMETRY_RELAY = "/pawsitive/telemetry_relay"
        const val PATH_TELEMETRY_RELAY_ACK = "/pawsitive/telemetry_relay_ack"
    }

    override fun onMessageReceived(messageEvent: MessageEvent) {
        super.onMessageReceived(messageEvent)
        val payload = messageEvent.data.toString(Charsets.UTF_8)
        when (messageEvent.path) {
            PATH_REQUEST_CONFIG -> {
                replyWithStoredServerConfig(messageEvent.sourceNodeId)
            }
            PATH_MOOD_CHECKIN -> {
                WearCompanionStore.enqueueMoodCheckin(
                    applicationContext,
                    messageEvent.sourceNodeId,
                    payload
                )
                // Send immediate receipt acknowledgement so WatchApp can clear its PendingMoodQueue
                try {
                    val obj = JSONObject(payload)
                    val id = obj.optString("id", "")
                    if (id.isNotEmpty()) {
                        val ackBytes = JSONObject().put("id", id).toString().toByteArray(Charsets.UTF_8)
                        Wearable.getMessageClient(applicationContext)
                            .sendMessage(messageEvent.sourceNodeId, PATH_MOOD_ACK, ackBytes)
                    }
                } catch (_: Exception) {
                    // Best-effort ack
                }
            }
            PATH_TELEMETRY_RELAY -> {
                WearCompanionStore.enqueueTelemetryRelay(
                    applicationContext,
                    messageEvent.sourceNodeId,
                    payload
                )
            }
        }
    }

    private fun replyWithStoredServerConfig(sourceNodeId: String) {
        try {
            val prefs = applicationContext.getSharedPreferences(
                "FlutterSharedPreferences",
                Context.MODE_PRIVATE
            )
            val serverUrl = prefs.getString("flutter.backend_base_url", "")?.trim().orEmpty()
            if (serverUrl.isEmpty()) return
            val allowCleartext = prefs.getBoolean("flutter.allow_insecure_http", false)
            val updatedAtMs = System.currentTimeMillis()

            val json = JSONObject().apply {
                put("server_url", serverUrl)
                put("access_token", "")
                put("allow_cleartext_lan", allowCleartext)
                put("updated_at_ms", updatedAtMs)
            }.toString()

            val putReq = PutDataMapRequest.create(PATH_CONFIG).apply {
                dataMap.putString("payload", json)
                dataMap.putString("server_url", serverUrl)
                dataMap.putString("access_token", "")
                dataMap.putBoolean("allow_cleartext_lan", allowCleartext)
                dataMap.putLong("updated_at_ms", updatedAtMs)
            }.asPutDataRequest().setUrgent()

            Wearable.getDataClient(applicationContext).putDataItem(putReq)
            Wearable.getMessageClient(applicationContext)
                .sendMessage(sourceNodeId, PATH_CONFIG, json.toByteArray(Charsets.UTF_8))
        } catch (_: Exception) {
            // Best-effort background reply
        }
    }
}
