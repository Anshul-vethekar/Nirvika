package com.nirvika.nirvika_mobile

import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.os.SystemClock
import kotlin.math.sqrt

/**
 * Accelerometer-based shake detector.
 *
 * WHY SENSITIVITY IS CONFIGURABLE
 * -------------------------------
 * A single fixed acceleration threshold is a poor fit for all devices: phone
 * mass, spring rate of the case, sensor noise floor, and how the user grips
 * the phone all change how a "shake" appears in the data. NIRVIKA therefore
 * accepts a user sensitivity in [0.0, 1.0] and maps it to a threshold:
 *
 *      thresholdG = 3.2 - sensitivity * 1.4      (clamped to [1.5g, 3.5g])
 *
 *   sensitivity 0.0  -> 3.2g  (must shake very hard, fewest false positives)
 *   sensitivity 1.0  -> 1.8g  (very easy to trigger, most false positives)
 *
 * DETECTION RULE
 * --------------
 * A SHAKE is emitted only after [requiredCrossings] *rising edges* of the
 * magnitude through the threshold occur inside a rolling [windowMs] window,
 * with a [cooldownMs] between emissions. Rising-edge counting (rather than
 * counting every sample above threshold) prevents one sharp spike sampled at
 * SENSOR_DELAY_GAME from being counted as several crossings.
 *
 * The detector is honest about accuracy: it is a heuristic and WILL produce
 * false positives and false negatives. It is a convenience trigger on top of
 * a manual SOS, never the sole safety mechanism.
 */
class ShakeDetector(
    sensitivity: Double,
    private val onShake: (magnitudeG: Double) -> Unit,
    private val requiredCrossings: Int = DEFAULT_CROSSINGS,
    private val windowMs: Long = DEFAULT_WINDOW_MS,
    private val cooldownMs: Long = DEFAULT_COOLDOWN_MS,
) : SensorEventListener {

    private val thresholdG: Double = mapSensitivityToThreshold(sensitivity)
    private var wasAbove: Boolean = false
    private val edgeTimestamps = ArrayDeque<Long>()
    private var lastEmitAt: Long = 0L

    /** @return true if the accelerometer exists and the listener was registered. */
    fun start(sensorManager: SensorManager): Boolean {
        val accelerometer = sensorManager.getDefaultSensor(Sensor.TYPE_ACCELEROMETER)
            ?: return false
        return sensorManager.registerListener(this, accelerometer, SensorManager.SENSOR_DELAY_GAME)
    }

    fun stop(sensorManager: SensorManager) {
        try {
            sensorManager.unregisterListener(this)
        } catch (_: Throwable) {
            // Nothing actionable: the sensor may already be gone.
        }
    }

    override fun onSensorChanged(event: SensorEvent) {
        if (event.sensor.type != Sensor.TYPE_ACCELEROMETER) return
        val magnitudeG = magnitudeG(event)
        val now = SystemClock.elapsedRealtime()
        val above = magnitudeG >= thresholdG

        if (above && !wasAbove) {
            edgeTimestamps.addLast(now)
            while (edgeTimestamps.isNotEmpty() && now - edgeTimestamps.first() > windowMs) {
                edgeTimestamps.removeFirst()
            }
            if (edgeTimestamps.size >= requiredCrossings && now - lastEmitAt >= cooldownMs) {
                lastEmitAt = now
                edgeTimestamps.clear()
                onShake(magnitudeG)
            }
        }
        wasAbove = above
    }

    override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) = Unit

    companion object {
        /** Standard gravity in m/s^2. */
        const val G = 9.80665
        const val DEFAULT_CROSSINGS = 3
        const val DEFAULT_WINDOW_MS = 1200L
        const val DEFAULT_COOLDOWN_MS = 5000L
        const val MIN_THRESHOLD_G = 1.5
        const val MAX_THRESHOLD_G = 3.5

        /** Acceleration magnitude (raw sensor units) converted to multiples of g. */
        fun magnitudeG(event: SensorEvent): Double {
            val x = event.values[0].toDouble()
            val y = event.values[1].toDouble()
            val z = event.values[2].toDouble()
            return sqrt(x * x + y * y + z * z) / G
        }

        /** Maps a 0..1 sensitivity to a g threshold (see class KDoc). */
        fun mapSensitivityToThreshold(sensitivity: Double): Double {
            val s = sensitivity.coerceIn(0.0, 1.0)
            return (3.2 - s * 1.4).coerceIn(MIN_THRESHOLD_G, MAX_THRESHOLD_G)
        }

        /**
         * Heuristic recommended threshold derived from a calibration run:
         * 70% of the observed peak shake, but never below the resting baseline
         * plus a small margin, clamped to the valid range.
         */
        fun recommendedThresholdFromPeak(peakG: Double, averageG: Double): Double {
            val fromPeak = peakG * 0.7
            val fromBaseline = averageG + 0.4
            return maxOf(fromPeak, fromBaseline, MIN_THRESHOLD_G).coerceAtMost(MAX_THRESHOLD_G)
        }
    }
}

/** Snapshot captured by a [ShakeCalibrationListener] run. */
data class CalibrationSnapshot(
    val maxMagnitudeG: Double,
    val averageMagnitudeG: Double,
    val samples: Int,
)

/**
 * Passive accelerometer listener used only during a bounded calibration window.
 * It records raw magnitudes and reports the peak, mean and sample count.
 */
class ShakeCalibrationListener : SensorEventListener {

    private var maxG: Double = 0.0
    private var sum: Double = 0.0
    private var count: Int = 0

    override fun onSensorChanged(event: SensorEvent) {
        if (event.sensor.type != Sensor.TYPE_ACCELEROMETER) return
        val g = ShakeDetector.magnitudeG(event)
        if (g > maxG) maxG = g
        sum += g
        count++
    }

    override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) = Unit

    fun snapshot(): CalibrationSnapshot =
        CalibrationSnapshot(maxG, if (count > 0) sum / count else 0.0, count)
}
