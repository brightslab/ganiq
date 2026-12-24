package com.omnicalc.omnicalc

import android.Manifest
import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.content.pm.PackageManager
import android.speech.RecognizerIntent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.util.Locale
import kotlin.concurrent.thread

class MainActivity : FlutterActivity() {
    private lateinit var channel: MethodChannel
    private var sensors: MotionSensors? = null

    /** Set from the tap on the microphone until the answer is sent. */
    private var listening: MethodChannel.Result? = null
    private var prompt: String? = null
    private var hint = ""

    /** Set while Whisper records or reads. */
    private var whisper: WhisperListener? = null
    private var whisperFailed = false

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        sensors = MotionSensors(this).also {
            EventChannel(messenger, "omnicalc/sensors").setStreamHandler(it)
        }
        channel = MethodChannel(messenger, "omnicalc/native")
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "filesDir" -> result.success(filesDir.absolutePath)
                "share" -> result.success(share(call.argument<String>("text")))
                "listen" -> {
                    if (listening != null) {
                        result.error("cancelled", "Already listening", null)
                    } else {
                        listening = result
                        prompt = call.argument<String>("prompt")
                        hint = call.argument<String>("hint").orEmpty()
                        listen()
                    }
                }
                "stopListening" -> {
                    val ours = whisper
                    @Suppress("DEPRECATION")
                    if (ours != null) ours.stop()
                    else if (listening != null) finishActivity(SPEECH_REQUEST)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onResume() {
        super.onResume()
        sensors?.resume()
    }

    override fun onPause() {
        // Never record or use sensors out of sight.
        whisper?.cancel()
        sensors?.pause()
        super.onPause()
    }

    private fun finishListening(act: MethodChannel.Result.() -> Unit) {
        val result = listening ?: return
        listening = null
        result.act()
    }

    private fun share(text: String?): Boolean {
        if (text.isNullOrEmpty()) return false
        val send = Intent(Intent.ACTION_SEND)
            .setType("text/plain")
            .putExtra(Intent.EXTRA_TEXT, text)
        return try {
            startActivity(Intent.createChooser(send, null))
            true
        } catch (e: ActivityNotFoundException) {
            false
        }
    }

    private fun listen() {
        if (whisperFailed || !WhisperListener.available(this)) return askPhone()
        val allowed = checkSelfPermission(Manifest.permission.RECORD_AUDIO)
        if (allowed == PackageManager.PERMISSION_GRANTED) return askWhisper()
        requestPermissions(arrayOf(Manifest.permission.RECORD_AUDIO), MICROPHONE_REQUEST)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<String>,
        grantResults: IntArray,
    ) {
        if (requestCode != MICROPHONE_REQUEST) {
            super.onRequestPermissionsResult(requestCode, permissions, grantResults)
            return
        }
        when (grantResults.firstOrNull()) {
            PackageManager.PERMISSION_GRANTED -> if (listening != null) askWhisper()
            null -> finishListening { error("cancelled", null, null) }
            else -> finishListening { error("no_permission", null, null) }
        }
    }

    private fun askWhisper() {
        val listener = WhisperListener(applicationContext)
        whisper = listener
        thread(name = "speech") {
            val heard = try {
                listener.listen(hint) {
                    runOnUiThread { channel.invokeMethod("speechRecorded", null) }
                }
            } catch (e: Exception) {
                Heard(emptyList(), WhisperListener.BROKEN)
            }
            runOnUiThread {
                whisper = null
                when (heard.error) {
                    null -> finishListening { success(heard.guesses) }
                    WhisperListener.BROKEN -> {
                        whisperFailed = true
                        if (listening != null) askPhone()
                    }
                    else -> finishListening { error(heard.error, null, null) }
                }
            }
        }
    }

    /**
     * Opens the phone's own speech prompt, for phones that cannot run Whisper.
     * That app records the audio, so this needs no permission.
     */
    private fun askPhone() {
        // The unit names are English, whatever language the phone uses.
        val phone = Locale.getDefault()
        val language = if (phone.language == "en") phone.toLanguageTag() else "en-IN"
        val ask = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH)
            .putExtra(
                RecognizerIntent.EXTRA_LANGUAGE_MODEL,
                RecognizerIntent.LANGUAGE_MODEL_FREE_FORM,
            )
            .putExtra(RecognizerIntent.EXTRA_LANGUAGE, language)
            .putExtra(RecognizerIntent.EXTRA_PROMPT, prompt)
            .putExtra(RecognizerIntent.EXTRA_MAX_RESULTS, 5)
        try {
            @Suppress("DEPRECATION")
            startActivityForResult(ask, SPEECH_REQUEST)
        } catch (e: ActivityNotFoundException) {
            finishListening { error("unavailable", "No speech app", null) }
        } catch (e: SecurityException) {
            finishListening { error("unavailable", "Speech app refused", null) }
        }
    }

    @Deprecated("FlutterActivity has no newer result API")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode != SPEECH_REQUEST) {
            @Suppress("DEPRECATION")
            super.onActivityResult(requestCode, resultCode, data)
            return
        }
        finishListening {
            when (resultCode) {
                Activity.RESULT_OK -> success(
                    data?.getStringArrayListExtra(RecognizerIntent.EXTRA_RESULTS)
                        ?: arrayListOf<String>(),
                )
                Activity.RESULT_CANCELED -> error("cancelled", null, null)
                RecognizerIntent.RESULT_NO_MATCH -> error("not_heard", null, null)
                else -> error("unavailable", "Speech error $resultCode", null)
            }
        }
    }

    private companion object {
        const val SPEECH_REQUEST = 4101
        const val MICROPHONE_REQUEST = 4102
    }
}
