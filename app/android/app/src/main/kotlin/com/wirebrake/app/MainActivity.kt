package com.wirebrake.app

import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Receives text shared into WireBrake (ACTION_SEND, text/plain) and
 * hands it to the Dart side over a method channel. The Dart side opens
 * the checker with the shared text. No message content is stored.
 */
class MainActivity : FlutterActivity() {
    private var channel: MethodChannel? = null
    private var initialSharedText: String? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        initialSharedText = extractSharedText(intent)
        channel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            CHANNEL_NAME
        )
        GenAiBridge().register(flutterEngine)
        channel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "getInitialSharedText" -> {
                    result.success(initialSharedText)
                    initialSharedText = null
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val text = extractSharedText(intent)
        if (text != null) {
            channel?.invokeMethod("onSharedText", text)
        }
    }

    private fun extractSharedText(intent: Intent?): String? {
        if (intent == null) return null
        if (intent.action != Intent.ACTION_SEND) return null
        // Some apps send "text/plain; charset=utf-8" or another text/* type.
        if (intent.type?.startsWith("text/") != true) return null
        val text = intent.getStringExtra(Intent.EXTRA_TEXT)?.trim()
        if (text.isNullOrEmpty()) return null
        // Same cap as the engine (ScamEngine.maxInputChars): a huge share
        // must not stall the method channel or the UI.
        return if (text.length > MAX_SHARED_CHARS) text.substring(0, MAX_SHARED_CHARS) else text
    }

    companion object {
        private const val CHANNEL_NAME = "com.wirebrake.app/share"
        private const val MAX_SHARED_CHARS = 20000
    }
}
