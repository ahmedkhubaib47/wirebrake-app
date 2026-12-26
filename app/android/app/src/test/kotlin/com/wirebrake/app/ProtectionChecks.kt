package com.wirebrake.app

import java.security.KeyPairGenerator
import java.security.Signature
import java.security.spec.ECGenParameterSpec

/**
 * Standalone JVM checks for call warnings and the safety-list signature.
 * Compile like SharedTextChecks.kt, adding CallRules.kt and
 * SafetyStore.kt, and run com.wirebrake.app.ProtectionChecksKt.
 *
 * Optional arguments: pack file, signature file, public key (base64), to
 * confirm that tools/safety_pack output verifies here.
 */
fun main(args: Array<String>) {
    val reported = { n: String -> n == "4045550123" }
    fun warn(n: String?, failed: Boolean = false) = CallRules.warningFor(n, failed, reported)
    check(warn("+14045550123") == CallRules.Warning.REPORTED)
    check(warn("4045550199") == null)
    check(warn("4045550199", failed = true) == CallRules.Warning.FAKED)
    check(warn(null) == null) // private caller: nothing to look up
    check(warn("+442079460958") == null)
    check(warn("1234567890") == CallRules.Warning.FAKED)
    check(warn("8765550123") == CallRules.Warning.COSTLY)
    check(warn("9005550123") == CallRules.Warning.COSTLY)
    check(CallRules.contains("4045550120\n4045550123\n".reader().buffered(), "4045550123"))
    check(!CallRules.contains("4045550120\n40455501234\n".reader().buffered(), "4045550123"))

    check(HelpEntry.allowed("/help") == "/help")
    check(HelpEntry.allowed("/settings") == null)
    check(HelpEntry.allowed("https://evil.example") == null)
    check(HelpEntry.allowed(null) == null)

    familyChecks()
    check(HelpEntry.allowed("/cases") == "/cases")
    check(Reminders.jobId("a") != Reminders.jobId("b"))
    check(Reminders.jobId("polygenelubricants") >= 1000) // hashCode is Int.MIN_VALUE
    check(Reminders.delay(2000, 1000) == 1000L)
    check(Reminders.delay(1000, 1000) == null)
    check(Reminders.delay(Long.MAX_VALUE, 0) == null)

    val pair = KeyPairGenerator.getInstance("EC").run {
        initialize(ECGenParameterSpec("secp256r1"))
        generateKeyPair()
    }
    val pack = """{"schema":1}""".toByteArray()
    val sig = Signature.getInstance("SHA256withECDSA").run {
        initSign(pair.private)
        update(pack)
        sign()
    }
    check(PackSignature.valid(pack, sig, pair.public.encoded))
    check(!PackSignature.valid("""{"schema":2}""".toByteArray(), sig, pair.public.encoded))
    check(!PackSignature.valid(pack, sig.copyOf(sig.size - 1), pair.public.encoded))
    check(!PackSignature.valid(pack, ByteArray(0), pair.public.encoded))
    check(!PackSignature.valid(pack, sig, ByteArray(0)))
    if (args.size == 3) {
        val file = java.io.File(args[0]).readBytes()
        check(PackSignature.valid(file, java.io.File(args[1]).readBytes(), java.util.Base64.getDecoder().decode(args[2])))
        println("PASS: signed pack from the build tool verifies")
    }
    println("PASS: call warnings and safety-list signature")
}

/** The values in data/family_link_vectors.json. */
private fun familyChecks() {
    val secret = "q83vEjRWeJCrze8SNFZ4kKvN7xI0VniQq83vEjRWeJA"
    check(FamilyRules.channel(secret) == "f2de210e0c850540f87541c4e90cf130e51beaa5971df0a4473a91bd5c2ae8b7")
    val e = FamilyEvent(
        "0f".repeat(16), "help", "", "500_5000", "gift_card", 1798092000, "11".repeat(16),
        "45c915e11cf8c008a21ac2e5875c2a74f39695ca1c80ae48d2c655f86e68317f",
    )
    check(FamilyRules.genuine(secret, e))
    check(!FamilyRules.genuine(secret, e.copy(kind = "stop")))
    check(!FamilyRules.genuine("other", e))
    check(FamilyRules.fresh(e, 1798092060))
    check(!FamilyRules.fresh(e, 1798092000 + 25 * 3600))
    check(FamilyRules.receiptId(e.id, e.phone).length == 32)
    println("receipt ${FamilyRules.receiptId(e.id, "22".repeat(16))}")
    println("PASS: family alerts")
}
