package com.wirebrake.app

import android.content.Context
import android.net.Uri
import com.google.mlkit.vision.barcode.common.Barcode
import com.google.mlkit.vision.codescanner.GmsBarcodeScannerOptions
import com.google.mlkit.vision.codescanner.GmsBarcodeScanning
import com.google.mlkit.vision.common.InputImage
import com.google.mlkit.vision.text.TextRecognition
import com.google.mlkit.vision.text.latin.TextRecognizerOptions

/**
 * QR scanning and screenshot reading through Google Play services.
 *
 * Both run on the phone. The scanner needs no camera permission because
 * Play services shows its own camera screen. On phones without Play
 * services both report an error and the user can still paste text.
 */
internal object ImageTools {
    /** [done] gets the code's text, or null when closed or unavailable. */
    fun scanQr(context: Context, done: (String?) -> Unit) {
        try {
            val options = GmsBarcodeScannerOptions.Builder()
                .setBarcodeFormats(Barcode.FORMAT_QR_CODE)
                .build()
            GmsBarcodeScanning.getClient(context, options).startScan()
                .addOnSuccessListener { done(it.rawValue) }
                .addOnCanceledListener { done(null) }
                .addOnFailureListener { done(null) }
        } catch (_: RuntimeException) {
            done(null)
        }
    }

    /** [done] gets the text in the picture, or null when none was read. */
    fun readText(context: Context, picture: Uri, done: (String?) -> Unit) {
        // Another app must not be able to point this at private files.
        if (!SharedText.isForeignContent(picture.scheme, picture.authority, context.packageName)) {
            done(null)
            return
        }
        try {
            val recognizer = TextRecognition.getClient(TextRecognizerOptions.DEFAULT_OPTIONS)
            recognizer.process(InputImage.fromFilePath(context, picture))
                .addOnSuccessListener { done(SharedText.plainText("text/plain", it.text)) }
                .addOnFailureListener { done(null) }
                .addOnCompleteListener { recognizer.close() }
        } catch (_: java.io.IOException) {
            done(null)
        } catch (_: RuntimeException) {
            done(null)
        }
    }
}
