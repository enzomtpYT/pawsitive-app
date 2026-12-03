package com.enzomtp.pawsitive

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.media.MediaPlayer
import android.media.MediaRecorder
import android.os.Build
import android.os.Bundle
import android.os.SystemClock
import android.speech.RecognitionListener
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import androidx.fragment.app.FragmentActivity
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.Locale

class AudioMemoBridge(
    private val activity: FragmentActivity,
    private val channel: MethodChannel,
) {
    companion object {
        const val REQUEST_AUDIO_PERMISSION = 9103
    }

    private var recorder: MediaRecorder? = null
    private var recordingPath: String? = null
    private var recordingStartMs: Long = 0L

    private var player: MediaPlayer? = null
    private var speechRecognizer: SpeechRecognizer? = null
    private var pendingPermResult: MethodChannel.Result? = null

    private fun isPathConfined(rawPath: String): Boolean {
        return try {
            val target = File(rawPath).canonicalFile
            val dataRoot = activity.applicationInfo.dataDir?.let { File(it).canonicalFile }
            val cacheRoot = activity.cacheDir.canonicalFile
            (dataRoot != null && target.path.startsWith(dataRoot.path)) ||
                target.path.startsWith(cacheRoot.path)
        } catch (_: Exception) {
            false
        }
    }

    private fun hasRecordPermission(): Boolean {
        return ContextCompat.checkSelfPermission(
            activity,
            Manifest.permission.RECORD_AUDIO
        ) == PackageManager.PERMISSION_GRANTED
    }

    fun onRequestPermissionsResult(requestCode: Int) {
        if (requestCode == REQUEST_AUDIO_PERMISSION) {
            val res = pendingPermResult
            pendingPermResult = null
            res?.success(hasRecordPermission())
        }
    }

    fun handleMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "requestAudioPermission" -> {
                if (hasRecordPermission()) {
                    result.success(true)
                    return
                }
                pendingPermResult?.success(false)
                pendingPermResult = result
                ActivityCompat.requestPermissions(
                    activity,
                    arrayOf(Manifest.permission.RECORD_AUDIO),
                    REQUEST_AUDIO_PERMISSION
                )
            }
            "startRecording" -> {
                val outputPath = call.argument<String>("outputPath") ?: ""
                if (outputPath.isEmpty() || !isPathConfined(outputPath)) {
                    result.error("INVALID_PATH", "Audio path must be confined to app storage", null)
                    return
                }
                if (!hasRecordPermission()) {
                    result.error("PERMISSION_DENIED", "RECORD_AUDIO permission required", null)
                    return
                }
                try {
                    stopRecordingInternal()
                    val outFile = File(outputPath).canonicalFile
                    outFile.parentFile?.mkdirs()

                    val rec = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                        MediaRecorder(activity)
                    } else {
                        @Suppress("DEPRECATION")
                        MediaRecorder()
                    }
                    rec.setAudioSource(MediaRecorder.AudioSource.MIC)
                    rec.setOutputFormat(MediaRecorder.OutputFormat.MPEG_4)
                    rec.setAudioEncoder(MediaRecorder.AudioEncoder.AAC)
                    rec.setAudioSamplingRate(44100)
                    rec.setAudioEncodingBitRate(64000)
                    rec.setOutputFile(outFile.absolutePath)
                    rec.prepare()
                    rec.start()

                    recorder = rec
                    recordingPath = outFile.absolutePath
                    recordingStartMs = SystemClock.elapsedRealtime()
                    result.success(true)
                } catch (e: Exception) {
                    stopRecordingInternal()
                    result.error("RECORD_ERROR", e.message ?: "Failed to start recording", null)
                }
            }
            "stopRecording" -> {
                val path = recordingPath
                val elapsed = if (recordingStartMs > 0L) {
                    (SystemClock.elapsedRealtime() - recordingStartMs).coerceAtLeast(0L)
                } else {
                    0L
                }
                stopRecordingInternal()
                result.success(
                    mapOf(
                        "path" to (path ?: ""),
                        "durationMs" to elapsed.toInt(),
                    )
                )
            }
            "playAudio" -> {
                val path = call.argument<String>("path") ?: ""
                if (path.isEmpty() || !isPathConfined(path) || !File(path).exists()) {
                    result.error("INVALID_PATH", "Audio file not found or out of bounds", null)
                    return
                }
                try {
                    stopPlaybackInternal()
                    val mp = MediaPlayer().apply {
                        setDataSource(File(path).canonicalPath)
                        setOnCompletionListener {
                            stopPlaybackInternal()
                            activity.runOnUiThread {
                                channel.invokeMethod("onPlaybackCompleted", null)
                            }
                        }
                        setOnErrorListener { _, _, _ ->
                            stopPlaybackInternal()
                            activity.runOnUiThread {
                                channel.invokeMethod("onPlaybackCompleted", null)
                            }
                            true
                        }
                        prepare()
                        start()
                    }
                    player = mp
                    result.success(true)
                } catch (e: Exception) {
                    stopPlaybackInternal()
                    result.error("PLAY_ERROR", e.message ?: "Playback failed", null)
                }
            }
            "stopPlayback" -> {
                stopPlaybackInternal()
                result.success(true)
            }
            "isSpeechAvailable" -> {
                activity.runOnUiThread {
                    val available = try {
                        SpeechRecognizer.isRecognitionAvailable(activity)
                    } catch (_: Exception) {
                        false
                    }
                    result.success(available)
                }
            }
            "startSpeechToText" -> {
                if (!hasRecordPermission()) {
                    result.error("PERMISSION_DENIED", "RECORD_AUDIO permission required", null)
                    return
                }
                activity.runOnUiThread {
                    try {
                        stopSpeechInternal()
                        if (!SpeechRecognizer.isRecognitionAvailable(activity)) {
                            result.success(false)
                            return@runOnUiThread
                        }
                        val recognizer = SpeechRecognizer.createSpeechRecognizer(activity)
                        recognizer.setRecognitionListener(object : RecognitionListener {
                            override fun onReadyForSpeech(params: Bundle?) {}
                            override fun onBeginningOfSpeech() {}
                            override fun onRmsChanged(rmsdB: Float) {}
                            override fun onBufferReceived(buffer: ByteArray?) {}
                            override fun onEndOfSpeech() {}
                            override fun onEvent(eventType: Int, params: Bundle?) {}

                            override fun onError(error: Int) {
                                stopSpeechInternal()
                                channel.invokeMethod("onSpeechError", error)
                            }

                            override fun onResults(results: Bundle?) {
                                val matches = results
                                    ?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)
                                val text = matches?.firstOrNull() ?: ""
                                stopSpeechInternal()
                                channel.invokeMethod(
                                    "onSpeechResult",
                                    mapOf("text" to text, "isFinal" to true)
                                )
                            }

                            override fun onPartialResults(partialResults: Bundle?) {
                                val matches = partialResults
                                    ?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)
                                val text = matches?.firstOrNull() ?: ""
                                if (text.isNotEmpty()) {
                                    channel.invokeMethod(
                                        "onSpeechResult",
                                        mapOf("text" to text, "isFinal" to false)
                                    )
                                }
                            }
                        })

                        val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
                            putExtra(
                                RecognizerIntent.EXTRA_LANGUAGE_MODEL,
                                RecognizerIntent.LANGUAGE_MODEL_FREE_FORM
                            )
                            putExtra(RecognizerIntent.EXTRA_LANGUAGE, Locale.getDefault())
                            putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, true)
                        }
                        speechRecognizer = recognizer
                        recognizer.startListening(intent)
                        result.success(true)
                    } catch (e: Exception) {
                        stopSpeechInternal()
                        result.error("STT_ERROR", e.message ?: "Speech recognition failed", null)
                    }
                }
            }
            "stopSpeechToText" -> {
                activity.runOnUiThread {
                    stopSpeechInternal()
                    result.success(true)
                }
            }
            else -> result.notImplemented()
        }
    }

    private fun stopRecordingInternal() {
        val rec = recorder
        recorder = null
        recordingPath = null
        recordingStartMs = 0L
        if (rec != null) {
            try {
                rec.stop()
            } catch (_: Exception) {
                // Ignore short recording stop errors
            }
            try {
                rec.release()
            } catch (_: Exception) {
                // Ignore release errors
            }
        }
    }

    private fun stopPlaybackInternal() {
        val mp = player
        player = null
        if (mp != null) {
            try {
                if (mp.isPlaying) mp.stop()
            } catch (_: Exception) {
                // Ignore stop errors
            }
            try {
                mp.release()
            } catch (_: Exception) {
                // Ignore release errors
            }
        }
    }

    private fun stopSpeechInternal() {
        val rec = speechRecognizer
        speechRecognizer = null
        if (rec != null) {
            try {
                rec.stopListening()
            } catch (_: Exception) {
                // Ignore
            }
            try {
                rec.destroy()
            } catch (_: Exception) {
                // Ignore
            }
        }
    }

    fun dispose() {
        stopRecordingInternal()
        stopPlaybackInternal()
        activity.runOnUiThread { stopSpeechInternal() }
    }
}
