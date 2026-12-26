package com.wirebrake.app

import android.Manifest
import android.accessibilityservice.AccessibilityServiceInfo
import android.app.Activity
import android.app.NotificationManager
import android.app.role.RoleManager
import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.content.pm.ApplicationInfo
import android.content.pm.PackageManager
import android.media.AudioManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import android.view.WindowManager
import android.view.accessibility.AccessibilityManager
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * Phone checks for the Dart side, channel `com.wirebrake.app/device`.
 * Everything here is read on request and nothing is stored or sent.
 */
internal class DeviceBridge(private val activity: Activity) : MethodChannel.MethodCallHandler {
    private var pendingRole: MethodChannel.Result? = null
    private var pendingPicture: MethodChannel.Result? = null

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        try {
            when (call.method) {
                "onCall" -> result.success(onCall())
                "remoteControl" -> result.success(remoteControl())
                "openAppInfo" -> result.success(openAppInfo(call.argument<String>("package")))
                "openAccessibility" -> result.success(open(Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS)))
                "callWarnings" -> result.success(callWarnings())
                "enableCallWarnings" -> enableCallWarnings(result)
                "openCallSettings" -> result.success(open(Intent(Settings.ACTION_MANAGE_DEFAULT_APPS_SETTINGS)))
                "secureScreen" -> {
                    secureScreen(call.argument<Boolean>("on") == true)
                    result.success(null)
                }
                "scanQr" -> ImageTools.scanQr(activity) { result.success(it) }
                "readPicture" -> pickPicture(result, many = false)
                "readPictures" -> pickPicture(result, many = true)
                "offerWidget" -> result.success(HelpEntry.offerWidget(activity))
                "offerTile" -> result.success(HelpEntry.offerTile(activity))
                "setReminder" -> {
                    val id = call.argument<String>("id").orEmpty()
                    val at = call.argument<Number>("at")?.toLong() ?: 0L
                    val set = Reminders.set(activity, id, at)
                    val able = FamilyWatch.canNotify(activity)
                    if (set && !able) askForNotices()
                    result.success(set && able)
                }
                "cancelReminder" -> {
                    Reminders.cancel(activity, call.argument<String>("id").orEmpty())
                    result.success(null)
                }
                "cancelReminders" -> {
                    Reminders.cancelAll(activity)
                    result.success(null)
                }
                // PDFs and pictures made for sharing. Android keeps them in the cache.
                "clearShared" -> {
                    activity.cacheDir.listFiles()?.forEach { it.deleteRecursively() }
                    result.success(null)
                }
                "familyWatch" -> {
                    val on = familyWatch(call.argument<List<Map<String, String>>>("links") ?: emptyList())
                    result.success(on)
                }
                "familyPush" -> FamilyPush.address(activity) { result.success(it) }
                "loadPack" -> result.success(SafetyStore.load(activity, bytes(call, "key")))
                "savePack" -> result.success(
                    SafetyStore.save(
                        activity,
                        bytes(call, "pack"),
                        bytes(call, "signature"),
                        bytes(call, "key"),
                        call.argument<List<String>>("numbers") ?: emptyList(),
                    ),
                )
                "clearPack" -> {
                    SafetyStore.clear(activity)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        } catch (e: RuntimeException) {
            result.error("unavailable", e.javaClass.simpleName, null)
        }
    }

    /** Copies the links for the background check. True if it can notify. */
    private fun familyWatch(links: List<Map<String, String>>): Boolean {
        FamilyWatch.setLinks(
            activity,
            links.map {
                FamilyLink(
                    it["secret"].orEmpty(),
                    it["server"].orEmpty(),
                    it["phone"].orEmpty(),
                    it["name"].orEmpty(),
                    it["number"].orEmpty(),
                )
            },
        )
        val able = FamilyWatch.canNotify(activity)
        if (links.isNotEmpty() && !able) askForNotices()
        return able
    }

    private fun bytes(call: MethodCall, name: String): ByteArray =
        call.argument<ByteArray>(name) ?: ByteArray(0)

    /** True during a phone or internet call. Needs no permission. */
    private fun onCall(): Boolean {
        val audio = activity.getSystemService(Context.AUDIO_SERVICE) as AudioManager
        return audio.mode == AudioManager.MODE_IN_CALL ||
            audio.mode == AudioManager.MODE_IN_COMMUNICATION
    }

    /**
     * Known screen-control apps, plus any app from outside the system
     * that holds the accessibility permission. Only the packages listed
     * in the manifest's <queries> can be seen; WireBrake does not read
     * the list of installed apps.
     */
    private fun remoteControl(): Map<String, Any> {
        val pm = activity.packageManager
        val apps = REMOTE_APPS.mapNotNull { name ->
            try {
                val info = pm.getApplicationInfo(name, 0)
                mapOf("package" to name, "label" to pm.getApplicationLabel(info).toString())
            } catch (_: PackageManager.NameNotFoundException) {
                null
            }
        }
        val manager = activity.getSystemService(Context.ACCESSIBILITY_SERVICE) as AccessibilityManager
        val controllers = manager
            .getEnabledAccessibilityServiceList(AccessibilityServiceInfo.FEEDBACK_ALL_MASK)
            .mapNotNull { it.resolveInfo?.serviceInfo }
            .filter { it.applicationInfo.flags and ApplicationInfo.FLAG_SYSTEM == 0 }
            .map { mapOf("package" to it.packageName, "label" to it.applicationInfo.loadLabel(pm).toString()) }
            .distinct()
        return mapOf("apps" to apps, "accessibility" to controllers)
    }

    private fun openAppInfo(name: String?): Boolean {
        if (name.isNullOrEmpty()) return false
        return open(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.fromParts("package", name, null)))
    }

    private fun open(intent: Intent): Boolean = try {
        activity.startActivity(intent)
        true
    } catch (_: ActivityNotFoundException) {
        false
    }

    /** `on`, `off`, `muted` (no notification permission) or `unavailable`. */
    private fun callWarnings(): String {
        if (Build.VERSION.SDK_INT < 29) return "unavailable"
        val roles = activity.getSystemService(RoleManager::class.java) ?: return "unavailable"
        if (!roles.isRoleAvailable(RoleManager.ROLE_CALL_SCREENING)) return "unavailable"
        if (!roles.isRoleHeld(RoleManager.ROLE_CALL_SCREENING)) return "off"
        val notices = activity.getSystemService(NotificationManager::class.java)
        return if (notices.areNotificationsEnabled()) "on" else "muted"
    }

    private fun enableCallWarnings(result: MethodChannel.Result) {
        val state = callWarnings()
        if (Build.VERSION.SDK_INT < 29 || state == "unavailable" || pendingRole != null) {
            result.success(state)
            return
        }
        if (state == "off") {
            pendingRole = result
            val roles = activity.getSystemService(RoleManager::class.java)
            try {
                activity.startActivityForResult(
                    roles.createRequestRoleIntent(RoleManager.ROLE_CALL_SCREENING),
                    REQUEST_ROLE,
                )
            } catch (_: ActivityNotFoundException) {
                pendingRole = null
                result.success(state)
            }
            return
        }
        askForNotices()
        result.success(callWarnings())
    }

    private fun askForNotices() {
        if (Build.VERSION.SDK_INT >= 33) {
            activity.requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), REQUEST_NOTICES)
        }
    }

    private fun secureScreen(on: Boolean) {
        val flag = WindowManager.LayoutParams.FLAG_SECURE
        if (on) activity.window.addFlags(flag) else activity.window.clearFlags(flag)
    }

    private fun pickPicture(result: MethodChannel.Result, many: Boolean) {
        if (pendingPicture != null) {
            result.success(null)
            return
        }
        pendingPicture = result
        // The system picker gives access to the one picture chosen.
        val pick = Intent(Intent.ACTION_GET_CONTENT)
            .addCategory(Intent.CATEGORY_OPENABLE)
            .setType("image/*")
            .putExtra(Intent.EXTRA_ALLOW_MULTIPLE, many)
        try {
            activity.startActivityForResult(pick, REQUEST_PICTURE)
        } catch (_: ActivityNotFoundException) {
            pendingPicture = null
            result.success(null)
        }
    }

    /** Returns true when the result belonged to this bridge. */
    fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
        when (requestCode) {
            REQUEST_ROLE -> {
                val waiting = pendingRole ?: return true
                pendingRole = null
                val state = callWarnings()
                if (state == "on" || state == "muted") askForNotices()
                waiting.success(state)
            }
            REQUEST_PICTURE -> {
                val waiting = pendingPicture ?: return true
                pendingPicture = null
                val pictures = picturesFrom(data)
                if (resultCode != Activity.RESULT_OK || pictures.isEmpty()) {
                    waiting.success(null)
                } else {
                    // An empty string means "opened, but no words found".
                    readInOrder(pictures, "") { waiting.success(it) }
                }
            }
            else -> return false
        }
        return true
    }

    private fun picturesFrom(data: Intent?): List<Uri> {
        val clip = data?.clipData
        val many = if (clip == null) {
            emptyList()
        } else {
            (0 until clip.itemCount).mapNotNull { clip.getItemAt(it).uri }
        }
        return many.ifEmpty { listOfNotNull(data?.data) }.take(MAX_PICTURES)
    }

    /** One picture at a time, so a long chat cannot exhaust memory. */
    private fun readInOrder(left: List<Uri>, soFar: String, done: (String) -> Unit) {
        val next = left.firstOrNull()
        if (next == null || soFar.length >= SharedText.MAX_CHARS) {
            done(soFar.take(SharedText.MAX_CHARS))
            return
        }
        ImageTools.readText(activity, next) { words ->
            readInOrder(left.drop(1), listOf(soFar, words.orEmpty()).filter { it.isNotEmpty() }.joinToString("\n"), done)
        }
    }

    companion object {
        private const val MAX_PICTURES = 10
        const val CHANNEL_NAME = "com.wirebrake.app/device"
        private const val REQUEST_ROLE = 7101
        private const val REQUEST_PICTURE = 7102
        private const val REQUEST_NOTICES = 7103

        /** Keep in sync with <queries> in AndroidManifest.xml. */
        val REMOTE_APPS = listOf(
            "com.anydesk.anydeskandroid",
            "com.teamviewer.quicksupport.market",
            "com.teamviewer.teamviewer.market.mobile",
            "com.teamviewer.host.market",
            "com.carriez.flutter_hbb",
            "com.sand.airdroid",
            "com.sand.airmirror",
            "com.zoho.assist.agent",
            "com.splashtop.sos",
        )
    }
}
