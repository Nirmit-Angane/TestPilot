package com.smoothoperator.testpilot

import android.app.Activity
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.hardware.display.DisplayManager
import android.hardware.display.VirtualDisplay
import android.media.MediaRecorder
import android.media.projection.MediaProjection
import android.media.projection.MediaProjectionManager
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import java.io.File

/**
 * Foreground service (`mediaProjection`) that records the device screen to MP4
 * during a test session using single-use MediaProjection consent.
 */
class RecorderService : Service() {

    companion object {
        private const val CHANNEL_ID = "testpilot_recorder_channel"
        private const val NOTIFICATION_ID = 4102

        @Volatile
        private var consentResultCode: Int? = null
        @Volatile
        private var consentData: Intent? = null
        @Volatile
        var currentOutputPath: String? = null
            private set
        @Volatile
        var isRecording: Boolean = false
            private set

        fun setConsent(resultCode: Int, data: Intent?) {
            if (resultCode == Activity.RESULT_OK && data != null) {
                consentResultCode = resultCode
                consentData = data
            } else {
                consentResultCode = null
                consentData = null
            }
        }

        fun hasConsent(): Boolean = consentResultCode == Activity.RESULT_OK && consentData != null

        fun start(context: Context, outputPath: String) {
            currentOutputPath = outputPath
            val intent = Intent(context, RecorderService::class.java).apply {
                putExtra("outputPath", outputPath)
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                context.startForegroundService(intent)
            } else {
                context.startService(intent)
            }
        }

        fun stop(context: Context): String? {
            val path = currentOutputPath
            context.stopService(Intent(context, RecorderService::class.java))
            isRecording = false
            return path
        }
    }

    private var mediaProjection: MediaProjection? = null
    private var virtualDisplay: VirtualDisplay? = null
    private var mediaRecorder: MediaRecorder? = null

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        createNotificationChannel()
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }
        val notification = builder
            .setContentTitle("TestPilot screen recording")
            .setContentText("Recording session evidence")
            .setSmallIcon(R.mipmap.ic_launcher)
            .setOngoing(true)
            .build()

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            startForeground(
                NOTIFICATION_ID,
                notification,
                ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PROJECTION,
            )
        } else {
            startForeground(NOTIFICATION_ID, notification)
        }

        val code = consentResultCode
        val data = consentData
        val outputPath = intent?.getStringExtra("outputPath") ?: currentOutputPath
        // Consume single-use MediaProjection consent token.
        consentResultCode = null
        consentData = null

        if (code == Activity.RESULT_OK && data != null && !outputPath.isNullOrBlank()) {
            startCapture(code, data, outputPath)
        } else {
            stopSelf()
        }

        return START_NOT_STICKY
    }

    private fun startCapture(resultCode: Int, data: Intent, outputPath: String) {
        try {
            val mpm = getSystemService(Context.MEDIA_PROJECTION_SERVICE) as MediaProjectionManager
            val projection = mpm.getMediaProjection(resultCode, data) ?: run {
                stopSelf()
                return
            }
            mediaProjection = projection

            val file = File(outputPath).apply { parentFile?.mkdirs() }
            val dm = resources.displayMetrics
            val width = 720
            val rawHeight = if (dm.widthPixels > 0) {
                ((dm.heightPixels.toFloat() / dm.widthPixels.toFloat()) * width).toInt()
            } else {
                1280
            }
            // Align height to multiple of 16 for hardware H.264 encoder compatibility.
            val height = (((rawHeight + 15) / 16) * 16).coerceAtLeast(320)

            val recorder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                MediaRecorder(this)
            } else {
                @Suppress("DEPRECATION")
                MediaRecorder()
            }
            recorder.apply {
                setVideoSource(MediaRecorder.VideoSource.SURFACE)
                setOutputFormat(MediaRecorder.OutputFormat.MPEG_4)
                setOutputFile(file.absolutePath)
                setVideoSize(width, height)
                setVideoEncoder(MediaRecorder.VideoEncoder.H264)
                setVideoEncodingBitRate(4_000_000)
                setVideoFrameRate(30)
                prepare()
            }
            mediaRecorder = recorder

            projection.registerCallback(
                object : MediaProjection.Callback() {
                    override fun onStop() {
                        stopCapture()
                    }
                },
                Handler(Looper.getMainLooper()),
            )

            virtualDisplay = projection.createVirtualDisplay(
                "TestPilotRecorder",
                width,
                height,
                dm.densityDpi,
                DisplayManager.VIRTUAL_DISPLAY_FLAG_AUTO_MIRROR,
                recorder.surface,
                null,
                null,
            )

            recorder.start()
            isRecording = true
        } catch (_: Throwable) {
            stopCapture()
            stopSelf()
        }
    }

    private fun stopCapture() {
        isRecording = false
        try {
            mediaRecorder?.stop()
        } catch (_: Throwable) {}
        try {
            mediaRecorder?.reset()
            mediaRecorder?.release()
        } catch (_: Throwable) {}
        mediaRecorder = null

        try {
            virtualDisplay?.release()
        } catch (_: Throwable) {}
        virtualDisplay = null

        try {
            mediaProjection?.stop()
        } catch (_: Throwable) {}
        mediaProjection = null
    }

    override fun onDestroy() {
        stopCapture()
        super.onDestroy()
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
            val channel = NotificationChannel(
                CHANNEL_ID,
                "TestPilot Screen Recording",
                NotificationManager.IMPORTANCE_LOW,
            )
            nm?.createNotificationChannel(channel)
        }
    }
}
