package com.nirvika.nirvika_mobile

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.hardware.Camera
import android.media.MediaRecorder
import android.os.Build
import android.os.SystemClock
import androidx.core.content.ContextCompat
import java.io.File

/**
 * Real audio and video evidence capture using [MediaRecorder].
 *
 * AUTHENTICITY RULES:
 *  - Audio is fully implemented (AAC in an MPEG-4 container) and reports the
 *    real file path, duration and size. Nothing is faked.
 *  - Video is a best-effort attempt. Modern Android needs a bound camera/surface
 *    (normally CameraX or Camera2) to record video. If a camera cannot be bound
 *    in this context, we return a clear `error` string instead of pretending it
 *    worked.
 *  - On any failure we surface the exception message; we never report success
 *    for a recording that did not actually start.
 */
class MediaCaptureManager(private val context: Context) {

    private enum class Kind { NONE, AUDIO, VIDEO }

    private var recorder: MediaRecorder? = null
    private var boundCamera: Camera? = null
    private var kind: Kind = Kind.NONE
    private var currentPath: String = ""
    private var startedAtElapsed: Long = 0L

    // --------------------------------------------------------------- audio

    /** @return {started, path, error} */
    fun startAudioRecording(incidentRef: String): Map<String, Any?> {
        if (!hasPermission(Manifest.permission.RECORD_AUDIO)) {
            return startFailure("RECORD_AUDIO permission not granted")
        }
        if (kind != Kind.NONE) {
            return startFailure("A capture is already in progress")
        }
        return try {
            val file = newFile("audio", incidentRef, "m4a")
            val mediaRecorder = newMediaRecorder()
            mediaRecorder.apply {
                setAudioSource(MediaRecorder.AudioSource.MIC)
                setOutputFormat(MediaRecorder.OutputFormat.MPEG_4)
                setAudioEncoder(MediaRecorder.AudioEncoder.AAC)
                setAudioEncodingBitRate(AUDIO_BIT_RATE)
                setAudioSamplingRate(AUDIO_SAMPLE_RATE)
                setOutputFile(file.absolutePath)
                prepare()
                start()
            }
            recorder = mediaRecorder
            kind = Kind.AUDIO
            currentPath = file.absolutePath
            startedAtElapsed = SystemClock.elapsedRealtime()
            mapOf("started" to true, "path" to currentPath, "error" to null)
        } catch (t: Throwable) {
            releaseRecorder()
            startFailure(t.message ?: t.javaClass.simpleName)
        }
    }

    /** @return {path, durationSeconds, sizeBytes, error} */
    fun stopAudioRecording(): Map<String, Any?> {
        if (kind != Kind.AUDIO) {
            return stopResult(0, "Not recording")
        }
        val durationSeconds = (elapsedSeconds()).toInt()
        val stopError = try {
            recorder?.stop()
            null
        } catch (t: Throwable) {
            t.message ?: t.javaClass.simpleName
        } finally {
            releaseRecorder()
        }
        return stopResult(durationSeconds, stopError)
    }

    // --------------------------------------------------------------- video

    /** @return {started, path, error} */
    @Suppress("DEPRECATION")
    fun startVideoRecording(incidentRef: String): Map<String, Any?> {
        if (!hasPermission(Manifest.permission.CAMERA)) {
            return startFailure("CAMERA permission not granted")
        }
        if (kind != Kind.NONE) {
            return startFailure("A capture is already in progress")
        }
        var boundCameraRef: Camera? = null
        return try {
            val camera = Camera.open() ?: return startFailure("No camera available on this device")
            boundCameraRef = camera
            camera.unlock()

            val hasMic = hasPermission(Manifest.permission.RECORD_AUDIO)
            val file = newFile("video", incidentRef, "mp4")
            val mediaRecorder = newMediaRecorder().apply {
                setCamera(camera)
                setVideoSource(MediaRecorder.VideoSource.CAMERA)
                if (hasMic) setAudioSource(MediaRecorder.AudioSource.MIC)
                setOutputFormat(MediaRecorder.OutputFormat.MPEG_4)
                setVideoEncoder(MediaRecorder.VideoEncoder.H264)
                if (hasMic) setAudioEncoder(MediaRecorder.AudioEncoder.AAC)
                setOutputFile(file.absolutePath)
                prepare()
                start()
            }
            recorder = mediaRecorder
            this.boundCamera = camera
            kind = Kind.VIDEO
            currentPath = file.absolutePath
            startedAtElapsed = SystemClock.elapsedRealtime()
            mapOf("started" to true, "path" to currentPath, "error" to null)
        } catch (t: Throwable) {
            try {
                boundCameraRef?.lock()
            } catch (_: Throwable) {
                // Ignored.
            }
            try {
                boundCameraRef?.release()
            } catch (_: Throwable) {
                // Ignored.
            }
            releaseRecorder()
            // Honest failure: the legacy camera binding is not dependable on all
            // devices/contexts. A CameraX integration would be required otherwise.
            startFailure(
                "Video recording could not be started in this context " +
                    "(${t.javaClass.simpleName}: ${t.message}); " +
                    "a bound camera (CameraX) is required.",
            )
        }
    }

    /** @return {path, durationSeconds, error} */
    fun stopVideoRecording(): Map<String, Any?> {
        if (kind != Kind.VIDEO) {
            return mapOf(
                "path" to currentPath,
                "durationSeconds" to 0,
                "error" to "Not recording video",
            )
        }
        val durationSeconds = (elapsedSeconds()).toInt()
        val stopError = try {
            recorder?.stop()
            null
        } catch (t: Throwable) {
            t.message ?: t.javaClass.simpleName
        } finally {
            releaseRecorder()
        }
        return mapOf(
            "path" to currentPath,
            "durationSeconds" to durationSeconds,
            "error" to stopError,
        )
    }

    // --------------------------------------------------------------- helpers

    private fun elapsedSeconds(): Long {
        if (startedAtElapsed == 0L) return 0L
        return (SystemClock.elapsedRealtime() - startedAtElapsed) / 1000L
    }

    private fun stopResult(durationSeconds: Int, error: String?): Map<String, Any?> {
        val path = currentPath
        val sizeBytes = if (path.isNotEmpty()) File(path).length() else 0L
        // Clear state after a stop snapshot regardless of outcome.
        releaseRecorder()
        return mapOf(
            "path" to path,
            "durationSeconds" to durationSeconds,
            "sizeBytes" to sizeBytes,
            "error" to error,
        )
    }

    private fun startFailure(message: String): Map<String, Any?> =
        mapOf("started" to false, "path" to "", "error" to message)

    private fun releaseRecorder() {
        try {
            recorder?.reset()
        } catch (_: Throwable) {
            // Ignored.
        }
        try {
            recorder?.release()
        } catch (_: Throwable) {
            // Ignored.
        }
        recorder = null

        try {
            boundCamera?.lock()
        } catch (_: Throwable) {
            // Ignored.
        }
        try {
            boundCamera?.release()
        } catch (_: Throwable) {
            // Ignored.
        }
        boundCamera = null

        kind = Kind.NONE
        startedAtElapsed = 0L
    }

    @Suppress("DEPRECATION")
    private fun newMediaRecorder(): MediaRecorder =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) MediaRecorder(context) else MediaRecorder()

    private fun evidenceDir(): File {
        val base = context.getExternalFilesDir(null) ?: context.filesDir
        val dir = File(base, "evidence")
        if (!dir.exists()) dir.mkdirs()
        return dir
    }

    private fun newFile(prefix: String, incidentRef: String, extension: String): File {
        val safeRef = incidentRef.filter { it.isLetterOrDigit() || it == '-' || it == '_' }
            .ifEmpty { "incident" }
        return File(evidenceDir(), "${prefix}_${safeRef}_${System.currentTimeMillis()}.$extension")
    }

    private fun hasPermission(permission: String): Boolean =
        ContextCompat.checkSelfPermission(context, permission) == PackageManager.PERMISSION_GRANTED

    companion object {
        private const val AUDIO_BIT_RATE = 96_000
        private const val AUDIO_SAMPLE_RATE = 44_100
    }
}
