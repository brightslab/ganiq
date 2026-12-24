package com.omnicalc.omnicalc

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.speech.RecognizerIntent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.Locale

class MainActivity : FlutterActivity() {
    private var listening: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "omnicalc/native")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "filesDir" -> result.success(filesDir.absolutePath)
                    "share" -> result.success(share(call.argument<String>("text")))
                    "listen" -> listen(call.argument<String>("prompt"), result)
                    "stopListening" -> {
                        @Suppress("DEPRECATION")
                        if (listening != null) finishActivity(SPEECH_REQUEST)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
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

    /**
     * Opens the phone's own speech prompt. That app records the audio, so
     * OmniCalc never needs the microphone permission.
     */
    private fun listen(prompt: String?, result: MethodChannel.Result) {
        if (listening != null) {
            result.error("cancelled", "Already listening", null)
            return
        }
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
        listening = result
        try {
            @Suppress("DEPRECATION")
            startActivityForResult(ask, SPEECH_REQUEST)
        } catch (e: ActivityNotFoundException) {
            listening = null
            result.error("unavailable", "No speech app", null)
        } catch (e: SecurityException) {
            listening = null
            result.error("unavailable", "Speech app refused", null)
        }
    }

    @Deprecated("FlutterActivity has no newer result API")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode != SPEECH_REQUEST) {
            @Suppress("DEPRECATION")
            super.onActivityResult(requestCode, resultCode, data)
            return
        }
        val result = listening ?: return
        listening = null
        when (resultCode) {
            Activity.RESULT_OK -> result.success(
                data?.getStringArrayListExtra(RecognizerIntent.EXTRA_RESULTS)
                    ?: arrayListOf<String>(),
            )
            Activity.RESULT_CANCELED -> result.error("cancelled", null, null)
            RecognizerIntent.RESULT_NO_MATCH -> result.error("not_heard", null, null)
            else -> result.error("unavailable", "Speech error $resultCode", null)
        }
    }

    private companion object {
        const val SPEECH_REQUEST = 4101
    }
}
