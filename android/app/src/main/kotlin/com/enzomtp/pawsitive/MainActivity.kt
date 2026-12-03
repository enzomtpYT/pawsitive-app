package com.enzomtp.pawsitive

import android.Manifest
import android.app.Activity
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.view.WindowManager
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import androidx.core.content.FileProvider
import com.enzomtp.pawsitive.wear.WearCompanionBridge
import com.enzomtp.pawsitive.widgets.WidgetStateStore
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterFragmentActivity() {
    companion object {
        private const val SECURITY_CHANNEL = "com.enzomtp.pawsitive/security"
        private const val FILES_CHANNEL = "com.enzomtp.pawsitive/files"
        private const val BLE_CHANNEL = "com.enzomtp.pawsitive/ble"
        private const val HEALTH_CONNECT_CHANNEL = "com.enzomtp.pawsitive/health_connect"
        private const val AUDIO_CHANNEL = "com.enzomtp.pawsitive/audio"
        private const val WIDGETS_CHANNEL = "com.enzomtp.pawsitive/widgets"
        private const val WEAR_CHANNEL = "com.enzomtp.pawsitive/wear"
        private const val REQUEST_SAF_CREATE = 9101
        private const val REQUEST_BLE_PERMISSIONS = 9102
    }

    private var pendingSafResult: MethodChannel.Result? = null
    private var pendingSafContent: String? = null
    private var pendingBlePermResult: MethodChannel.Result? = null
    private var pendingShortcutAction: String? = null
    private var widgetsChannel: MethodChannel? = null
    private lateinit var healthConnectBridge: HealthConnectBridge
    private var audioMemoBridge: AudioMemoBridge? = null
    private var wearCompanionBridge: WearCompanionBridge? = null

    private fun extractShortcutAction(intent: Intent?): String? {
        return when (intent?.action) {
            "com.enzomtp.pawsitive.SHORTCUT_LOG_MOOD" -> "log_mood"
            "com.enzomtp.pawsitive.SHORTCUT_VOICE_MEMO" -> "voice_memo"
            "com.enzomtp.pawsitive.SHORTCUT_LIVE_HR" -> "live_hr"
            else -> null
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        healthConnectBridge = HealthConnectBridge(this)
        healthConnectBridge.registerActivityResult()
        pendingShortcutAction = extractShortcutAction(intent)
        super.onCreate(savedInstanceState)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val shortcut = extractShortcutAction(intent)
        if (shortcut != null) {
            pendingShortcutAction = shortcut
            widgetsChannel?.invokeMethod("onShortcutLaunched", shortcut)
        }
    }

    override fun onDestroy() {
        WidgetStateStore.onPendingMoodAdded = null
        wearCompanionBridge?.detachLiveCallbacks()
        audioMemoBridge?.dispose()
        if (::healthConnectBridge.isInitialized) {
            healthConnectBridge.dispose()
        }
        super.onDestroy()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger

        MethodChannel(messenger, SECURITY_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "setSecureFlag" -> {
                        val enabled = call.argument<Boolean>("enabled") ?: false
                        runOnUiThread {
                            if (enabled) {
                                window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
                            } else {
                                window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
                            }
                        }
                        result.success(null)
                    }
                    "isNetworkAvailable" -> {
                        result.success(checkNetworkAvailable())
                    }
                    "openBrowserUrl" -> {
                        val rawUrl = call.argument<String>("url") ?: ""
                        val parsed = Uri.parse(rawUrl)
                        val scheme = parsed.scheme?.lowercase()
                        if (scheme == "https" || scheme == "http") {
                            try {
                                val intent = Intent(Intent.ACTION_VIEW, parsed).apply {
                                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                                }
                                startActivity(intent)
                                result.success(true)
                            } catch (_: Exception) {
                                result.success(false)
                            }
                        } else {
                            result.success(false)
                        }
                    }
                    else -> result.notImplemented()
                }
            }

        MethodChannel(messenger, FILES_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "shareFile" -> {
                        val rawPath = call.argument<String>("path") ?: ""
                        val mimeType = call.argument<String>("mimeType") ?: "application/json"
                        val title = call.argument<String>("title") ?: "Share Backup"
                        try {
                            val srcFile = File(rawPath).canonicalFile
                            val allowedRoot = applicationInfo.dataDir?.let { File(it).canonicalFile }
                            if (!srcFile.exists() ||
                                (allowedRoot != null && !srcFile.path.startsWith(allowedRoot.path))
                            ) {
                                result.success(false)
                                return@setMethodCallHandler
                            }
                            val stageDir = File(cacheDir, "exports").apply { mkdirs() }
                            val staged = File(stageDir, srcFile.name)
                            if (srcFile.path != staged.canonicalPath) {
                                srcFile.copyTo(staged, overwrite = true)
                            }
                            val uri = FileProvider.getUriForFile(
                                this,
                                "$packageName.fileprovider",
                                staged
                            )
                            val shareIntent = Intent(Intent.ACTION_SEND).apply {
                                type = mimeType
                                putExtra(Intent.EXTRA_STREAM, uri)
                                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                            }
                            startActivity(Intent.createChooser(shareIntent, title))
                            result.success(true)
                        } catch (_: Exception) {
                            result.success(false)
                        }
                    }
                    "saveFileSaf" -> {
                        val fileName = call.argument<String>("fileName") ?: "PAWSITIVE-BACKUP.json"
                        val content = call.argument<String>("content") ?: ""
                        val mimeType = call.argument<String>("mimeType") ?: "application/json"
                        pendingSafResult?.success(false)
                        pendingSafResult = result
                        pendingSafContent = content
                        try {
                            val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                                addCategory(Intent.CATEGORY_OPENABLE)
                                type = mimeType
                                putExtra(Intent.EXTRA_TITLE, fileName)
                            }
                            startActivityForResult(intent, REQUEST_SAF_CREATE)
                        } catch (_: Exception) {
                            pendingSafResult = null
                            pendingSafContent = null
                            result.success(false)
                        }
                    }
                    else -> result.notImplemented()
                }
            }

        MethodChannel(messenger, BLE_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "requestBlePermissions" -> {
                        requestBleRuntimePermissions(result)
                    }
                    "startForegroundService" -> {
                        val deviceName = call.argument<String>("deviceName") ?: "Heart Rate Monitor"
                        val bpm = call.argument<Int>("bpm") ?: 0
                        val svcIntent = Intent(this, BleForegroundService::class.java).apply {
                            action = BleForegroundService.ACTION_START
                            putExtra(BleForegroundService.EXTRA_DEVICE_NAME, deviceName)
                            putExtra(BleForegroundService.EXTRA_BPM, bpm)
                        }
                        try {
                            ContextCompat.startForegroundService(this, svcIntent)
                            result.success(true)
                        } catch (_: Exception) {
                            result.success(false)
                        }
                    }
                    "updateForegroundNotification" -> {
                        val deviceName = call.argument<String>("deviceName") ?: "Heart Rate Monitor"
                        val bpm = call.argument<Int>("bpm") ?: 0
                        val svcIntent = Intent(this, BleForegroundService::class.java).apply {
                            action = BleForegroundService.ACTION_UPDATE
                            putExtra(BleForegroundService.EXTRA_DEVICE_NAME, deviceName)
                            putExtra(BleForegroundService.EXTRA_BPM, bpm)
                        }
                        try {
                            startService(svcIntent)
                            result.success(true)
                        } catch (_: Exception) {
                            result.success(false)
                        }
                    }
                    "stopForegroundService" -> {
                        val svcIntent = Intent(this, BleForegroundService::class.java).apply {
                            action = BleForegroundService.ACTION_STOP
                        }
                        try {
                            startService(svcIntent)
                        } catch (_: Exception) {
                            stopService(Intent(this, BleForegroundService::class.java))
                        }
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }

        MethodChannel(messenger, HEALTH_CONNECT_CHANNEL)
            .setMethodCallHandler { call, result ->
                healthConnectBridge.handleMethodCall(call, result)
            }

        val audioChannel = MethodChannel(messenger, AUDIO_CHANNEL)
        val bridge = AudioMemoBridge(this, audioChannel)
        audioMemoBridge = bridge
        audioChannel.setMethodCallHandler { call, result ->
            bridge.handleMethodCall(call, result)
        }

        val wChannel = MethodChannel(messenger, WIDGETS_CHANNEL)
        widgetsChannel = wChannel
        WidgetStateStore.onPendingMoodAdded = {
            runOnUiThread {
                wChannel.invokeMethod("onWidgetMoodLogged", null)
            }
        }
        wChannel.setMethodCallHandler { call, result ->
            when (call.method) {
                "updateWidgetState" -> {
                    val todayScore = (call.argument<Number>("todayScore"))?.toInt()
                    val todayLabel = call.argument<String>("todayLabel")
                    val todayDate = call.argument<String>("todayDate")
                    val streakDays = (call.argument<Number>("streakDays"))?.toInt() ?: 0
                    val weekSummary = call.argument<String>("weekSummary") ?: "Last 7d: --"
                    val latestBpm = (call.argument<Number>("latestBpm"))?.toInt()
                    val latestHrv = (call.argument<Number>("latestHrv"))?.toDouble()
                    WidgetStateStore.saveState(
                        this,
                        todayScore = todayScore,
                        todayLabel = todayLabel,
                        todayDate = todayDate,
                        streakDays = streakDays,
                        weekSummary = weekSummary,
                        latestBpm = latestBpm,
                        latestHrv = latestHrv,
                    )
                    result.success(true)
                }
                "drainPendingWidgetMoods" -> {
                    result.success(WidgetStateStore.drainPendingWidgetMoods(this))
                }
                "consumeInitialShortcut" -> {
                    val action = pendingShortcutAction
                    pendingShortcutAction = null
                    result.success(action)
                }
                else -> result.notImplemented()
            }
        }

        val wearChannel = MethodChannel(messenger, WEAR_CHANNEL)
        val wearBridge = WearCompanionBridge(this, wearChannel)
        wearCompanionBridge = wearBridge
        wearBridge.attachLiveCallbacks()
        wearChannel.setMethodCallHandler { call, result ->
            wearBridge.handleMethodCall(call, result)
        }
    }

    private fun checkNetworkAvailable(): Boolean {
        return try {
            val cm = getSystemService(Context.CONNECTIVITY_SERVICE) as ConnectivityManager
            val network = cm.activeNetwork ?: return false
            val caps = cm.getNetworkCapabilities(network) ?: return false
            caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET)
        } catch (_: Exception) {
            true
        }
    }

    private fun requiredBlePermissions(): List<String> {
        val perms = mutableListOf<String>()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            perms.add(Manifest.permission.BLUETOOTH_SCAN)
            perms.add(Manifest.permission.BLUETOOTH_CONNECT)
        } else {
            perms.add(Manifest.permission.ACCESS_FINE_LOCATION)
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            perms.add(Manifest.permission.POST_NOTIFICATIONS)
        }
        return perms
    }

    private fun requestBleRuntimePermissions(result: MethodChannel.Result) {
        val needed = requiredBlePermissions().filter {
            ContextCompat.checkSelfPermission(this, it) != PackageManager.PERMISSION_GRANTED
        }
        if (needed.isEmpty()) {
            result.success(true)
            return
        }
        pendingBlePermResult?.success(false)
        pendingBlePermResult = result
        ActivityCompat.requestPermissions(this, needed.toTypedArray(), REQUEST_BLE_PERMISSIONS)
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == REQUEST_SAF_CREATE) {
            val res = pendingSafResult
            val content = pendingSafContent
            pendingSafResult = null
            pendingSafContent = null
            if (resultCode == Activity.RESULT_OK && data?.data != null && content != null) {
                try {
                    contentResolver.openOutputStream(data.data!!)?.use { out ->
                        out.write(content.toByteArray(Charsets.UTF_8))
                        out.flush()
                    }
                    res?.success(true)
                } catch (_: Exception) {
                    res?.success(false)
                }
            } else {
                res?.success(false)
            }
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == REQUEST_BLE_PERMISSIONS) {
            val res = pendingBlePermResult
            pendingBlePermResult = null
            val bleGranted = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                ContextCompat.checkSelfPermission(this, Manifest.permission.BLUETOOTH_SCAN) ==
                    PackageManager.PERMISSION_GRANTED &&
                    ContextCompat.checkSelfPermission(this, Manifest.permission.BLUETOOTH_CONNECT) ==
                    PackageManager.PERMISSION_GRANTED
            } else {
                ContextCompat.checkSelfPermission(this, Manifest.permission.ACCESS_FINE_LOCATION) ==
                    PackageManager.PERMISSION_GRANTED
            }
            res?.success(bleGranted)
        } else {
            audioMemoBridge?.onRequestPermissionsResult(requestCode)
        }
    }
}
