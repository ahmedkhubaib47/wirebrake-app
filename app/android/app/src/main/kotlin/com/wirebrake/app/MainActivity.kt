package com.wirebrake.app

import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.widget.Toast
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var channel: MethodChannel? = null
    private var deviceChannel: MethodChannel? = null
    private var device: DeviceBridge? = null
    private var shares = SharedText()

    override fun onCreate(savedInstanceState: Bundle?) {
        // Do not pass another app's extras, ClipData or routing hints into
        // Flutter. A restored task must never replay a discarded message.
        val launch = intent
        val shared = SharedText.extraFor(launch?.action) != null
        if (shared) setIntent(Intent())
        super.onCreate(savedInstanceState)
        if (Build.VERSION.SDK_INT >= 33) setRecentsScreenshotEnabled(false)
        if (shared && savedInstanceState == null) receive(launch)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL_NAME)
        GenAiBridge().register(flutterEngine)
        device = DeviceBridge(this)
        deviceChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, DeviceBridge.CHANNEL_NAME)
        deviceChannel?.setMethodCallHandler(device)
        channel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "getInitialSharedText" -> result.success(shares.takeInitial())
                else -> result.notImplemented()
            }
        }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        channel?.setMethodCallHandler(null)
        channel = null
        deviceChannel?.setMethodCallHandler(null)
        deviceChannel = null
        device = null
        shares = SharedText()
        super.cleanUpFlutterEngine(flutterEngine)
    }

    @Deprecated("Still the route FlutterActivity uses for results")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (device?.onActivityResult(requestCode, resultCode, data) == true) return
        @Suppress("DEPRECATION")
        super.onActivityResult(requestCode, resultCode, data)
    }

    override fun onNewIntent(intent: Intent) {
        if (SharedText.extraFor(intent.action) == null) {
            super.onNewIntent(intent)
            // The app is already open: move it to the asked-for screen. A
            // cold start reads the same extra as Flutter's first route.
            HelpEntry.routeFrom(intent)?.let { deviceChannel?.invokeMethod("openRoute", it) }
            return
        }
        super.onNewIntent(Intent())
        receive(intent)
    }

    private fun receive(source: Intent) {
        if (source.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0) return
        if (SharedText.isPicture(source.action, source.type)) {
            receivePicture(source)
            return
        }
        val key = SharedText.extraFor(source.action) ?: return
        val text = try {
            // Read literal text only. Never open a link, coerce an
            // attachment, or run an embedded intent.
            val value = source.getCharSequenceExtra(key) ?: source.clipData
                ?.takeIf { key == Intent.EXTRA_TEXT && it.itemCount == 1 }
                ?.getItemAt(0)?.text
            SharedText.plainText(source.type, value)
        } catch (_: RuntimeException) {
            // A malformed parcel must not crash the app or reach the logs.
            null
        }
        deliver(text, R.string.share_rejected)
    }

    /** Reads the words in a shared screenshot, then treats them as text. */
    private fun receivePicture(source: Intent) {
        val picture = try {
            @Suppress("DEPRECATION")
            source.getParcelableExtra<Uri>(Intent.EXTRA_STREAM)
        } catch (_: RuntimeException) {
            null
        }
        if (picture == null) {
            deliver(null, R.string.picture_rejected)
            return
        }
        ImageTools.readText(this, picture) { deliver(it, R.string.picture_rejected) }
    }

    private fun deliver(text: String?, whenEmpty: Int) {
        if (text == null) {
            Toast.makeText(this, whenEmpty, Toast.LENGTH_LONG).show()
            return
        }
        val accepted = shares.receive(text) { channel?.invokeMethod("onSharedText", it) }
        if (!accepted) Toast.makeText(this, R.string.share_pending, Toast.LENGTH_LONG).show()
    }

    companion object {
        private const val CHANNEL_NAME = "com.wirebrake.app/share"
    }
}
