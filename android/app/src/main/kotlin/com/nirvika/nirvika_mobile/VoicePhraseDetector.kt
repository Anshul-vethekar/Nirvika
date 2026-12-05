package com.nirvika.nirvika_mobile

import android.Manifest
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.speech.RecognitionListener
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import androidx.core.content.ContextCompat
import java.util.Locale

/**
 * Listens for a user-configured safe phrase using the on-device/OS speech
 * recognizer, and ONLY matches locally. Nothing is uploaded by NIRVIKA itself;
 * the OS recognizer may or may not use the network depending on the device and
 * the EXTRA_PREFER_OFFLINE hint, which is why we never claim full offline
 * operation.
 *
 * REAL LIMITATIONS (the app must be honest about all of these):
 *  - It works ONLY while the foreground service is alive and the persistent
 *    notification is showing. If the user or the OS stops the service, listening
 *    stops immediately.
 *  - It requires the RECORD_AUDIO runtime permission. Without it, `start()`
 *    fails and [unavailableReason] explains why.
 *  - Android may still restrict, throttle, or terminate background microphone
 *    access (battery savers, OEM "app freeze" features, Doze). Continuous
 *    recognition is inherently best-effort.
 *  - It does NOT work when the phone is off, when the microphone is in use by
 *    a phone call, or when another app holds audio focus in a way the recognizer
 *    cannot share.
 *  - It is a convenience trigger only. NIRVIKA ALWAYS provides a manual SOS
 *    fallback; voice detection must never be the only way to raise an alarm.
 *
 * The recognizer has no true "continuous listening" mode, so the detector
 * re-arms itself after each result / on the recoverable errors
 * (`ERROR_NO_MATCH`, `ERROR_SPEECH_TIMEOUT`, `ERROR_RECOGNIZER_BUSY`), with a
 * short delay to avoid a busy loop.
 */
class VoicePhraseDetector(
    private val context: Context,
    private val phrase: String,
    private val onPhraseDetected: (transcript: String) -> Unit,
    private val cooldownMs: Long = DEFAULT_COOLDOWN_MS,
    private val restartDelayMs: Long = DEFAULT_RESTART_DELAY_MS,
) {

    private val mainHandler = Handler(Looper.getMainLooper())
    private val normalizedTarget: String = normalize(phrase)

    private var recognizer: SpeechRecognizer? = null
    private var running = false
    private var lastEmitAt = 0L

    /** Non-null when the detector cannot run; explains the reason honestly. */
    var unavailableReason: String? = null
        private set

    /** True when this device has a speech recognition service installed. */
    fun isRecognizerAvailable(): Boolean = SpeechRecognizer.isRecognitionAvailable(context)

    /**
     * Starts continuous listening.
     * @return true only when the recognizer is available and the mic permission
     *         is granted; otherwise false and [unavailableReason] is set.
     */
    fun start(): Boolean {
        if (!isRecognizerAvailable()) {
            unavailableReason = "No speech recognizer available on this device"
            return false
        }
        if (ContextCompat.checkSelfPermission(context, Manifest.permission.RECORD_AUDIO) !=
            PackageManager.PERMISSION_GRANTED
        ) {
            unavailableReason = "RECORD_AUDIO permission not granted"
            return false
        }
        unavailableReason = null
        running = true
        // SpeechRecognizer must be created and used on the main thread.
        mainHandler.post { createAndListen() }
        return true
    }

    /** Stops listening and releases the recognizer. Safe to call repeatedly. */
    fun stop() {
        running = false
        mainHandler.removeCallbacksAndMessages(null)
        destroyRecognizer()
    }

    private fun createAndListen() {
        if (!running) return
        destroyRecognizer()
        try {
            recognizer = SpeechRecognizer.createSpeechRecognizer(context).apply {
                setRecognitionListener(listener)
            }
            recognizer?.startListening(buildRecognizerIntent())
        } catch (t: Throwable) {
            unavailableReason = t.message ?: "Speech recognizer failed to start"
            stop()
        }
    }

    private fun restartListening() {
        if (!running) return
        mainHandler.postDelayed({ createAndListen() }, restartDelayMs)
    }

    private fun destroyRecognizer() {
        val current = recognizer ?: return
        recognizer = null
        try {
            current.stopListening()
        } catch (_: Throwable) {
            // Ignored.
        }
        try {
            current.destroy()
        } catch (_: Throwable) {
            // Ignored.
        }
    }

    private fun buildRecognizerIntent(): Intent =
        Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
            putExtra(
                RecognizerIntent.EXTRA_LANGUAGE_MODEL,
                RecognizerIntent.LANGUAGE_MODEL_FREE_FORM,
            )
            putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, true)
            putExtra(RecognizerIntent.EXTRA_PREFER_OFFLINE, true)
        }

    private val listener = object : RecognitionListener {
        override fun onPartialResults(partialResults: Bundle?) {
            handleResults(partialResults)
        }

        override fun onResults(results: Bundle?) {
            handleResults(results)
            restartListening()
        }

        override fun onError(error: Int) {
            when (error) {
                SpeechRecognizer.ERROR_NO_MATCH,
                SpeechRecognizer.ERROR_SPEECH_TIMEOUT,
                SpeechRecognizer.ERROR_RECOGNIZER_BUSY,
                SpeechRecognizer.ERROR_CLIENT,
                -> restartListening()

                SpeechRecognizer.ERROR_INSUFFICIENT_PERMISSIONS -> {
                    unavailableReason = "RECORD_AUDIO permission not granted"
                    stop()
                }

                else -> restartListening()
            }
        }

        override fun onReadyForSpeech(params: Bundle?) = Unit
        override fun onBeginningOfSpeech() = Unit
        override fun onRmsChanged(rmsdB: Float) = Unit
        override fun onBufferReceived(buffer: ByteArray?) = Unit
        override fun onEndOfSpeech() = Unit
        override fun onEvent(eventType: Int, params: Bundle?) = Unit
    }

    private fun handleResults(bundle: Bundle?) {
        val heard = collectStrings(bundle) ?: return
        if (heard.isEmpty()) return
        val transcript = heard.joinToString(" ")
        if (!matches(phrase, transcript)) return

        val now = SystemClock.elapsedRealtime()
        if (now - lastEmitAt < cooldownMs) return
        lastEmitAt = now
        onPhraseDetected(transcript)
    }

    private fun collectStrings(bundle: Bundle?): List<String>? {
        val list = bundle?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)
        if (list.isNullOrEmpty()) return null
        return list.filterNotNull()
    }

    companion object {
        const val DEFAULT_COOLDOWN_MS = 8000L
        const val DEFAULT_RESTART_DELAY_MS = 350L

        /**
         * Case-insensitive, whitespace/punctuation-normalised containment match.
         * Matching the phrase anywhere inside the transcript is robust to the
         * leading/trailing words the recognizer tacks on.
         */
        fun matches(target: String, transcript: String): Boolean {
            val t = normalize(target)
            if (t.isEmpty()) return false
            return normalize(transcript).contains(t)
        }

        /** Lower-cases and collapses all non letter/digit runs into single spaces. */
        fun normalize(text: String): String =
            text.lowercase(Locale.ROOT)
                .replace(NON_ALNUM_REGEX, " ")
                .trim()
                .replace(WHITESPACE_REGEX, " ")

        private val NON_ALNUM_REGEX = Regex("[^\\p{L}\\p{N}]+")
        private val WHITESPACE_REGEX = Regex("\\s+")
    }
}
