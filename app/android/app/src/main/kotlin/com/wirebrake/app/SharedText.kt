package com.wirebrake.app

import android.content.Intent

/** In-memory handoff on Android's main thread. No payload is persisted. */
internal class SharedText {
    private var pending: String? = null
    private var listening = false

    fun receive(text: String, deliver: (String) -> Unit): Boolean {
        if (listening) {
            deliver(text)
        } else {
            if (pending != null) return false
            pending = text
        }
        return true
    }

    // Dart installs its warm-start handler before requesting this value.
    fun takeInitial(): String? {
        listening = true
        return pending.also { pending = null }
    }

    companion object {
        // Keep in sync with ScamEngine.maxInputChars (UTF-16 code units).
        const val MAX_CHARS = 20000

        fun extraFor(action: String?): String? = when (action) {
            Intent.ACTION_SEND -> Intent.EXTRA_TEXT
            Intent.ACTION_PROCESS_TEXT -> Intent.EXTRA_PROCESS_TEXT
            else -> null
        }

        /** A shared picture, such as a screenshot of a message. */
        fun isPicture(action: String?, mime: String?): Boolean =
            action == Intent.ACTION_SEND &&
                mime?.trim()?.startsWith("image/", ignoreCase = true) == true

        /** Only files another app chose to share, never our own storage. */
        fun isForeignContent(scheme: String?, authority: String?, ownPackage: String): Boolean =
            scheme == "content" && !authority.isNullOrEmpty() &&
                !authority.substringAfterLast('@').startsWith(ownPackage)

        fun plainText(mime: String?, value: CharSequence?): String? {
            if (!mime?.substringBefore(';')?.trim().equals("text/plain", ignoreCase = true)) return null
            if (value == null || value.length > MAX_CHARS) return null
            return value.toString().trim().ifEmpty { null }
        }
    }
}
