package com.wirebrake.app

import android.os.Build
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Bridge for the on-device "Explain this to me" model, channel
 * `wirebrake/genai`.
 *
 * Honest status (checked 2026-12-16 against the ML Kit documentation at
 * developers.google.com/ml-kit/genai/prompt/android/get-started):
 * the ML Kit GenAI Prompt API dependency is
 * `com.google.mlkit:genai-prompt:1.0.0`, it requires Android API 26+,
 * and it only runs on AICore/Gemini-Nano-capable devices. This app's
 * minSdk is 24 so older phones (common for the people WireBrake is
 * built for) keep working, and the model would be unavailable on most
 * devices even then. Rather than raise minSdk for an optional feature
 * or ship an untested native integration, this bridge currently
 * reports the model as unavailable and the Dart side falls back to the
 * template explainer, which is the shipping explanation path.
 *
 * To enable the real model later:
 *  1. Add `implementation("com.google.mlkit:genai-prompt:1.0.0")` to
 *     android/app/build.gradle.kts (and raise minSdk to 26, or guard
 *     every ML Kit class load behind an SDK check with a manifest
 *     overrideLibrary entry).
 *  2. In [explain], build a prompt from the structured arguments only
 *     (verdict, sign_ids, quoted_evidence, scam_type), instruct the
 *     model to return JSON
 *     {"signs":[{"sign_id","sentence","quote"}],"next_step_ids":[...]}
 *     choosing next_step_ids only from the fixed list in
 *     explain_service.dart, and never to include phone numbers, links,
 *     or email addresses.
 *  3. Call `Generation.getClient()`, check `checkStatus()` ==
 *     FeatureStatus.AVAILABLE, then `generateContent(prompt)` and
 *     return the candidate text. The Dart side validates the JSON
 *     strictly and falls back to templates on any violation, so a
 *     misbehaving model can never change the verdict or inject contact
 *     details into the UI.
 */
class GenAiBridge {
    fun register(flutterEngine: FlutterEngine) {
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            CHANNEL_NAME,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "isAvailable" -> result.success(isModelAvailable())
                "explain" -> {
                    // Structured input only; see class doc. Until the
                    // ML Kit dependency is wired (see above), report
                    // unavailable so Dart uses the template explainer.
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun isModelAvailable(): Boolean {
        // ML Kit GenAI requires API 26+ and an AICore-capable device.
        // The dependency is not bundled yet, so this is always false.
        if (Build.VERSION.SDK_INT < 26) return false
        return false
    }

    companion object {
        private const val CHANNEL_NAME = "wirebrake/genai"
    }
}
