package com.smoothoperator.testpilot

import android.media.MediaCodec
import android.media.MediaExtractor
import android.media.MediaFormat
import android.media.MediaMuxer
import java.io.File
import java.nio.ByteBuffer

/**
 * Cuts a lossless MP4 sub-clip `[startMs, endMs]` from a session screen
 * recording using Android's native `MediaExtractor` + `MediaMuxer`.
 */
object ClipTrimmer {

    fun trimClip(
        videoPath: String,
        startMs: Long,
        endMs: Long,
        outputPath: String,
    ): String? {
        val src = File(videoPath)
        if (!src.exists() || src.length() == 0L || endMs <= startMs) return null

        val outFile = File(outputPath).apply { parentFile?.mkdirs() }
        val extractor = MediaExtractor()
        var muxer: MediaMuxer? = null

        return try {
            extractor.setDataSource(src.absolutePath)
            val trackCount = extractor.trackCount
            var videoTrackIndex = -1
            var videoFormat: MediaFormat? = null

            for (i in 0 until trackCount) {
                val format = extractor.getTrackFormat(i)
                val mime = format.getString(MediaFormat.KEY_MIME) ?: continue
                if (mime.startsWith("video/")) {
                    videoTrackIndex = i
                    videoFormat = format
                    break
                }
            }

            if (videoTrackIndex < 0 || videoFormat == null) {
                return null
            }

            extractor.selectTrack(videoTrackIndex)
            val startUs = (startMs.coerceAtLeast(0L)) * 1000L
            val endUs = endMs * 1000L
            extractor.seekTo(startUs, MediaExtractor.SEEK_TO_PREVIOUS_SYNC)

            muxer = MediaMuxer(outFile.absolutePath, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
            val dstTrackIndex = muxer.addTrack(videoFormat)
            muxer.start()

            val bufferSize = if (videoFormat.containsKey(MediaFormat.KEY_MAX_INPUT_SIZE)) {
                videoFormat.getInteger(MediaFormat.KEY_MAX_INPUT_SIZE).coerceAtLeast(256 * 1024)
            } else {
                512 * 1024
            }
            val buffer = ByteBuffer.allocate(bufferSize)
            val bufferInfo = MediaCodec.BufferInfo()

            while (true) {
                bufferInfo.offset = 0
                bufferInfo.size = extractor.readSampleData(buffer, 0)
                if (bufferInfo.size < 0) break

                val sampleTimeUs = extractor.sampleTime
                if (sampleTimeUs < 0 || sampleTimeUs > endUs) break

                bufferInfo.presentationTimeUs = sampleTimeUs
                bufferInfo.flags = extractor.sampleFlags
                muxer.writeSampleData(dstTrackIndex, buffer, bufferInfo)
                extractor.advance()
            }

            outFile.takeIf { it.exists() && it.length() > 0L }?.absolutePath
        } catch (_: Throwable) {
            outFile.delete()
            null
        } finally {
            try {
                muxer?.stop()
                muxer?.release()
            } catch (_: Throwable) {}
            try {
                extractor.release()
            } catch (_: Throwable) {}
        }
    }
}
