package com.wirebrake.app

import android.content.Context
import java.io.File
import java.security.GeneralSecurityException
import java.security.KeyFactory
import java.security.Signature
import java.security.spec.X509EncodedKeySpec

/** Signature check for the safety lists: ECDSA P-256 over SHA-256. */
internal object PackSignature {
    /**
     * @param keyDer X.509 SubjectPublicKeyInfo bytes pinned in the app.
     * Any error means "not valid".
     */
    fun valid(pack: ByteArray, signature: ByteArray, keyDer: ByteArray): Boolean = try {
        val key = KeyFactory.getInstance("EC").generatePublic(X509EncodedKeySpec(keyDer))
        Signature.getInstance("SHA256withECDSA").run {
            initVerify(key)
            update(pack)
            verify(signature)
        }
    } catch (_: GeneralSecurityException) {
        false
    } catch (_: IllegalArgumentException) {
        false
    }
}

/**
 * Private storage for the last verified pack. The signature is checked
 * again on every load, and the number list used by [CallWarningService]
 * is written only from a pack that passed.
 */
internal object SafetyStore {
    private fun packFile(c: Context) = File(c.filesDir, "safety_pack.json")
    private fun sigFile(c: Context) = File(c.filesDir, "safety_pack.sig")
    fun numbersFile(c: Context) = File(c.filesDir, "reported_numbers.txt")

    fun save(c: Context, pack: ByteArray, sig: ByteArray, key: ByteArray, numbers: List<String>): Boolean {
        if (!PackSignature.valid(pack, sig, key)) return false
        replace(packFile(c), pack)
        replace(sigFile(c), sig)
        replace(numbersFile(c), numbers.joinToString("\n").toByteArray())
        return true
    }

    fun load(c: Context, key: ByteArray): String? {
        val pack = packFile(c)
        val sig = sigFile(c)
        if (!pack.exists() || !sig.exists()) return null
        val bytes = pack.readBytes()
        if (!PackSignature.valid(bytes, sig.readBytes(), key)) {
            clear(c)
            return null
        }
        return String(bytes, Charsets.UTF_8)
    }

    fun clear(c: Context) {
        packFile(c).delete()
        sigFile(c).delete()
        numbersFile(c).delete()
    }

    // Write beside, then rename, so a crash never leaves half a list.
    private fun replace(target: File, bytes: ByteArray) {
        val next = File(target.path + ".new")
        next.writeBytes(bytes)
        if (!next.renameTo(target)) {
            target.delete()
            next.renameTo(target)
        }
    }
}
