package com.enzomtp.pawsitive.wear

import androidx.fragment.app.FragmentActivity
import com.google.android.gms.wearable.PutDataMapRequest
import com.google.android.gms.wearable.Wearable
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import org.json.JSONObject

class WearCompanionBridge(
    private val activity: FragmentActivity,
    private val channel: MethodChannel,
) {
    fun attachLiveCallbacks() {
        WearCompanionStore.onMoodCheckinReceived = { nodeId, payload ->
            activity.runOnUiThread {
                channel.invokeMethod(
                    "onWatchMoodCheckin",
                    mapOf("node_id" to nodeId, "payload" to payload)
                )
            }
        }
        WearCompanionStore.onTelemetryRelayReceived = { nodeId, payload ->
            activity.runOnUiThread {
                channel.invokeMethod(
                    "onWatchTelemetryRelay",
                    mapOf("node_id" to nodeId, "payload" to payload)
                )
            }
        }
    }

    fun detachLiveCallbacks() {
        WearCompanionStore.onMoodCheckinReceived = null
        WearCompanionStore.onTelemetryRelayReceived = null
    }

    fun handleMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "getConnectedNodes" -> {
                try {
                    Wearable.getNodeClient(activity).connectedNodes
                        .addOnSuccessListener { nodes ->
                            val list = nodes.map { n ->
                                mapOf(
                                    "id" to n.id,
                                    "displayName" to n.displayName,
                                )
                            }
                            result.success(list)
                        }
                        .addOnFailureListener {
                            result.success(emptyList<Map<String, String>>())
                        }
                } catch (_: Exception) {
                    result.success(emptyList<Map<String, String>>())
                }
            }
            "pushConfigToWatch" -> {
                val serverUrl = call.argument<String>("server_url") ?: ""
                val accessToken = call.argument<String>("access_token") ?: ""
                val allowCleartext = call.argument<Boolean>("allow_cleartext_lan") ?: false
                val favoriteTags = call.argument<List<String>>("favorite_tags") ?: emptyList()
                val updatedAtMs = System.currentTimeMillis()

                val jsonPayload = JSONObject().apply {
                    put("server_url", serverUrl)
                    put("access_token", accessToken)
                    put("allow_cleartext_lan", allowCleartext)
                    put("favorite_tags", JSONArray(favoriteTags))
                    put("updated_at_ms", updatedAtMs)
                }.toString()

                try {
                    // 1. Put persistent DataItem on /pawsitive/config
                    val putReq = PutDataMapRequest.create(WearCompanionListenerService.PATH_CONFIG).apply {
                        dataMap.putString("payload", jsonPayload)
                        dataMap.putString("server_url", serverUrl)
                        dataMap.putString("access_token", accessToken)
                        dataMap.putBoolean("allow_cleartext_lan", allowCleartext)
                        dataMap.putStringArrayList("favorite_tags", ArrayList(favoriteTags))
                        dataMap.putLong("updated_at_ms", updatedAtMs)
                    }.asPutDataRequest().setUrgent()

                    Wearable.getDataClient(activity).putDataItem(putReq)
                        .addOnSuccessListener {
                            // 2. Also send immediate MessageClient push to all connected watch nodes
                            val bytes = jsonPayload.toByteArray(Charsets.UTF_8)
                            Wearable.getNodeClient(activity).connectedNodes
                                .addOnSuccessListener { nodes ->
                                    val msgClient = Wearable.getMessageClient(activity)
                                    for (node in nodes) {
                                        msgClient.sendMessage(
                                            node.id,
                                            WearCompanionListenerService.PATH_CONFIG,
                                            bytes
                                        )
                                    }
                                    result.success(
                                        mapOf(
                                            "ok" to true,
                                            "connected_nodes" to nodes.size,
                                        )
                                    )
                                }
                                .addOnFailureListener {
                                    result.success(
                                        mapOf(
                                            "ok" to true,
                                            "connected_nodes" to 0,
                                        )
                                    )
                                }
                        }
                        .addOnFailureListener { err ->
                            result.success(
                                mapOf(
                                    "ok" to false,
                                    "error" to (err.message ?: "Wearable DataClient unavailable"),
                                )
                            )
                        }
                } catch (e: Exception) {
                    result.success(
                        mapOf(
                            "ok" to false,
                            "error" to (e.message ?: "Wearable services unavailable"),
                        )
                    )
                }
            }
            "drainPendingMoodCheckins" -> {
                result.success(WearCompanionStore.drainMoodCheckins(activity))
            }
            "drainPendingTelemetryRelays" -> {
                result.success(WearCompanionStore.drainTelemetryRelays(activity))
            }
            "sendTelemetryRelayAck" -> {
                val nodeId = call.argument<String>("node_id") ?: ""
                val accepted = call.argument<Int>("accepted") ?: 0
                val maxMeasuredAt = (call.argument<Number>("max_measured_at") ?: 0L).toLong()
                if (nodeId.isEmpty()) {
                    result.success(false)
                    return
                }
                try {
                    val ackBytes = JSONObject().apply {
                        put("accepted", accepted)
                        put("max_measured_at", maxMeasuredAt)
                    }.toString().toByteArray(Charsets.UTF_8)
                    Wearable.getMessageClient(activity)
                        .sendMessage(
                            nodeId,
                            WearCompanionListenerService.PATH_TELEMETRY_RELAY_ACK,
                            ackBytes
                        )
                    result.success(true)
                } catch (_: Exception) {
                    result.success(false)
                }
            }
            else -> result.notImplemented()
        }
    }
}
