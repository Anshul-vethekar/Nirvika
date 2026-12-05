package com.nirvika.nirvika_mobile

import android.Manifest
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.hardware.Sensor
import android.hardware.SensorManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.speech.RecognitionListener
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * Single Flutter entry point for NIRVIKA.
 *
 * Owns the two platform channels and delegates work to the native components:
 *  - [ProtectionForegroundService] for continuous monitoring.
 *  - [SmsDispatcher] for emergency SMS.
 *  - [MediaCaptureManager] for audio/video evidence.
 *  - [DeviceStatusProvider] for honest device-state snapshots.
 *
 * All 14 channel methods are implemented here. Anything that cannot be
 * satisfied is reported honestly (unavailable / failed), never faked.
 */
class MainActivity : FlutterActivity() {

    private val smsDispatcher: SmsDispatcher by lazy { SmsDispatcher(applicationContext) }
    private val mediaCaptureManager: MediaCaptureManager by lazy {
        MediaCaptureManager(applicationContext)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        // super registers GeneratedPluginRegistrant (Google Maps, permission_handler, etc.).
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, METHOD_CHANNEL)
            .setMethodCallHandler { call, result -> handleMethodCall(call, result) }

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, EVENT_CHANNEL)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, sink: EventChannel.EventSink?) {
                    NativeBridge.setEventSink(sink)
                }

                override fun onCancel(arguments: Any?) {
                    NativeBridge.setEventSink(null)
                }
            })
    }

    // ------------------------------------------------------------- dispatch

    private fun handleMethodCall(call: MethodCall, result: MethodChannel.Result) {
        try {
            when (call.method) {
                "startProtectionService" -> handleStartProtection(call, result)
                "stopProtectionService" -> {
                    ProtectionForegroundService.stop(this)
                    result.success(mapOf("stopped" to true))
                }
                "protectionStatus" -> result.success(protectionStatus())
                "sendSms" -> handleSendSms(call, result)
                "openSmsComposer" -> handleOpenSmsComposer(call, result)
                "startAudioRecording" -> {
                    val ref = call.argument<String>("incidentRef") ?: ""
                    result.success(mediaCaptureManager.startAudioRecording(ref))
                }
                "stopAudioRecording" -> result.success(mediaCaptureManager.stopAudioRecording())
                "startVideoRecording" -> {
                    val ref = call.argument<String>("incidentRef") ?: ""
                    result.success(mediaCaptureManager.startVideoRecording(ref))
                }
                "stopVideoRecording" -> result.success(mediaCaptureManager.stopVideoRecording())
                "getDeviceStatus" -> result.success(DeviceStatusProvider.getStatus(this))
                "requestIgnoreBatteryOptimizations" -> {
                    result.success(mapOf("prompted" to requestIgnoreBatteryOptimizations()))
                }
                "calibrateShake" -> calibrateShake(argInt(call, "seconds", 5), result)
                "testVoicePhrase" -> testVoicePhrase(
                    call.argument<String>("phrase") ?: "",
                    argInt(call, "seconds", 5),
                    result,
                )
                "openAppSettings" -> result.success(mapOf("opened" to openAppSettings()))
                else -> result.notImplemented()
            }
        } catch (t: Throwable) {
            result.error("NIRVIKA_ERROR", t.message ?: t.javaClass.simpleName, null)
        }
    }

    // ------------------------------------------------------------- methods

    private fun handleStartProtection(call: MethodCall, result: MethodChannel.Result) {
        val config = ServiceConfig(
            shakeEnabled = call.argument<Boolean>("shakeEnabled") ?: false,
            shakeSensitivity = argDouble(call, "shakeSensitivity", ProtectionForegroundService.DEFAULT_SENSITIVITY),
            voicePhraseEnabled = call.argument<Boolean>("voicePhraseEnabled") ?: false,
            voicePhrase = call.argument<String>("voicePhrase")
                ?: ProtectionForegroundService.DEFAULT_VOICE_PHRASE,
            volumeKeyEnabled = call.argument<Boolean>("volumeKeyEnabled") ?: false,
            fallDetectionEnabled = call.argument<Boolean>("fallDetectionEnabled") ?: false,
        )
        val unavailable = ProtectionForegroundService.computeUnavailable(this, config)
        ProtectionForegroundService.start(this, config)
        result.success(
            mapOf("started" to true, "foreground" to true, "unavailable" to unavailable),
        )
    }

    private fun protectionStatus(): Map<String, Any> = mapOf(
        "running" to NativeBridge.serviceRunning,
        "sensorsActive" to NativeBridge.sensorsActive,
        "microphoneActive" to NativeBridge.microphoneActive,
        "volumeKeyActive" to NativeBridge.volumeKeyActive,
        "batteryLevel" to DeviceStatusProvider.getBatteryLevel(this),
        "batteryOptimized" to !DeviceStatusProvider.isIgnoringBatteryOptimizations(this),
        "notificationsEnabled" to DeviceStatusProvider.areNotificationsEnabled(this),
        "sdkInt" to Build.VERSION.SDK_INT,
    )

    private fun handleSendSms(call: MethodCall, result: MethodChannel.Result) {
        val recipients = call.argument<List<String>>("recipients") ?: emptyList()
        val body = call.argument<String>("body") ?: ""
        val incidentRef = call.argument<String>("incidentRef") ?: ""
        result.success(smsDispatcher.send(recipients, body, incidentRef))
    }

    private fun handleOpenSmsComposer(call: MethodCall, result: MethodChannel.Result) {
        val recipients = call.argument<List<String>>("recipients") ?: emptyList()
        val body = call.argument<String>("body") ?: ""
        result.success(mapOf("opened" to smsDispatcher.openComposer(this, recipients, body)))
    }

    private fun requestIgnoreBatteryOptimizations(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return false
        if (DeviceStatusProvider.isIgnoringBatteryOptimizations(this)) return false
        return try {
            val intent = Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS).apply {
                data = Uri.parse("package:$packageName")
            }
            startActivity(intent)
            true
        } catch (_: Throwable) {
            false
        }
    }

    private fun openAppSettings(): Boolean = try {
        val intent = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
            data = Uri.fromParts("package", packageName, null)
        }
        startActivity(intent)
        true
    } catch (_: Throwable) {
        false
    }

    private fun calibrateShake(seconds: Int, result: MethodChannel.Result) {
        val sensorManager = getSystemService(Context.SENSOR_SERVICE) as? SensorManager
        val accelerometer = sensorManager?.getDefaultSensor(Sensor.TYPE_ACCELEROMETER)
        if (sensorManager == null || accelerometer == null) {
            result.success(
                mapOf(
                    "maxMagnitude" to 0.0,
                    "averageMagnitude" to 0.0,
                    "recommendedThreshold" to ShakeDetector.MAX_THRESHOLD_G,
                    "samples" to 0,
                ),
            )
            return
        }

        val listener = ShakeCalibrationListener()
        sensorManager.registerListener(listener, accelerometer, SensorManager.SENSOR_DELAY_GAME)
        val durationMs = seconds.coerceIn(1, 60) * 1000L
        Handler(Looper.getMainLooper()).postDelayed({
            try {
                sensorManager.unregisterListener(listener)
            } catch (_: Throwable) {
                // Ignored.
            }
            val snapshot = listener.snapshot()
            val recommended = ShakeDetector.recommendedThresholdFromPeak(
                snapshot.maxMagnitudeG, snapshot.averageMagnitudeG,
            )
            result.success(
                mapOf(
                    "maxMagnitude" to snapshot.maxMagnitudeG,
                    "averageMagnitude" to snapshot.averageMagnitudeG,
                    "recommendedThreshold" to recommended,
                    "samples" to snapshot.samples,
                ),
            )
        }, durationMs)
    }

    private fun testVoicePhrase(phrase: String, seconds: Int, result: MethodChannel.Result) {
        val recognizerAvailable = SpeechRecognizer.isRecognitionAvailable(this)
        val micGranted = ContextCompat.checkSelfPermission(this, Manifest.permission.RECORD_AUDIO) ==
            PackageManager.PERMISSION_GRANTED

        if (!recognizerAvailable || !micGranted) {
            result.success(
                mapOf(
                    "heard" to false,
                    "transcript" to "",
                    "recognizerAvailable" to recognizerAvailable,
                ),
            )
            return
        }

        val handler = Handler(Looper.getMainLooper())
        val transcripts = StringBuilder()
        var finished = false
        val recognizer = SpeechRecognizer.createSpeechRecognizer(this)

        fun finish() {
            if (finished) return
            finished = true
            handler.removeCallbacksAndMessages(null)
            try {
                recognizer.stopListening()
            } catch (_: Throwable) {
                // Ignored.
            }
            try {
                recognizer.destroy()
            } catch (_: Throwable) {
                // Ignored.
            }
            val transcript = transcripts.toString().trim()
            result.success(
                mapOf(
                    "heard" to VoicePhraseDetector.matches(phrase, transcript),
                    "transcript" to transcript,
                    "recognizerAvailable" to true,
                ),
            )
        }

        recognizer.setRecognitionListener(object : RecognitionListener {
            override fun onPartialResults(partialResults: Bundle?) {
                appendRecognized(partialResults, transcripts)
            }

            override fun onResults(results: Bundle?) {
                appendRecognized(results, transcripts)
                finish()
            }

            override fun onError(error: Int) {
                finish()
            }

            override fun onReadyForSpeech(params: Bundle?) = Unit
            override fun onBeginningOfSpeech() = Unit
            override fun onRmsChanged(rmsdB: Float) = Unit
            override fun onBufferReceived(buffer: ByteArray?) = Unit
            override fun onEndOfSpeech() = Unit
            override fun onEvent(eventType: Int, params: Bundle?) = Unit
        })

        handler.postDelayed({ finish() }, seconds.coerceIn(1, 30) * 1000L)

        try {
            recognizer.startListening(
                Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
                    putExtra(
                        RecognizerIntent.EXTRA_LANGUAGE_MODEL,
                        RecognizerIntent.LANGUAGE_MODEL_FREE_FORM,
                    )
                    putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, true)
                    putExtra(RecognizerIntent.EXTRA_PREFER_OFFLINE, true)
                },
            )
        } catch (t: Throwable) {
            finish()
        }
    }

    private fun appendRecognized(bundle: Bundle?, sink: StringBuilder) {
        val list = bundle?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION) ?: return
        if (list.isEmpty()) return
        sink.setLength(0)
        sink.append(list.firstOrNull().orEmpty())
    }

    // ------------------------------------------------------------- helpers

    private fun argInt(call: MethodCall, key: String, default: Int): Int =
        (call.argument<Any>(key) as? Number)?.toInt() ?: default

    private fun argDouble(call: MethodCall, key: String, default: Double): Double =
        (call.argument<Any>(key) as? Number)?.toDouble() ?: default

    companion object {
        private const val METHOD_CHANNEL = "com.nirvika/native"
        private const val EVENT_CHANNEL = "com.nirvika/events"
    }
}
