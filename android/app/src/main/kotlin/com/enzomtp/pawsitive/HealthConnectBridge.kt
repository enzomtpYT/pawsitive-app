package com.enzomtp.pawsitive

import androidx.activity.result.ActivityResultLauncher
import androidx.fragment.app.FragmentActivity
import androidx.health.connect.client.HealthConnectClient
import androidx.health.connect.client.PermissionController
import androidx.health.connect.client.permission.HealthPermission
import androidx.health.connect.client.records.ActiveCaloriesBurnedRecord
import androidx.health.connect.client.records.HeartRateVariabilityRmssdRecord
import androidx.health.connect.client.records.RestingHeartRateRecord
import androidx.health.connect.client.records.SleepSessionRecord
import androidx.health.connect.client.records.StepsRecord
import androidx.health.connect.client.request.ReadRecordsRequest
import androidx.health.connect.client.time.TimeRangeFilter
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import java.time.Duration
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId
import kotlin.math.roundToInt

class HealthConnectBridge(private val activity: FragmentActivity) {
    private val scope = CoroutineScope(Dispatchers.IO + SupervisorJob())
    private var pendingPermResult: MethodChannel.Result? = null
    private lateinit var permissionLauncher: ActivityResultLauncher<Set<String>>

    private val readPermissions: Set<String> = setOf(
        HealthPermission.getReadPermission(SleepSessionRecord::class),
        HealthPermission.getReadPermission(StepsRecord::class),
        HealthPermission.getReadPermission(ActiveCaloriesBurnedRecord::class),
        HealthPermission.getReadPermission(RestingHeartRateRecord::class),
        HealthPermission.getReadPermission(HeartRateVariabilityRmssdRecord::class),
    )

    fun registerActivityResult() {
        val contract = PermissionController.createRequestPermissionResultContract()
        permissionLauncher = activity.registerForActivityResult(contract) { granted ->
            val res = pendingPermResult
            pendingPermResult = null
            res?.success(granted.isNotEmpty())
        }
    }

    fun handleMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "isAvailable" -> {
                val status = try {
                    when (HealthConnectClient.getSdkStatus(activity)) {
                        HealthConnectClient.SDK_AVAILABLE -> "available"
                        HealthConnectClient.SDK_UNAVAILABLE_PROVIDER_UPDATE_REQUIRED -> "update_required"
                        else -> "unavailable"
                    }
                } catch (_: Exception) {
                    "unavailable"
                }
                result.success(status)
            }
            "hasPermissions" -> {
                if (HealthConnectClient.getSdkStatus(activity) != HealthConnectClient.SDK_AVAILABLE) {
                    result.success(false)
                    return
                }
                scope.launch {
                    val hasAny = try {
                        val client = HealthConnectClient.getOrCreate(activity)
                        val granted = client.permissionController.getGrantedPermissions()
                        granted.any { it in readPermissions }
                    } catch (_: Exception) {
                        false
                    }
                    withContext(Dispatchers.Main) {
                        result.success(hasAny)
                    }
                }
            }
            "requestPermissions" -> {
                if (HealthConnectClient.getSdkStatus(activity) != HealthConnectClient.SDK_AVAILABLE) {
                    result.success(false)
                    return
                }
                if (!::permissionLauncher.isInitialized) {
                    result.success(false)
                    return
                }
                pendingPermResult?.success(false)
                pendingPermResult = result
                try {
                    permissionLauncher.launch(readPermissions)
                } catch (_: Exception) {
                    pendingPermResult = null
                    result.success(false)
                }
            }
            "readDailySummary" -> {
                val days = (call.argument<Int>("days") ?: 7).coerceIn(1, 30)
                if (HealthConnectClient.getSdkStatus(activity) != HealthConnectClient.SDK_AVAILABLE) {
                    result.success(emptyMap<String, Any>())
                    return
                }
                scope.launch {
                    val summary = try {
                        readDailySummaryInternal(days)
                    } catch (_: Exception) {
                        emptyMap()
                    }
                    withContext(Dispatchers.Main) {
                        result.success(summary)
                    }
                }
            }
            else -> result.notImplemented()
        }
    }

    private suspend fun readDailySummaryInternal(days: Int): Map<String, Map<String, Double>> {
        val client = HealthConnectClient.getOrCreate(activity)
        val granted = client.permissionController.getGrantedPermissions()
        if (granted.isEmpty()) return emptyMap()

        val zone = ZoneId.systemDefault()
        val today = LocalDate.now(zone)
        val startInstant = today.minusDays((days - 1).toLong()).atStartOfDay(zone).toInstant()
        val endInstant = today.plusDays(1).atStartOfDay(zone).toInstant()
        val range = TimeRangeFilter.between(startInstant, endInstant)

        val sleepMinsByDay = mutableMapOf<String, Double>()
        val deepMinsByDay = mutableMapOf<String, Double>()
        val remMinsByDay = mutableMapOf<String, Double>()
        val stepsByDay = mutableMapOf<String, Double>()
        val kcalByDay = mutableMapOf<String, Double>()
        val rhrSamplesByDay = mutableMapOf<String, MutableList<Double>>()
        val hrvSamplesByDay = mutableMapOf<String, MutableList<Double>>()

        if (HealthPermission.getReadPermission(SleepSessionRecord::class) in granted) {
            try {
                val resp = client.readRecords(
                    ReadRecordsRequest(SleepSessionRecord::class, timeRangeFilter = range)
                )
                // Group sleep records by (dayKey -> dataOrigin package) so we never
                // mix two competing trackers (e.g. Samsung Health + Sleep as Android)
                // for the same day.
                val recordsByDayAndOrigin = mutableMapOf<String, MutableMap<String, MutableList<SleepSessionRecord>>>()
                for (rec in resp.records) {
                    val dayKey = rec.endTime.atZone(zone).toLocalDate().toString()
                    val origin = rec.metadata.dataOrigin.packageName
                    recordsByDayAndOrigin
                        .getOrPut(dayKey) { mutableMapOf() }
                        .getOrPut(origin) { mutableListOf() }
                        .add(rec)
                }

                val sleepIntervalsByDay = mutableMapOf<String, MutableList<Pair<Instant, Instant>>>()
                val deepIntervalsByDay = mutableMapOf<String, MutableList<Pair<Instant, Instant>>>()
                val remIntervalsByDay = mutableMapOf<String, MutableList<Pair<Instant, Instant>>>()

                for ((dayKey, byOrigin) in recordsByDayAndOrigin) {
                    // Prefer Samsung Health when present, else the origin with the most
                    // detailed stage records, else the first origin.
                    val chosenOrigin = byOrigin.entries.sortedWith(
                        compareByDescending<Map.Entry<String, MutableList<SleepSessionRecord>>> {
                            it.key.contains("shealth") || it.key.contains("samsung")
                        }.thenByDescending { entry ->
                            entry.value.sumOf { it.stages.size }
                        }.thenByDescending { entry ->
                            entry.value.size
                        }
                    ).first().key

                    for (rec in byOrigin[chosenOrigin]!!) {
                        if (rec.stages.isNotEmpty()) {
                            for (stage in rec.stages) {
                                if (!stage.endTime.isAfter(stage.startTime)) continue
                                when (stage.stage) {
                                    SleepSessionRecord.STAGE_TYPE_DEEP -> {
                                        deepIntervalsByDay.getOrPut(dayKey) { mutableListOf() }
                                            .add(stage.startTime to stage.endTime)
                                        sleepIntervalsByDay.getOrPut(dayKey) { mutableListOf() }
                                            .add(stage.startTime to stage.endTime)
                                    }
                                    SleepSessionRecord.STAGE_TYPE_REM -> {
                                        remIntervalsByDay.getOrPut(dayKey) { mutableListOf() }
                                            .add(stage.startTime to stage.endTime)
                                        sleepIntervalsByDay.getOrPut(dayKey) { mutableListOf() }
                                            .add(stage.startTime to stage.endTime)
                                    }
                                    SleepSessionRecord.STAGE_TYPE_LIGHT,
                                    SleepSessionRecord.STAGE_TYPE_SLEEPING -> {
                                        sleepIntervalsByDay.getOrPut(dayKey) { mutableListOf() }
                                            .add(stage.startTime to stage.endTime)
                                    }
                                }
                            }
                        } else if (rec.endTime.isAfter(rec.startTime)) {
                            sleepIntervalsByDay.getOrPut(dayKey) { mutableListOf() }
                                .add(rec.startTime to rec.endTime)
                        }
                    }
                }

                fun mergedMinutes(intervals: List<Pair<Instant, Instant>>): Double {
                    if (intervals.isEmpty()) return 0.0
                    val sorted = intervals.sortedBy { it.first }
                    var curStart = sorted[0].first
                    var curEnd = sorted[0].second
                    var totalSec = 0L
                    for (i in 1 until sorted.size) {
                        val (s, e) = sorted[i]
                        if (!s.isAfter(curEnd)) {
                            if (e.isAfter(curEnd)) curEnd = e
                        } else {
                            totalSec += Duration.between(curStart, curEnd).seconds
                            curStart = s
                            curEnd = e
                        }
                    }
                    totalSec += Duration.between(curStart, curEnd).seconds
                    return totalSec / 60.0
                }

                for ((dayKey, intervals) in sleepIntervalsByDay) {
                    val mins = mergedMinutes(intervals)
                    if (mins > 0) sleepMinsByDay[dayKey] = mins
                }
                for ((dayKey, intervals) in deepIntervalsByDay) {
                    val mins = mergedMinutes(intervals)
                    if (mins > 0) deepMinsByDay[dayKey] = mins
                }
                for ((dayKey, intervals) in remIntervalsByDay) {
                    val mins = mergedMinutes(intervals)
                    if (mins > 0) remMinsByDay[dayKey] = mins
                }
            } catch (_: SecurityException) {
                // Permission revoked mid-session
            }
        }

        if (HealthPermission.getReadPermission(StepsRecord::class) in granted) {
            try {
                val resp = client.readRecords(
                    ReadRecordsRequest(StepsRecord::class, timeRangeFilter = range)
                )
                for (rec in resp.records) {
                    val dayKey = rec.startTime.atZone(zone).toLocalDate().toString()
                    stepsByDay[dayKey] = (stepsByDay[dayKey] ?: 0.0) + rec.count.toDouble()
                }
            } catch (_: SecurityException) {
                // Permission revoked mid-session
            }
        }

        if (HealthPermission.getReadPermission(ActiveCaloriesBurnedRecord::class) in granted) {
            try {
                val resp = client.readRecords(
                    ReadRecordsRequest(ActiveCaloriesBurnedRecord::class, timeRangeFilter = range)
                )
                for (rec in resp.records) {
                    val dayKey = rec.startTime.atZone(zone).toLocalDate().toString()
                    kcalByDay[dayKey] = (kcalByDay[dayKey] ?: 0.0) + rec.energy.inKilocalories
                }
            } catch (_: SecurityException) {
                // Permission revoked mid-session
            }
        }

        if (HealthPermission.getReadPermission(RestingHeartRateRecord::class) in granted) {
            try {
                val resp = client.readRecords(
                    ReadRecordsRequest(RestingHeartRateRecord::class, timeRangeFilter = range)
                )
                for (rec in resp.records) {
                    val dayKey = rec.time.atZone(zone).toLocalDate().toString()
                    rhrSamplesByDay.getOrPut(dayKey) { mutableListOf() }
                        .add(rec.beatsPerMinute.toDouble())
                }
            } catch (_: SecurityException) {
                // Permission revoked mid-session
            }
        }

        if (HealthPermission.getReadPermission(HeartRateVariabilityRmssdRecord::class) in granted) {
            try {
                val resp = client.readRecords(
                    ReadRecordsRequest(HeartRateVariabilityRmssdRecord::class, timeRangeFilter = range)
                )
                for (rec in resp.records) {
                    val dayKey = rec.time.atZone(zone).toLocalDate().toString()
                    hrvSamplesByDay.getOrPut(dayKey) { mutableListOf() }
                        .add(rec.heartRateVariabilityMillis)
                }
            } catch (_: SecurityException) {
                // Permission revoked mid-session
            }
        }

        val allDays = mutableSetOf<String>()
        allDays.addAll(sleepMinsByDay.keys)
        allDays.addAll(deepMinsByDay.keys)
        allDays.addAll(remMinsByDay.keys)
        allDays.addAll(stepsByDay.keys)
        allDays.addAll(kcalByDay.keys)
        allDays.addAll(rhrSamplesByDay.keys)
        allDays.addAll(hrvSamplesByDay.keys)

        val out = mutableMapOf<String, Map<String, Double>>()
        for (day in allDays) {
            val metrics = mutableMapOf<String, Double>()
            sleepMinsByDay[day]?.let { metrics["sleep_minutes"] = it.roundToInt().toDouble() }
            deepMinsByDay[day]?.let { metrics["deep_sleep_min"] = it.roundToInt().toDouble() }
            remMinsByDay[day]?.let { metrics["rem_sleep_min"] = it.roundToInt().toDouble() }
            stepsByDay[day]?.let { metrics["steps"] = it.roundToInt().toDouble() }
            kcalByDay[day]?.let { metrics["active_kcal"] = it.roundToInt().toDouble() }
            rhrSamplesByDay[day]?.takeIf { it.isNotEmpty() }?.let { list ->
                metrics["resting_hr"] = (list.average() * 10.0).roundToInt() / 10.0
            }
            hrvSamplesByDay[day]?.takeIf { it.isNotEmpty() }?.let { list ->
                metrics["hrv_rmssd_ms"] = (list.average() * 10.0).roundToInt() / 10.0
            }
            if (metrics.isNotEmpty()) {
                out[day] = metrics
            }
        }
        return out
    }

    fun dispose() {
        scope.cancel()
    }
}
