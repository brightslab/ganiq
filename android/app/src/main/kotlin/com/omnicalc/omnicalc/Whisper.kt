package com.omnicalc.omnicalc

import android.annotation.SuppressLint
import android.app.ActivityManager
import android.content.Context
import android.media.AudioFormat
import android.media.AudioRecord
import android.media.MediaRecorder
import java.io.IOException
import java.util.concurrent.Callable
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicInteger

/** The functions of native/android/speech_jni.cpp. */
internal object Whisper {
    const val FRAME = 480 // 30 ms at 16 kHz.
    const val WAITING = 0
    const val SPEAKING = 1
    const val DONE = 2

    /** Whisper is built for 64-bit ARM, which is every recent phone. */
    val loaded: Boolean by lazy {
        try {
            System.loadLibrary("omnicalc_speech")
            true
        } catch (e: UnsatisfiedLinkError) {
            false
        }
    }

    external fun open(fd: Int, offset: Long, length: Long): Long
    external fun close(model: Long)
    external fun setCancelled(cancelled: Boolean)
    external fun read(model: Long, gate: Long, hint: ByteArray): ByteArray?
    external fun newGate(): Long
    external fun freeGate(gate: Long)
    external fun addFrame(gate: Long, samples: ShortArray): Int
    external fun blocked(gate: Long): Boolean
}

/** What was heard, best guess first, or an error code. */
internal class Heard(val guesses: List<String>, val error: String?)

/**
 * Records one sentence and reads it on the phone itself. Nothing is saved or
 * sent anywhere. The first [stop] means "I have finished"; a second one, or one
 * before any speech, cancels.
 */
internal class WhisperListener(private val context: Context) {
    private val stops = AtomicInteger()

    fun stop() {
        if (stops.incrementAndGet() > 1) Whisper.setCancelled(true)
    }

    fun cancel() {
        stops.addAndGet(2)
        Whisper.setCancelled(true)
    }

    /** Blocks until done, so call it on its own thread. */
    fun listen(hint: String, onRecorded: () -> Unit): Heard {
        Whisper.setCancelled(false)
        if (stops.get() > 1) return failed("cancelled")
        // Load the model while the person is speaking.
        val worker = Executors.newSingleThreadExecutor()
        val loading = worker.submit(Callable { openModel() })
        worker.shutdown()
        val gate = Whisper.newGate()
        try {
            val error = record(gate)
            if (error == null) onRecorded()
            val model = loading.get()
            try {
                if (error != null) return failed(error)
                if (model == 0L) return failed(BROKEN)
                val text = Whisper.read(model, gate, hint.toByteArray())
                if (stops.get() > 1) return failed("cancelled")
                if (text == null) return failed(BROKEN)
                if (text.isEmpty()) return failed("not_heard")
                return Heard(String(text, Charsets.UTF_8).split('\n'), null)
            } finally {
                if (model != 0L) Whisper.close(model)
            }
        } finally {
            Whisper.freeGate(gate)
        }
    }

    private fun failed(code: String) = Heard(emptyList(), code)

    private fun openModel(): Long = try {
        context.assets.openFd(MODEL).use {
            Whisper.open(it.parcelFileDescriptor.fd, it.startOffset, it.length)
        }
    } catch (e: IOException) {
        0L
    }

    /** Returns an error code, or null once a sentence has been recorded. */
    @SuppressLint("MissingPermission") // MainActivity checks it first.
    private fun record(gate: Long): String? {
        val least = AudioRecord.getMinBufferSize(RATE, MONO, PCM)
        if (least <= 0) return "no_microphone"
        val mic = try {
            AudioRecord(
                MediaRecorder.AudioSource.VOICE_RECOGNITION,
                RATE, MONO, PCM, maxOf(least, RATE), // Half a second or more.
            )
        } catch (e: IllegalArgumentException) {
            return "no_microphone"
        }
        try {
            if (mic.state != AudioRecord.STATE_INITIALIZED) return "no_microphone"
            mic.startRecording()
            if (mic.recordingState != AudioRecord.RECORDSTATE_RECORDING) {
                return "no_microphone" // Another app, such as a call, has it.
            }
            val frame = ShortArray(Whisper.FRAME)
            var state = Whisper.WAITING
            while (stops.get() == 0) {
                var filled = 0
                while (filled < frame.size) {
                    val n = mic.read(frame, filled, frame.size - filled)
                    if (n <= 0) return "no_microphone"
                    filled += n
                }
                state = Whisper.addFrame(gate, frame)
                if (state == Whisper.DONE) return null
                if (state != Whisper.WAITING && state != Whisper.SPEAKING) {
                    // Android's microphone switch supplies pure silence.
                    return if (Whisper.blocked(gate)) "no_permission" else "not_heard"
                }
            }
            return if (stops.get() == 1 && state == Whisper.SPEAKING) null else "cancelled"
        } catch (e: IllegalStateException) {
            return "no_microphone"
        } finally {
            mic.release()
        }
    }

    companion object {
        /** Whisper itself failed; the phone's own speech app can take over. */
        const val BROKEN = "broken"
        private const val MODEL = "speech/ggml-small.en-q5_1.bin"
        private const val RATE = 16000
        private const val MONO = AudioFormat.CHANNEL_IN_MONO
        private const val PCM = AudioFormat.ENCODING_PCM_16BIT

        /** Reading needs about half a gigabyte for a moment. */
        fun available(context: Context): Boolean {
            val manager = context.getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager
            val memory = ActivityManager.MemoryInfo().also(manager::getMemoryInfo)
            if (manager.isLowRamDevice || memory.totalMem < 2_500_000_000L) return false
            val hasModel = try {
                context.assets.openFd(MODEL).close()
                true
            } catch (e: IOException) {
                false
            }
            return hasModel && Whisper.loaded
        }
    }
}
