package com.smoothoperator.testpilot

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.graphics.drawable.Icon
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import java.io.File
import java.io.FileInputStream
import java.io.FileOutputStream
import java.io.IOException
import java.net.ConnectException
import java.net.HttpURLConnection
import java.net.SocketTimeoutException
import java.net.URL
import java.net.UnknownHostException
import java.security.MessageDigest
import java.util.Locale
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicBoolean
import java.util.concurrent.atomic.AtomicLong

/**
 * Foreground service that downloads the on-device AI model in the background
 * with HTTP Range pause/resume, persistent progress notification, and
 * SHA-256 verification before promoting the `.part` file.
 */
class ModelDownloadService : Service() {

    data class DownloadSnapshot(
        val state: String = "idle", // idle | downloading | paused | verifying | completed | error
        val downloadedBytes: Long = 0L,
        val totalBytes: Long = 0L,
        val destPath: String = "",
        val modelName: String = "Gemma 4 E2B",
        val errorCode: String? = null,
        val message: String? = null,
    ) {
        fun toEventMap(): HashMap<String, Any?> = hashMapOf(
            "type" to "model_download_status",
            "timestampMs" to System.currentTimeMillis(),
            "state" to state,
            "downloadedBytes" to downloadedBytes,
            "totalBytes" to totalBytes,
            "destPath" to destPath,
            "modelName" to modelName,
            "errorCode" to errorCode,
            "message" to message,
        )
    }

    companion object {
        private const val CHANNEL_ID = "testpilot_model_download_channel"
        private const val NOTIFICATION_ID = 4102

        const val ACTION_START_OR_RESUME = "com.smoothoperator.testpilot.action.MODEL_DOWNLOAD_START"
        const val ACTION_PAUSE = "com.smoothoperator.testpilot.action.MODEL_DOWNLOAD_PAUSE"
        const val ACTION_CANCEL = "com.smoothoperator.testpilot.action.MODEL_DOWNLOAD_CANCEL"

        private const val EXTRA_URL = "url"
        private const val EXTRA_DEST_PATH = "destPath"
        private const val EXTRA_EXPECTED_BYTES = "expectedBytes"
        private const val EXTRA_SHA256 = "sha256"
        private const val EXTRA_MODEL_NAME = "modelName"

        private val mainHandler = Handler(Looper.getMainLooper())
        private val executor = Executors.newSingleThreadExecutor()
        private val pauseRequested = AtomicBoolean(false)
        private val cancelRequested = AtomicBoolean(false)
        private val activeGeneration = AtomicLong(0L)

        @Volatile
        private var activeConnection: HttpURLConnection? = null

        @Volatile
        private var lastUrl: String = ""

        @Volatile
        private var lastDestPath: String = ""

        @Volatile
        private var lastExpectedBytes: Long = 0L

        @Volatile
        private var lastSha256: String = ""

        @Volatile
        private var lastModelName: String = "Gemma 4 E2B"

        @Volatile
        private var snapshot: DownloadSnapshot = DownloadSnapshot()

        @Volatile
        private var eventListener: ((Map<String, Any?>) -> Unit)? = null

        fun setEventListener(listener: ((Map<String, Any?>) -> Unit)?) {
            eventListener = listener
        }

        fun getStatusMap(): HashMap<String, Any?> = snapshot.toEventMap()

        private fun publish(newSnapshot: DownloadSnapshot) {
            snapshot = newSnapshot
            val payload = newSnapshot.toEventMap()
            mainHandler.post {
                eventListener?.invoke(payload)
            }
        }

        fun startOrResume(
            context: Context,
            url: String,
            destPath: String,
            expectedBytes: Long,
            sha256: String,
            modelName: String,
        ) {
            lastUrl = url
            lastDestPath = destPath
            lastExpectedBytes = expectedBytes
            lastSha256 = sha256
            lastModelName = modelName

            val intent = Intent(context, ModelDownloadService::class.java).apply {
                action = ACTION_START_OR_RESUME
                putExtra(EXTRA_URL, url)
                putExtra(EXTRA_DEST_PATH, destPath)
                putExtra(EXTRA_EXPECTED_BYTES, expectedBytes)
                putExtra(EXTRA_SHA256, sha256)
                putExtra(EXTRA_MODEL_NAME, modelName)
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                context.startForegroundService(intent)
            } else {
                context.startService(intent)
            }
        }

        fun pause(context: Context) {
            pauseRequested.set(true)
            activeConnection?.disconnect()
            val intent = Intent(context, ModelDownloadService::class.java).apply {
                action = ACTION_PAUSE
            }
            context.startService(intent)
        }

        fun cancel(context: Context, destPath: String? = null) {
            cancelRequested.set(true)
            pauseRequested.set(false)
            activeConnection?.disconnect()
            val targetDest = destPath?.takeIf { it.isNotBlank() } ?: lastDestPath
            if (targetDest.isNotBlank()) {
                try {
                    File("$targetDest.part").delete()
                } catch (_: Throwable) {
                }
            }
            val intent = Intent(context, ModelDownloadService::class.java).apply {
                action = ACTION_CANCEL
                putExtra(EXTRA_DEST_PATH, targetDest)
            }
            context.startService(intent)
        }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        createNotificationChannel()

        when (intent?.action) {
            ACTION_PAUSE -> {
                pauseRequested.set(true)
                activeConnection?.disconnect()
                val pausedBytes = if (lastDestPath.isNotBlank()) {
                    File("$lastDestPath.part").let { if (it.exists()) it.length() else snapshot.downloadedBytes }
                } else {
                    snapshot.downloadedBytes
                }
                val total = if (snapshot.totalBytes > 0) snapshot.totalBytes else lastExpectedBytes
                val pausedSnapshot = DownloadSnapshot(
                    state = "paused",
                    downloadedBytes = pausedBytes,
                    totalBytes = total,
                    destPath = lastDestPath,
                    modelName = lastModelName,
                    message = "Download paused. Tap Resume to continue.",
                )
                publish(pausedSnapshot)
                showPausedNotification(pausedSnapshot)
                stopForegroundCompat(removeNotification = false)
                return START_NOT_STICKY
            }

            ACTION_CANCEL -> {
                cancelRequested.set(true)
                pauseRequested.set(false)
                activeConnection?.disconnect()
                val targetDest = intent.getStringExtra(EXTRA_DEST_PATH) ?: lastDestPath
                if (targetDest.isNotBlank()) {
                    try {
                        File("$targetDest.part").delete()
                    } catch (_: Throwable) {
                    }
                }
                publish(
                    DownloadSnapshot(
                        state = "idle",
                        downloadedBytes = 0L,
                        totalBytes = 0L,
                        destPath = targetDest,
                        modelName = lastModelName,
                        message = "Download cancelled.",
                    ),
                )
                stopForegroundCompat(removeNotification = true)
                stopSelf()
                return START_NOT_STICKY
            }

            else -> {
                val url = intent?.getStringExtra(EXTRA_URL)?.takeIf { it.isNotBlank() } ?: lastUrl
                val destPath = intent?.getStringExtra(EXTRA_DEST_PATH)?.takeIf { it.isNotBlank() } ?: lastDestPath
                val expectedBytes = intent?.getLongExtra(EXTRA_EXPECTED_BYTES, lastExpectedBytes) ?: lastExpectedBytes
                val sha256 = intent?.getStringExtra(EXTRA_SHA256) ?: lastSha256
                val modelName = intent?.getStringExtra(EXTRA_MODEL_NAME)?.takeIf { it.isNotBlank() } ?: lastModelName

                if (url.isBlank() || destPath.isBlank()) {
                    stopSelf()
                    return START_NOT_STICKY
                }

                lastUrl = url
                lastDestPath = destPath
                lastExpectedBytes = expectedBytes
                lastSha256 = sha256
                lastModelName = modelName

                val partFile = File("$destPath.part")
                val initialBytes = if (partFile.exists()) partFile.length() else 0L
                val initialSnapshot = DownloadSnapshot(
                    state = "downloading",
                    downloadedBytes = initialBytes,
                    totalBytes = expectedBytes,
                    destPath = destPath,
                    modelName = modelName,
                    message = "Downloading $modelName...",
                )
                startForegroundCompat(buildDownloadingNotification(initialSnapshot))

                if (snapshot.state == "downloading" && activeGeneration.get() > 0L) {
                    return START_NOT_STICKY
                }

                pauseRequested.set(false)
                cancelRequested.set(false)
                val gen = activeGeneration.incrementAndGet()
                publish(initialSnapshot)

                executor.execute {
                    runDownload(
                        generation = gen,
                        url = url,
                        destPath = destPath,
                        expectedBytes = expectedBytes,
                        expectedSha256 = sha256,
                        modelName = modelName,
                    )
                }
                return START_NOT_STICKY
            }
        }
    }

    private fun runDownload(
        generation: Long,
        url: String,
        destPath: String,
        expectedBytes: Long,
        expectedSha256: String,
        modelName: String,
    ) {
        val pm = getSystemService(Context.POWER_SERVICE) as? PowerManager
        val wakeLock = pm?.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "TestPilot:ModelDownload")?.apply {
            acquire(2 * 60 * 60 * 1000L)
        }

        val destFile = File(destPath)
        val partFile = File("$destPath.part")
        destFile.parentFile?.mkdirs()

        try {
            var existingBytes = if (partFile.exists()) partFile.length() else 0L
            if (expectedBytes > 0L && existingBytes > expectedBytes) {
                partFile.delete()
                existingBytes = 0L
            }

            // If .part already matches expectedBytes, skip network transfer and verify SHA-256 directly.
            var skipTransfer = expectedBytes > 0L && existingBytes == expectedBytes
            var totalBytes = if (expectedBytes > 0L) expectedBytes else 0L

            if (!skipTransfer) {
                var attemptFromZero = false
                while (true) {
                    if (pauseRequested.get() || cancelRequested.get() || activeGeneration.get() != generation) {
                        return
                    }
                    val conn = openConnectionWithRedirects(url, if (attemptFromZero) 0L else existingBytes)
                    activeConnection = conn
                    val code = conn.responseCode

                    if (code == 416) {
                        conn.disconnect()
                        if (expectedBytes > 0L && existingBytes == expectedBytes) {
                            skipTransfer = true
                            break
                        }
                        if (!attemptFromZero && existingBytes > 0L) {
                            partFile.delete()
                            existingBytes = 0L
                            attemptFromZero = true
                            continue
                        }
                        throw IOException("Server returned HTTP 416 Range Not Satisfiable")
                    }

                    if (code != HttpURLConnection.HTTP_OK && code != HttpURLConnection.HTTP_PARTIAL) {
                        conn.disconnect()
                        throw IOException("Server returned HTTP $code")
                    }

                    val append = code == HttpURLConnection.HTTP_PARTIAL && existingBytes > 0L
                    if (!append) {
                        existingBytes = 0L
                    }
                    val contentLength = conn.contentLengthLong
                    totalBytes = parseTotalBytes(
                        code = code,
                        contentRange = conn.getHeaderField("Content-Range"),
                        contentLength = contentLength,
                        existingBytes = existingBytes,
                        expectedBytes = expectedBytes,
                    )

                    var downloaded = existingBytes
                    var lastNotifyMs = 0L
                    val buffer = ByteArray(64 * 1024)

                    conn.inputStream.use { input ->
                        FileOutputStream(partFile, append).use { output ->
                            while (true) {
                                if (pauseRequested.get() || cancelRequested.get() || activeGeneration.get() != generation) {
                                    output.flush()
                                    return
                                }
                                val read = input.read(buffer)
                                if (read == -1) break
                                output.write(buffer, 0, read)
                                downloaded += read

                                val now = System.currentTimeMillis()
                                if (now - lastNotifyMs >= 350L || (totalBytes > 0L && downloaded >= totalBytes)) {
                                    lastNotifyMs = now
                                    val snap = DownloadSnapshot(
                                        state = "downloading",
                                        downloadedBytes = downloaded,
                                        totalBytes = totalBytes,
                                        destPath = destPath,
                                        modelName = modelName,
                                        message = "Downloading $modelName...",
                                    )
                                    publish(snap)
                                    updateNotification(buildDownloadingNotification(snap))
                                }
                            }
                            output.flush()
                        }
                    }
                    conn.disconnect()
                    activeConnection = null
                    existingBytes = downloaded
                    break
                }
            }

            if (pauseRequested.get()) {
                val snap = DownloadSnapshot(
                    state = "paused",
                    downloadedBytes = partFile.length(),
                    totalBytes = totalBytes,
                    destPath = destPath,
                    modelName = modelName,
                    message = "Download paused. Tap Resume to continue.",
                )
                publish(snap)
                showPausedNotification(snap)
                stopForegroundCompat(removeNotification = false)
                return
            }

            if (cancelRequested.get()) {
                partFile.delete()
                publish(DownloadSnapshot(state = "idle", destPath = destPath, modelName = modelName))
                stopForegroundCompat(removeNotification = true)
                return
            }

            val finalBytes = partFile.length()
            if (totalBytes > 0L && finalBytes < totalBytes) {
                val snap = DownloadSnapshot(
                    state = "error",
                    downloadedBytes = finalBytes,
                    totalBytes = totalBytes,
                    destPath = destPath,
                    modelName = modelName,
                    errorCode = "incomplete",
                    message = "Download interrupted before completion. Tap Resume to continue.",
                )
                publish(snap)
                showErrorNotification("Download interrupted", snap.message ?: "Tap to resume")
                stopForegroundCompat(removeNotification = false)
                return
            }

            // SHA-256 verification before promoting .part to destFile.
            val verifyingSnap = DownloadSnapshot(
                state = "verifying",
                downloadedBytes = finalBytes,
                totalBytes = finalBytes,
                destPath = destPath,
                modelName = modelName,
                message = "Verifying SHA-256 checksum...",
            )
            publish(verifyingSnap)
            updateNotification(buildVerifyingNotification(modelName))

            val actualHash = computeSha256(partFile)
            val cleanExpectedHash = expectedSha256.trim().lowercase(Locale.US)
            if (cleanExpectedHash.isNotEmpty() && actualHash != cleanExpectedHash) {
                partFile.delete()
                if (destFile.exists()) {
                    destFile.delete()
                }
                val errorSnap = DownloadSnapshot(
                    state = "error",
                    downloadedBytes = 0L,
                    totalBytes = totalBytes,
                    destPath = destPath,
                    modelName = modelName,
                    errorCode = "checksum_mismatch",
                    message = "SHA-256 checksum mismatch. The downloaded file was deleted.",
                )
                publish(errorSnap)
                showErrorNotification(
                    "Model verification failed",
                    "Checksum mismatch — tap Retry in TestPilot.",
                )
                stopForegroundCompat(removeNotification = false)
                return
            }

            if (destFile.exists()) {
                destFile.delete()
            }
            if (!partFile.renameTo(destFile)) {
                partFile.copyTo(destFile, overwrite = true)
                partFile.delete()
            }

            val completedSnap = DownloadSnapshot(
                state = "completed",
                downloadedBytes = destFile.length(),
                totalBytes = destFile.length(),
                destPath = destFile.absolutePath,
                modelName = modelName,
                message = "Model verified",
            )
            publish(completedSnap)
            showCompletedNotification(modelName)
            stopForegroundCompat(removeNotification = false)
        } catch (t: Throwable) {
            if (pauseRequested.get()) {
                val snap = DownloadSnapshot(
                    state = "paused",
                    downloadedBytes = if (partFile.exists()) partFile.length() else 0L,
                    totalBytes = if (snapshot.totalBytes > 0) snapshot.totalBytes else expectedBytes,
                    destPath = destPath,
                    modelName = modelName,
                    message = "Download paused. Tap Resume to continue.",
                )
                publish(snap)
                showPausedNotification(snap)
                stopForegroundCompat(removeNotification = false)
                return
            }
            if (cancelRequested.get()) {
                partFile.delete()
                publish(DownloadSnapshot(state = "idle", destPath = destPath, modelName = modelName))
                stopForegroundCompat(removeNotification = true)
                return
            }

            val isOffline = t is UnknownHostException || t is ConnectException || t is SocketTimeoutException
            val errorCode = if (isOffline) "offline" else "download_failed"
            val msg = if (isOffline) {
                "You appear to be offline. Connect to the internet and tap Retry."
            } else {
                "Model download failed: ${t.message ?: "network error"}"
            }
            val errSnap = DownloadSnapshot(
                state = "error",
                downloadedBytes = if (partFile.exists()) partFile.length() else 0L,
                totalBytes = if (snapshot.totalBytes > 0) snapshot.totalBytes else expectedBytes,
                destPath = destPath,
                modelName = modelName,
                errorCode = errorCode,
                message = msg,
            )
            publish(errSnap)
            showErrorNotification("Model download failed", msg)
            stopForegroundCompat(removeNotification = false)
        } finally {
            activeConnection = null
            if (activeGeneration.get() == generation) {
                activeGeneration.set(0L)
            }
            try {
                if (wakeLock?.isHeld == true) {
                    wakeLock.release()
                }
            } catch (_: Throwable) {
            }
            if (snapshot.state != "downloading" && snapshot.state != "verifying") {
                stopSelf()
            }
        }
    }

    private fun openConnectionWithRedirects(urlString: String, rangeStart: Long): HttpURLConnection {
        var currentUrl = urlString
        for (hop in 0 until 5) {
            val conn = (URL(currentUrl).openConnection() as HttpURLConnection).apply {
                instanceFollowRedirects = false
                connectTimeout = 20_000
                readTimeout = 30_000
                requestMethod = "GET"
                if (rangeStart > 0L) {
                    setRequestProperty("Range", "bytes=$rangeStart-")
                }
            }
            val code = conn.responseCode
            if (code == HttpURLConnection.HTTP_MOVED_PERM ||
                code == HttpURLConnection.HTTP_MOVED_TEMP ||
                code == HttpURLConnection.HTTP_SEE_OTHER ||
                code == 307 ||
                code == 308
            ) {
                val location = conn.getHeaderField("Location")
                conn.disconnect()
                if (location.isNullOrBlank()) {
                    throw IOException("Redirect without Location header")
                }
                currentUrl = URL(URL(currentUrl), location).toString()
                continue
            }
            return conn
        }
        throw IOException("Too many redirects")
    }

    private fun parseTotalBytes(
        code: Int,
        contentRange: String?,
        contentLength: Long,
        existingBytes: Long,
        expectedBytes: Long,
    ): Long {
        if (code == HttpURLConnection.HTTP_PARTIAL && !contentRange.isNullOrBlank()) {
            val totalStr = contentRange.substringAfterLast('/', "").trim()
            val parsed = totalStr.toLongOrNull()
            if (parsed != null && parsed > 0L) return parsed
        }
        if (contentLength > 0L) {
            return if (code == HttpURLConnection.HTTP_PARTIAL) existingBytes + contentLength else contentLength
        }
        return expectedBytes
    }

    private fun computeSha256(file: File): String {
        val digest = MessageDigest.getInstance("SHA-256")
        val buf = ByteArray(256 * 1024)
        FileInputStream(file).use { fis ->
            while (true) {
                val read = fis.read(buf)
                if (read <= 0) break
                digest.update(buf, 0, read)
            }
        }
        return digest.digest().joinToString("") { "%02x".format(Locale.US, it) }
    }

    private fun openAppPendingIntent(): PendingIntent {
        val openIntent = Intent(this, MainActivity::class.java).apply {
            addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP)
        }
        return PendingIntent.getActivity(
            this,
            0,
            openIntent,
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
    }

    private fun pausePendingIntent(): PendingIntent {
        val intent = Intent(this, ModelDownloadService::class.java).apply {
            action = ACTION_PAUSE
        }
        return PendingIntent.getService(
            this,
            1,
            intent,
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
    }

    private fun resumePendingIntent(): PendingIntent {
        val intent = Intent(this, ModelDownloadService::class.java).apply {
            action = ACTION_START_OR_RESUME
            putExtra(EXTRA_URL, lastUrl)
            putExtra(EXTRA_DEST_PATH, lastDestPath)
            putExtra(EXTRA_EXPECTED_BYTES, lastExpectedBytes)
            putExtra(EXTRA_SHA256, lastSha256)
            putExtra(EXTRA_MODEL_NAME, lastModelName)
        }
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            PendingIntent.getForegroundService(
                this,
                2,
                intent,
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
            )
        } else {
            PendingIntent.getService(
                this,
                2,
                intent,
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
            )
        }
    }

    private fun baseNotificationBuilder(): Notification.Builder {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }
    }

    private fun buildDownloadingNotification(snap: DownloadSnapshot): Notification {
        val total = snap.totalBytes
        val percent = if (total > 0L) ((snap.downloadedBytes * 100L) / total).toInt().coerceIn(0, 100) else 0
        val downloadedGb = String.format(Locale.US, "%.2f", snap.downloadedBytes / (1000.0 * 1000.0 * 1000.0))
        val totalGb = if (total > 0L) {
            String.format(Locale.US, "%.2f GB", total / (1000.0 * 1000.0 * 1000.0))
        } else {
            "~2.5 GB"
        }

        val builder = baseNotificationBuilder()
            .setContentTitle("Downloading ${snap.modelName}")
            .setContentText("$percent% · $downloadedGb / $totalGb")
            .setSmallIcon(R.mipmap.ic_launcher)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setProgress(100, percent, total <= 0L)
            .setContentIntent(openAppPendingIntent())

        val pauseAction = Notification.Action.Builder(
            Icon.createWithResource(this, android.R.drawable.ic_media_pause),
            "Pause",
            pausePendingIntent(),
        ).build()
        builder.addAction(pauseAction)
        return builder.build()
    }

    private fun buildVerifyingNotification(modelName: String): Notification {
        return baseNotificationBuilder()
            .setContentTitle("Verifying $modelName")
            .setContentText("Checking SHA-256 integrity...")
            .setSmallIcon(R.mipmap.ic_launcher)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setProgress(100, 0, true)
            .setContentIntent(openAppPendingIntent())
            .build()
    }

    private fun showPausedNotification(snap: DownloadSnapshot) {
        val total = snap.totalBytes
        val percent = if (total > 0L) ((snap.downloadedBytes * 100L) / total).toInt().coerceIn(0, 100) else 0
        val builder = baseNotificationBuilder()
            .setContentTitle("${snap.modelName} download paused")
            .setContentText("$percent% downloaded — tap Resume to continue")
            .setSmallIcon(R.mipmap.ic_launcher)
            .setOngoing(false)
            .setAutoCancel(true)
            .setProgress(100, percent, false)
            .setContentIntent(openAppPendingIntent())
        val resumeAction = Notification.Action.Builder(
            Icon.createWithResource(this, android.R.drawable.ic_media_play),
            "Resume",
            resumePendingIntent(),
        ).build()
        builder.addAction(resumeAction)
        updateNotification(builder.build())
    }

    private fun showCompletedNotification(modelName: String) {
        val notification = baseNotificationBuilder()
            .setContentTitle("Model ready")
            .setContentText("$modelName downloaded and verified")
            .setSmallIcon(R.mipmap.ic_launcher)
            .setOngoing(false)
            .setAutoCancel(true)
            .setContentIntent(openAppPendingIntent())
            .build()
        updateNotification(notification)
    }

    private fun showErrorNotification(title: String, text: String) {
        val notification = baseNotificationBuilder()
            .setContentTitle(title)
            .setContentText(text)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setOngoing(false)
            .setAutoCancel(true)
            .setContentIntent(openAppPendingIntent())
            .build()
        updateNotification(notification)
    }

    private fun updateNotification(notification: Notification) {
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
        nm?.notify(NOTIFICATION_ID, notification)
    }

    private fun startForegroundCompat(notification: Notification) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            startForeground(
                NOTIFICATION_ID,
                notification,
                ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC,
            )
        } else {
            startForeground(NOTIFICATION_ID, notification)
        }
    }

    private fun stopForegroundCompat(removeNotification: Boolean) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            stopForeground(if (removeNotification) STOP_FOREGROUND_REMOVE else STOP_FOREGROUND_DETACH)
        } else {
            @Suppress("DEPRECATION")
            stopForeground(removeNotification)
        }
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
            val channel = NotificationChannel(
                CHANNEL_ID,
                "AI Model Downloads",
                NotificationManager.IMPORTANCE_LOW,
            ).apply {
                description = "Shows progress for on-device AI model downloads."
            }
            nm?.createNotificationChannel(channel)
        }
    }
}
