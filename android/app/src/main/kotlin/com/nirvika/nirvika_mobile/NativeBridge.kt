package com.nirvika.nirvika_mobile

import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.EventChannel

/**
 * Shared bridge between the Flutter engine and the native Android layer.
 *
 * This singleton exists so that detectors living inside the long-lived
 * [ProtectionForegroundService] can forward events to Dart even though the
 * Flutter engine (and therefore the [EventChannel.EventSink]) is owned by
 * [MainActivity]. The service obtains the sink from here at emit time.
 *
 * Thread-safety:
 *  - [setEventSink] is called from the main thread by the Flutter engine.
 *  - [emit] may be called from any thread (sensor callbacks, broadcast
 *    receivers, recognizer callbacks). All sinks are invoked on the main
 *    thread, as required by the Flutter platform channel contract.
 *
 * The status flags below are a *snapshot* of the running service state so that
 * `protectionStatus` can be answered synchronously from MainActivity without
 * binding to the service.
 */
object NativeBridge {

    private val mainHandler = Handler(Looper.getMainLooper())

    @Volatile
    private var eventSink: EventChannel.EventSink? = null

    /** True while [ProtectionForegroundService] is alive. */
    @Volatile
    var serviceRunning: Boolean = false

    /** True when the accelerometer detector(s) are registered. */
    @Volatile
    var sensorsActive: Boolean = false

    /** True when the microphone is being monitored by the voice detector. */
    @Volatile
    var microphoneActive: Boolean = false

    /** True when the volume-key detector has been registered. */
    @Volatile
    var volumeKeyActive: Boolean = false

    /** Human-readable names of the capabilities currently active. */
    @Volatile
    var activeCapabilities: List<String> = emptyList()

    fun setEventSink(sink: EventChannel.EventSink?) {
        eventSink = sink
    }

    /**
     * Emits a detection event to Dart on the EventChannel.
     *
     * @param type one of "SHAKE", "FALL", "VOICE_PHRASE", "VOLUME_BUTTON".
     * @param magnitude acceleration magnitude in g (only meaningful for SHAKE/FALL).
     */
    fun emit(type: String, magnitude: Double? = null) {
        val sink = eventSink ?: return
        val payload = HashMap<String, Any?>()
        payload["type"] = type
        if (magnitude != null) payload["magnitude"] = magnitude
        payload["at"] = System.currentTimeMillis()
        mainHandler.post { sink.success(payload) }
    }
}
