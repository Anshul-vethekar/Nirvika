package com.nirvika.nirvika_mobile

import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.os.SystemClock

/**
 * Heuristic, NON-MEDICAL fall detector.
 *
 * !! THIS IS *POSSIBLE* FALL DETECTION, NOT A MEDICALLY VALIDATED ALGORITHM !!
 *
 * It looks for the classic free-fall signature:
 *   1. a low-g window where the measured magnitude drops below [lowGThreshold]
 *      (device momentarily in free fall), followed within [impactWindowMs] by
 *   2. a high-g impact where the magnitude exceeds [impactGThreshold]
 *      (the body/device hitting a surface).
 *
 * This pattern is ALSO produced by dropping the phone on a bed, tossing it on
 * a sofa, or riding a rollercoaster, and it is MISSED when a fall is soft or
 * the phone is held. Therefore the app MUST always ask the user to confirm a
 * detected fall (with a countdown) and MUST NOT silently treat it as a
 * confirmed emergency. NIRVIKA surfaces this honestly in the UI.
 */
class FallDetector(
    private val onFall: (magnitudeG: Double) -> Unit,
    private val lowGThreshold: Double = DEFAULT_LOW_G,
    private val impactGThreshold: Double = DEFAULT_IMPACT_G,
    private val impactWindowMs: Long = DEFAULT_WINDOW_MS,
    private val cooldownMs: Long = DEFAULT_COOLDOWN_MS,
) : SensorEventListener {

    private var lowGAt: Long = 0L
    private var lastEmitAt: Long = 0L

    fun start(sensorManager: SensorManager): Boolean {
        val accelerometer = sensorManager.getDefaultSensor(Sensor.TYPE_ACCELEROMETER)
            ?: return false
        return sensorManager.registerListener(this, accelerometer, SensorManager.SENSOR_DELAY_GAME)
    }

    fun stop(sensorManager: SensorManager) {
        try {
            sensorManager.unregisterListener(this)
        } catch (_: Throwable) {
            // No-op.
        }
    }

    override fun onSensorChanged(event: SensorEvent) {
        if (event.sensor.type != Sensor.TYPE_ACCELEROMETER) return
        val magnitudeG = ShakeDetector.magnitudeG(event)
        val now = SystemClock.elapsedRealtime()

        if (magnitudeG < lowGThreshold) {
            if (lowGAt == 0L) lowGAt = now
            return
        }

        if (lowGAt != 0L) {
            val elapsed = now - lowGAt
            if (elapsed <= impactWindowMs &&
                magnitudeG >= impactGThreshold &&
                now - lastEmitAt >= cooldownMs
            ) {
                lastEmitAt = now
                lowGAt = 0L
                onFall(magnitudeG)
                return
            }
            if (elapsed > impactWindowMs) {
                // Free-fall window expired without an impact; reset.
                lowGAt = 0L
            }
        }
    }

    override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) = Unit

    companion object {
        const val DEFAULT_LOW_G = 0.4
        const val DEFAULT_IMPACT_G = 2.5
        const val DEFAULT_WINDOW_MS = 1500L
        const val DEFAULT_COOLDOWN_MS = 8000L
    }
}
