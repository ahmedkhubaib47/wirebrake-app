package com.wirebrake.app

import java.io.BufferedReader

/**
 * Decides whether an incoming call deserves a warning. Pure Kotlin so it
 * can be checked without a phone. It never blocks or silences a call.
 *
 * Keep the area codes in sync with engine/lib/src/number_checker.dart;
 * app/test/native_sync_test.dart fails when they differ.
 */
internal object CallRules {
    enum class Warning { REPORTED, FAKED, COSTLY }

    val ONE_RING_AREAS = setOf(
        "242", "246", "264", "268", "284", "345", "441", "473", "649",
        "658", "664", "721", "758", "767", "784", "809", "829", "849",
        "868", "869", "876",
    )

    /** Ten digits for a U.S.-style number, or null. */
    fun normalize(raw: String?): String? {
        val digits = raw?.filter { it in '0'..'9' } ?: return null
        return when {
            digits.length == 10 -> digits
            digits.length == 11 && digits.startsWith("1") -> digits.substring(1)
            else -> null
        }
    }

    /**
     * @param networkFailed the carrier could not verify the caller ID.
     * @param reported looks the number up in the downloaded list.
     */
    fun warningFor(
        raw: String?,
        networkFailed: Boolean,
        reported: (String) -> Boolean,
    ): Warning? {
        if (networkFailed) return Warning.FAKED
        val ten = normalize(raw) ?: return null
        if (reported(ten)) return Warning.REPORTED
        if (ten[0] in "01" || ten[3] in "01") return Warning.FAKED
        if (ten.startsWith("900") || ten.substring(0, 3) in ONE_RING_AREAS) return Warning.COSTLY
        return null
    }

    /** One number per line. Reads line by line: the list can be long. */
    fun contains(list: BufferedReader, ten: String): Boolean =
        list.useLines { lines -> lines.any { it == ten } }
}
