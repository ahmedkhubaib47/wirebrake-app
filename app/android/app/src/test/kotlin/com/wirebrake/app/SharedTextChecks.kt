package com.wirebrake.app

import android.content.Intent

/**
 * Standalone Kotlin/JVM checks. From app/android/app/src, with JDK 17+,
 * Kotlin CLI 2.2.20 and Android SDK 36:
 * kotlinc main/kotlin/com/wirebrake/app/SharedText.kt \
 *   test/kotlin/com/wirebrake/app/SharedTextChecks.kt \
 *   -cp "$ANDROID_HOME/platforms/android-36/android.jar" \
 *   -include-runtime -d /tmp/wirebrake-intake.jar
 * java -jar /tmp/wirebrake-intake.jar
 *
 * Intent field names are compile-time constants. These checks do not
 * require an emulator or exercise real Android dispatch.
 */
fun main() {
    check(SharedText.extraFor(Intent.ACTION_SEND) == Intent.EXTRA_TEXT)
    check(SharedText.extraFor(Intent.ACTION_PROCESS_TEXT) == Intent.EXTRA_PROCESS_TEXT)
    check(SharedText.extraFor(Intent.ACTION_SEND_MULTIPLE) == null)
    check(SharedText.extraFor(Intent.ACTION_VIEW) == null)
    check(SharedText.extraFor(null) == null)
    check(SharedText.isPicture(Intent.ACTION_SEND, "image/png"))
    check(!SharedText.isPicture(Intent.ACTION_SEND, "text/plain"))
    check(!SharedText.isPicture(Intent.ACTION_VIEW, "image/png"))
    val own = "com.wirebrake.app"
    check(SharedText.isForeignContent("content", "media", own))
    check(!SharedText.isForeignContent("file", null, own))
    check(!SharedText.isForeignContent("content", "$own.flutter.share_provider", own))
    check(!SharedText.isForeignContent("content", "0@$own.files", own))

    val plain = "text/plain"
    val unicode = "🚦 Check this before paying"
    check(SharedText.plainText("text/plain; charset=UTF-8", " $unicode ") == unicode)
    check(SharedText.plainText("TEXT/PLAIN", StringBuilder(unicode)) == unicode)
    check(SharedText.plainText("text/html", unicode) == null)
    check(SharedText.plainText(null, unicode) == null)
    check(SharedText.plainText(plain, null) == null)
    check(SharedText.plainText(plain, "  \n\t ") == null)
    val atLimit = "a".repeat(19998) + "🚦"
    check(SharedText.plainText(plain, atLimit) == atLimit)
    check(SharedText.plainText(plain, atLimit + "a") == null)
    check(SharedText.plainText(plain, "a".repeat(19999) + "🚦") == null)

    val received = mutableListOf<String>()
    val intake = SharedText()
    check(intake.receive("cold") { received.add(it) })
    check(!intake.receive("second during startup") { received.add(it) })
    check(received.isEmpty())
    check(intake.takeInitial() == "cold")
    check(intake.takeInitial() == null)
    check(intake.receive("warm") { received.add(it) })
    check(intake.receive("another") { received.add(it) })
    check(received == listOf("warm", "another"))
    check(intake.takeInitial() == null)
    val noLaunchShare = SharedText()
    check(noLaunchShare.takeInitial() == null)
    check(noLaunchShare.receive("sent later") { received.add(it) })
    check(received.last() == "sent later")
    println("PASS: Android text actions, MIME and Unicode limits, one-shot and warm delivery")
}
