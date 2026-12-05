package com.nirvika.nirvika_mobile

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.database.ContentObserver
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.provider.Settings
import androidx.core.content.ContextCompat

/**
 * Detects a rapid sequence of volume-button presses (default 3 presses within
 * 1500 ms) and emits a VOLUME_BUTTON trigger.
 *
 * PLATFORM LIMITATION (READ THIS)
 * -------------------------------
 * Android exposes NO public, first-class API to observe physical volume-key
 * presses. Any implementation relies on side effects, and this one uses two of
 * them:
 *   1. A [ContentObserver] on the system settings URIs for the volume streams
 *      ("volume_up"/"volume_down" plus the real per-stream keys). On some OEM
 *      ROMs these settings are updated when the keys are pressed.
 *   2. A dynamically registered receiver for the hidden
 *      "android.media.VOLUME_CHANGED_ACTION" broadcast.
 *
 * Consequences:
 *  - This WORKS ONLY WHERE THE OEM/ANDROID VERSION DELIVERS ONE OF THESE
 *    SIGNALS to a foreground/background-limited app. On many devices it simply
 *    never fires, or fires only while the app is in the foreground.
 *  - It CANNOT be relied upon as the sole emergency trigger. NIRVIKA always
 *    provides a manual SOS button as the guaranteed path.
 *  - We deliberately DO NOT request accessibility permissions to intercept key
 *    events: doing so would give NIRVIKA the power to read the whole UI, which
 *    is unacceptable for a safety app that must be trustworthy.
 *
 * `start()` therefore only reports failure when registration itself throws;
 * otherwise it reports "started" and lets [ProtectionForegroundService]
 * surface the uncertainty to the user.
 */
class VolumeKeyDetector(
    private val context: Context,
    private val onSequence: () -> Unit,
    private val requiredPresses: Int = DEFAULT_PRESSES,
    private val windowMs: Long = DEFAULT_WINDOW_MS,
    private val debounceMs: Long = DEFAULT_DEBOUNCE_MS,
) {

    private val pressTimestamps = ArrayDeque<Long>()
    private var lastCountedAt: Long = 0L

    private val contentObserver = object : ContentObserver(Handler(Looper.getMainLooper())) {
        override fun onChange(selfChange: Boolean, uri: android.net.Uri?) {
            registerPress()
        }
    }

    private val volumeBroadcastReceiver = object : BroadcastReceiver() {
        override fun onReceive(receiverContext: Context?, intent: Intent?) {
            if (intent?.action == VOLUME_CHANGED_ACTION) registerPress()
        }
    }

    /** @return true if the observers registered successfully. */
    fun start(): Boolean {
        return try {
            val resolver = context.contentResolver
            // URIs named by the integration contract.
            resolver.registerContentObserver(
                Settings.System.getUriFor("volume_up"), false, contentObserver,
            )
            resolver.registerContentObserver(
                Settings.System.getUriFor("volume_down"), false, contentObserver,
            )
            // Real per-stream volume keys so this actually fires on devices
            // that write those settings when the buttons are pressed.
            for (key in STREAM_VOLUME_KEYS) {
                resolver.registerContentObserver(
                    Settings.System.getUriFor(key), false, contentObserver,
                )
            }
            val filter = IntentFilter(VOLUME_CHANGED_ACTION)
            ContextCompat.registerReceiver(
                context,
                volumeBroadcastReceiver,
                filter,
                ContextCompat.RECEIVER_NOT_EXPORTED,
            )
            true
        } catch (_: Throwable) {
            false
        }
    }

    fun stop() {
        try {
            context.contentResolver.unregisterContentObserver(contentObserver)
        } catch (_: Throwable) {
            // No-op.
        }
        try {
            context.unregisterReceiver(volumeBroadcastReceiver)
        } catch (_: Throwable) {
            // No-op.
        }
    }

    private fun registerPress() {
        val now = SystemClock.elapsedRealtime()
        // Debounce: one physical press can surface via both the observer and
        // the broadcast, so ignore near-simultaneous duplicates.
        if (now - lastCountedAt < debounceMs) return
        lastCountedAt = now

        pressTimestamps.addLast(now)
        while (pressTimestamps.isNotEmpty() && now - pressTimestamps.first() > windowMs) {
            pressTimestamps.removeFirst()
        }
        if (pressTimestamps.size >= requiredPresses) {
            pressTimestamps.clear()
            onSequence()
        }
    }

    companion object {
        /** Hidden system broadcast emitted by AudioService on volume changes. */
        const val VOLUME_CHANGED_ACTION = "android.media.VOLUME_CHANGED_ACTION"
        const val DEFAULT_PRESSES = 3
        const val DEFAULT_WINDOW_MS = 1500L
        const val DEFAULT_DEBOUNCE_MS = 90L

        private val STREAM_VOLUME_KEYS = listOf(
            "volume_music",
            "volume_ring",
            "volume_notification",
            "volume_system",
            "volume_voice",
            "volume_alarm",
        )
    }
}
