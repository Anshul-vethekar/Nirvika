package com.nirvika.nirvika_mobile

import android.Manifest
import android.app.Notification
import android.app.NotificationChannel
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.content.pm.ServiceInfo
import android.hardware.Sensor
import android.hardware.SensorManager
import android.os.Build
import android.os.IBinder
import android.speech.SpeechRecognizer
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.app.ServiceCompat
import androidx.core.content.ContextCompat

/**
 * Foreground service that owns ALL continuous monitoring in NIRVIKA.
 *
 * HARD RULES OF THIS PROJECT (mirrored here on purpose so they survive refactors):
 *  - Nothing is monitored silently. Every detector only exists while this
 *    service is running, and the service only runs after the user explicitly
 *    started it from the UI.
 *  - While running it ALWAYS shows a persistent notification that names the
 *    capabilities that are actually active, so the user can always see what the
 *    phone is listening to and stop it with one tap.
 *  - When a capability cannot actually be enabled (missing hardware, missing
 *    runtime permission, no recognizer) it is simply NOT reported as active.
 *    We never claim a capability works when it does not.
 *
 * The service forwards detections to Dart via [NativeBridge.emit] so that the
 * Flutter engine owned by [MainActivity] receives them on the EventChannel,
 * even though the service outlives the Activity in some cases.
 */
class ProtectionForegroundService : Service() {

    private lateinit var sensorManager: SensorManager

    private var shakeDetector: ShakeDetector? = null
    private var fallDetector: FallDetector? = null
    private var voicePhraseDetector: VoicePhraseDetector? = null
    private var volumeKeyDetector: VolumeKeyDetector? = null

    private var shakeEnabled = false
    private var shakeSensitivity = DEFAULT_SENSITIVITY
    private var voicePhraseEnabled = false
    private var voicePhrase = DEFAULT_VOICE_PHRASE
    private var volumeKeyEnabled = false
    private var fallDetectionEnabled = false

    /**
     * Reserved for future camera-based evidence during protection. Kept so the
     * foreground-service-type can reflect a camera capability when it exists.
     */
    private var cameraEnabled = false

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        sensorManager = getSystemService(Context.SENSOR_SERVICE) as SensorManager
        createNotificationChannel()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == ACTION_STOP) {
            shutdown()
            return START_NOT_STICKY
        }
        readConfig(intent)
        startDetectors()
        startForegroundCompat()
        NativeBridge.serviceRunning = true
        updateNotification()
        return START_STICKY
    }

    override fun onDestroy() {
        releaseDetectors()
        resetBridgeFlags()
        super.onDestroy()
    }

    // ---------------------------------------------------------------- config

    private fun readConfig(intent: Intent?) {
        if (intent == null) return
        shakeEnabled = intent.getBooleanExtra(EXTRA_SHAKE_ENABLED, false)
        shakeSensitivity = intent.getDoubleExtra(EXTRA_SHAKE_SENSITIVITY, DEFAULT_SENSITIVITY)
        voicePhraseEnabled = intent.getBooleanExtra(EXTRA_VOICE_PHRASE_ENABLED, false)
        voicePhrase = intent.getStringExtra(EXTRA_VOICE_PHRASE) ?: DEFAULT_VOICE_PHRASE
        volumeKeyEnabled = intent.getBooleanExtra(EXTRA_VOLUME_KEY_ENABLED, false)
        fallDetectionEnabled = intent.getBooleanExtra(EXTRA_FALL_ENABLED, false)
        cameraEnabled = intent.getBooleanExtra(EXTRA_CAMERA_ENABLED, false)
    }

    // -------------------------------------------------------------- detectors

    private fun startDetectors() {
        val active = mutableListOf<String>()

        if (shakeEnabled) {
            // NOTE: named arguments are required here. These detectors keep their
            // callback parameter *before* the Long tuning parameters, so Kotlin's
            // trailing-lambda syntax would bind the lambda to `cooldownMs: Long`.
            val detector = ShakeDetector(
                sensitivity = shakeSensitivity,
                onShake = { magnitudeG: Double -> NativeBridge.emit(EVENT_SHAKE, magnitudeG) },
            )
            if (detector.start(sensorManager)) {
                shakeDetector = detector
                active.add(CAP_SHAKE)
            }
        }

        if (fallDetectionEnabled) {
            val detector = FallDetector(
                onFall = { magnitudeG: Double -> NativeBridge.emit(EVENT_FALL, magnitudeG) },
            )
            if (detector.start(sensorManager)) {
                fallDetector = detector
                active.add(CAP_FALL)
            }
        }
        NativeBridge.sensorsActive = shakeDetector != null || fallDetector != null

        if (voicePhraseEnabled &&
            ContextCompat.checkSelfPermission(this, Manifest.permission.RECORD_AUDIO) ==
            PackageManager.PERMISSION_GRANTED
        ) {
            val detector = VoicePhraseDetector(
                context = applicationContext,
                phrase = voicePhrase,
                onPhraseDetected = { _: String -> NativeBridge.emit(EVENT_VOICE_PHRASE) },
            )
            if (detector.start()) {
                voicePhraseDetector = detector
                active.add(CAP_VOICE)
            }
        }
        NativeBridge.microphoneActive = voicePhraseDetector != null

        if (volumeKeyEnabled) {
            val detector = VolumeKeyDetector(
                context = applicationContext,
                onSequence = { NativeBridge.emit(EVENT_VOLUME_BUTTON) },
            )
            if (detector.start()) {
                volumeKeyDetector = detector
                active.add(CAP_VOLUME)
            }
        }
        NativeBridge.volumeKeyActive = volumeKeyDetector != null

        NativeBridge.activeCapabilities = active
    }

    private fun releaseDetectors() {
        shakeDetector?.stop(sensorManager)
        shakeDetector = null
        fallDetector?.stop(sensorManager)
        fallDetector = null
        voicePhraseDetector?.stop()
        voicePhraseDetector = null
        volumeKeyDetector?.stop()
        volumeKeyDetector = null
    }

    private fun resetBridgeFlags() {
        NativeBridge.serviceRunning = false
        NativeBridge.sensorsActive = false
        NativeBridge.microphoneActive = false
        NativeBridge.volumeKeyActive = false
        NativeBridge.activeCapabilities = emptyList()
    }

    private fun shutdown() {
        releaseDetectors()
        resetBridgeFlags()
        ServiceCompat.stopForeground(this, ServiceCompat.STOP_FOREGROUND_REMOVE)
        stopSelf()
    }

    // ------------------------------------------------------------ notification

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val channel = NotificationChannel(
            CHANNEL_ID,
            "NIRVIKA protection",
            android.app.NotificationManager.IMPORTANCE_LOW,
        ).apply {
            description = "Shown while NIRVIKA emergency monitoring is active."
            setShowBadge(false)
        }
        val manager = getSystemService(Context.NOTIFICATION_SERVICE) as android.app.NotificationManager
        manager.createNotificationChannel(channel)
    }

    private fun startForegroundCompat() {
        ServiceCompat.startForeground(
            this,
            NOTIFICATION_ID,
            buildNotification(),
            computeForegroundServiceType(),
        )
    }

    /**
     * Builds the foregroundServiceType int from the enabled capabilities.
     * LOCATION is always requested because the emergency flow shares the user's
     * position. MICROPHONE is only added when the voice detector is actually
     * going to use the mic, and CAMERA only when a camera capability is enabled.
     * Returns 0 below API 29 where the concept does not exist.
     */
    private fun computeForegroundServiceType(): Int {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) return 0
        var type = ServiceInfo.FOREGROUND_SERVICE_TYPE_LOCATION
        if (voicePhraseEnabled) {
            type = type or ServiceInfo.FOREGROUND_SERVICE_TYPE_MICROPHONE
        }
        if (cameraEnabled) {
            type = type or ServiceInfo.FOREGROUND_SERVICE_TYPE_CAMERA
        }
        return type
    }

    private fun buildNotification(): Notification {
        val caps = NativeBridge.activeCapabilities
        val body = if (caps.isEmpty()) {
            "Preparing protection..."
        } else {
            "Active: " + caps.joinToString(", ") { capabilityLabel(it) }
        }

        val stopIntent = PendingIntent.getService(
            this,
            REQUEST_CODE_STOP,
            Intent(this, ProtectionForegroundService::class.java).apply { action = ACTION_STOP },
            PENDING_INTENT_FLAGS,
        )
        val contentIntent = PendingIntent.getActivity(
            this,
            REQUEST_CODE_CONTENT,
            Intent(this, MainActivity::class.java),
            PENDING_INTENT_FLAGS,
        )

        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setContentTitle("NIRVIKA protection is on")
            .setContentText(body)
            .setStyle(NotificationCompat.BigTextStyle().bigText(body))
            .setSmallIcon(R.mipmap.ic_launcher)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setCategory(NotificationCompat.CATEGORY_SERVICE)
            .setContentIntent(contentIntent)
            .addAction(0, "Stop", stopIntent)
            .build()
    }

    private fun updateNotification() {
        try {
            NotificationManagerCompat.from(this).notify(NOTIFICATION_ID, buildNotification())
        } catch (_: Throwable) {
            // Notification permission may be revoked; the service is still valid.
        }
    }

    private fun capabilityLabel(cap: String): String = when (cap) {
        CAP_SHAKE -> "shake detection"
        CAP_FALL -> "fall detection"
        CAP_VOICE -> "voice phrase"
        CAP_VOLUME -> "volume buttons"
        else -> cap
    }

    companion object {
        const val ACTION_START = "com.nirvika.action.START_PROTECTION"
        const val ACTION_STOP = "com.nirvika.action.STOP_PROTECTION"

        const val CHANNEL_ID = "nirvika_protection"
        const val NOTIFICATION_ID = 4201

        const val EXTRA_SHAKE_ENABLED = "shakeEnabled"
        const val EXTRA_SHAKE_SENSITIVITY = "shakeSensitivity"
        const val EXTRA_VOICE_PHRASE_ENABLED = "voicePhraseEnabled"
        const val EXTRA_VOICE_PHRASE = "voicePhrase"
        const val EXTRA_VOLUME_KEY_ENABLED = "volumeKeyEnabled"
        const val EXTRA_FALL_ENABLED = "fallDetectionEnabled"
        const val EXTRA_CAMERA_ENABLED = "cameraEnabled"

        const val DEFAULT_VOICE_PHRASE = "help me nirvika"
        const val DEFAULT_SENSITIVITY = 0.5

        private const val CAP_SHAKE = "shake"
        private const val CAP_FALL = "fall"
        private const val CAP_VOICE = "voicePhrase"
        private const val CAP_VOLUME = "volumeButton"

        private const val EVENT_SHAKE = "SHAKE"
        private const val EVENT_FALL = "FALL"
        private const val EVENT_VOICE_PHRASE = "VOICE_PHRASE"
        private const val EVENT_VOLUME_BUTTON = "VOLUME_BUTTON"

        private const val REQUEST_CODE_STOP = 4101
        private const val REQUEST_CODE_CONTENT = 4102

        private val PENDING_INTENT_FLAGS =
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE

        /** Starts (or restarts) the foreground service with the given config. */
        fun start(context: Context, config: ServiceConfig) {
            val intent = Intent(context, ProtectionForegroundService::class.java).apply {
                action = ACTION_START
                putExtra(EXTRA_SHAKE_ENABLED, config.shakeEnabled)
                putExtra(EXTRA_SHAKE_SENSITIVITY, config.shakeSensitivity)
                putExtra(EXTRA_VOICE_PHRASE_ENABLED, config.voicePhraseEnabled)
                putExtra(EXTRA_VOICE_PHRASE, config.voicePhrase)
                putExtra(EXTRA_VOLUME_KEY_ENABLED, config.volumeKeyEnabled)
                putExtra(EXTRA_FALL_ENABLED, config.fallDetectionEnabled)
            }
            ContextCompat.startForegroundService(context, intent)
        }

        /** Requests a clean stop. */
        fun stop(context: Context) {
            val intent = Intent(context, ProtectionForegroundService::class.java).apply {
                action = ACTION_STOP
            }
            try {
                // Caller is the foreground Activity, so startService is allowed
                // on all supported API levels.
                context.startService(intent)
            } catch (_: Throwable) {
                context.stopService(Intent(context, ProtectionForegroundService::class.java))
            }
        }

        /**
         * Returns the list of capability keys that CANNOT actually be enabled in
         * the current environment so the UI can be honest with the user:
         *  - "shake" / "fall"  -> no accelerometer
         *  - "voicePhrase"     -> no RECORD_AUDIO permission or no recognizer
         */
        fun computeUnavailable(context: Context, config: ServiceConfig): List<String> {
            val unavailable = mutableListOf<String>()
            val sensors = context.getSystemService(Context.SENSOR_SERVICE) as? SensorManager
            val hasAccelerometer = sensors?.getDefaultSensor(Sensor.TYPE_ACCELEROMETER) != null

            if (config.shakeEnabled && !hasAccelerometer) unavailable.add(CAP_SHAKE)
            if (config.fallDetectionEnabled && !hasAccelerometer) unavailable.add(CAP_FALL)

            if (config.voicePhraseEnabled) {
                val micGranted = ContextCompat.checkSelfPermission(
                    context, Manifest.permission.RECORD_AUDIO,
                ) == PackageManager.PERMISSION_GRANTED
                if (!micGranted || !SpeechRecognizer.isRecognitionAvailable(context)) {
                    unavailable.add(CAP_VOICE)
                }
            }
            return unavailable
        }
    }
}

/** Immutable snapshot of the protection configuration requested by Dart. */
data class ServiceConfig(
    val shakeEnabled: Boolean,
    val shakeSensitivity: Double,
    val voicePhraseEnabled: Boolean,
    val voicePhrase: String,
    val volumeKeyEnabled: Boolean,
    val fallDetectionEnabled: Boolean,
)
