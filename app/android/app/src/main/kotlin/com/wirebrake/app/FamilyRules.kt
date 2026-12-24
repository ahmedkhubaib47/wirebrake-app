package com.wirebrake.app

import java.security.MessageDigest
import javax.crypto.Mac
import javax.crypto.spec.SecretKeySpec

/** One alert or answer between two linked phones. Never holds words. */
internal data class FamilyEvent(
    val id: String,
    val kind: String,
    val re: String,
    val band: String,
    val rail: String,
    val at: Long,
    val phone: String,
    val mac: String,
)

/**
 * How linked phones find and trust each other. The same rules are in
 * lib/core/services/family_link.dart, and both are checked against
 * data/family_link_vectors.json.
 */
internal object FamilyRules {
    /** Shown as notifications. Everything else is handled quietly. */
    val ALERTS = setOf("help", "about_to_pay", "paid", "test")
    val ANSWERS = setOf("stop", "calling")
    private const val OLDEST_SECONDS = 24 * 3600L
    private const val CLOCK_SLACK_SECONDS = 3600L

    fun channel(secret: String): String = hex(sha256("wirebrake-family-channel:$secret"))

    fun mac(secret: String, e: FamilyEvent): String {
        val line = listOf("1", e.id, e.kind, e.re, e.band, e.rail, e.at.toString(), e.phone).joinToString("|")
        val mac = Mac.getInstance("HmacSHA256")
        mac.init(SecretKeySpec(sha256("wirebrake-family-mac:$secret"), "HmacSHA256"))
        return hex(mac.doFinal(line.toByteArray()))
    }

    /** False for anything the other phone did not sign. */
    fun genuine(secret: String, e: FamilyEvent): Boolean =
        MessageDigest.isEqual(mac(secret, e).toByteArray(), e.mac.toByteArray())

    /** Old alerts are shown inside the app, not as if they were new. */
    fun fresh(e: FamilyEvent, nowSeconds: Long): Boolean =
        e.at > nowSeconds - OLDEST_SECONDS && e.at < nowSeconds + CLOCK_SLACK_SECONDS

    /** The same receipt from the app and from here, so it counts once. */
    fun receiptId(alertId: String, phone: String): String =
        hex(sha256("wirebrake-family-got:$alertId:$phone")).take(32)

    fun signed(secret: String, phone: String, id: String, kind: String, re: String, nowSeconds: Long): FamilyEvent {
        val event = FamilyEvent(id, kind, re, "unknown", "unknown", nowSeconds, phone, "")
        return event.copy(mac = mac(secret, event))
    }

    private fun sha256(text: String): ByteArray =
        MessageDigest.getInstance("SHA-256").digest(text.toByteArray())

    private fun hex(bytes: ByteArray): String = bytes.joinToString("") { "%02x".format(it) }
}
