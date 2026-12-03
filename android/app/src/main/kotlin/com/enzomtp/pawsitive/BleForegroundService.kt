package com.enzomtp.pawsitive

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder
import androidx.core.app.NotificationCompat

class BleForegroundService : Service() {
    companion object {
        const val CHANNEL_ID = "pawsitive_ble_telemetry"
        const val NOTIFICATION_ID = 4201
        const val ACTION_START = "com.enzomtp.pawsitive.action.BLE_START"
        const val ACTION_UPDATE = "com.enzomtp.pawsitive.action.BLE_UPDATE"
        const val ACTION_STOP = "com.enzomtp.pawsitive.action.BLE_STOP"
        const val EXTRA_DEVICE_NAME = "device_name"
        const val EXTRA_BPM = "bpm"
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_STOP -> {
                stopForeground(STOP_FOREGROUND_REMOVE)
                stopSelf()
                return START_NOT_STICKY
            }
            ACTION_START, ACTION_UPDATE -> {
                val deviceName = intent.getStringExtra(EXTRA_DEVICE_NAME) ?: "Heart Rate Monitor"
                val bpm = intent.getIntExtra(EXTRA_BPM, 0)
                ensureChannel()
                val notification = buildNotification(deviceName, bpm)
                if (intent.action == ACTION_START) {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                        startForeground(
                            NOTIFICATION_ID,
                            notification,
                            ServiceInfo.FOREGROUND_SERVICE_TYPE_CONNECTED_DEVICE
                        )
                    } else {
                        startForeground(NOTIFICATION_ID, notification)
                    }
                } else {
                    val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                    nm.notify(NOTIFICATION_ID, notification)
                }
            }
        }
        return START_STICKY
    }

    private fun ensureChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            if (nm.getNotificationChannel(CHANNEL_ID) == null) {
                val channel = NotificationChannel(
                    CHANNEL_ID,
                    "BLE Heart Rate Streaming",
                    NotificationManager.IMPORTANCE_LOW
                ).apply {
                    description = "Keeps Bluetooth LE heart rate straps connected while screen is off"
                    setShowBadge(false)
                }
                nm.createNotificationChannel(channel)
            }
        }
    }

    private fun buildNotification(deviceName: String, bpm: Int): Notification {
        val launchIntent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val pendingIntent = PendingIntent.getActivity(
            this,
            0,
            launchIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        val contentText = if (bpm > 0) {
            "$deviceName · $bpm BPM"
        } else {
            "Connected to $deviceName"
        }

        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setContentTitle("Pawsitive Live Heart Rate")
            .setContentText(contentText)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setCategory(NotificationCompat.CATEGORY_SERVICE)
            .setContentIntent(pendingIntent)
            .build()
    }
}
