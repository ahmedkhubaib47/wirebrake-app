package com.wirebrake.app

import android.Manifest
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.job.JobInfo
import android.app.job.JobParameters
import android.app.job.JobScheduler
import android.app.job.JobService
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import java.io.IOException
import java.net.HttpURLConnection
import java.net.URL
import java.security.SecureRandom
import javax.net.ssl.HttpsURLConnection
import org.json.JSONArray
import org.json.JSONException
import org.json.JSONObject

/** A linked phone, as the background check needs it. */
internal data class FamilyLink(
    val secret: String,
    val server: String,
    val phone: String,
    val name: String,
    val number: String,
)

/**
 * Family alerts while the app is closed. Holds a copy of the links in this
 * app's private storage (never backed up), looks for new events, and shows
 * them. Does nothing at all until the user links a phone.
 */
internal object FamilyWatch {
    const val ROUTE = "/family-live"
    private const val JOB_ID = 51
    private const val FIFTEEN_MINUTES = 15 * 60_000L
    private const val MAX_RESPONSE = 256 * 1024
    private const val CHANNEL = "family_alerts"
    private const val REMEMBERED = 400
    private val lock = Any()

    private fun prefs(context: Context): SharedPreferences =
        context.getSharedPreferences("family_watch", Context.MODE_PRIVATE)

    /** Replaces the watched links. An empty list turns the check off. */
    fun setLinks(context: Context, links: List<FamilyLink>) {
        val saved = JSONArray()
        for (l in links) {
            saved.put(
                JSONObject().put("secret", l.secret).put("server", l.server).put("phone", l.phone)
                    .put("name", l.name).put("number", l.number),
            )
        }
        if (links.isEmpty()) {
            prefs(context).edit().clear().apply()
        } else {
            prefs(context).edit().putString("links", saved.toString()).apply()
        }
        schedule(context, links.isNotEmpty())
    }

    fun links(context: Context): List<FamilyLink> = try {
        val saved = JSONArray(prefs(context).getString("links", "[]"))
        (0 until saved.length()).map { saved.getJSONObject(it) }.map {
            FamilyLink(
                it.getString("secret"),
                it.getString("server"),
                it.getString("phone"),
                it.getString("name"),
                it.optString("number"),
            )
        }
    } catch (_: JSONException) {
        emptyList()
    }

    private fun schedule(context: Context, on: Boolean) {
        val jobs = context.getSystemService(JobScheduler::class.java) ?: return
        if (!on) {
            jobs.cancel(JOB_ID)
            return
        }
        jobs.schedule(
            JobInfo.Builder(JOB_ID, ComponentName(context, FamilyJob::class.java))
                .setRequiredNetworkType(JobInfo.NETWORK_TYPE_ANY)
                // Android's shortest repeat. Push, when set up, is instant.
                .setPeriodic(FIFTEEN_MINUTES)
                .setPersisted(true)
                .build(),
        )
    }

    /** Looks for new events on every link. Call off the main thread. */
    fun check(context: Context) = synchronized(lock) {
        for (link in links(context)) {
            try {
                check(context, link)
            } catch (_: UnknownLink) {
                rejoin(context, link)
            } catch (_: IOException) {
                // Offline or server trouble. The next check tries again.
            } catch (_: JSONException) {
                // Not a WireBrake server. Nothing to show.
            }
        }
    }

    /** The server lost its data. Joining again repairs the link. */
    private fun rejoin(context: Context, link: FamilyLink) {
        try {
            val token = prefs(context).getString("push", null)
            post(link, "join", request(link).put("push_token", token ?: JSONObject.NULL))
            // Events already shown are skipped by id.
            prefs(context).edit().remove("after_" + FamilyRules.channel(link.secret)).apply()
        } catch (_: IOException) {
            // The next check tries again.
        } catch (_: JSONException) {
            // Not a WireBrake server.
        }
    }

    private fun check(context: Context, link: FamilyLink) {
        val store = prefs(context)
        val cursor = "after_" + FamilyRules.channel(link.secret)
        val answer = post(link, "poll", request(link).put("after", store.getLong(cursor, 0L)))
        val events = answer.optJSONArray("events") ?: JSONArray()
        val seen = (store.getString("seen", "") ?: "").split(",").filter { it.isNotEmpty() }.toMutableList()
        val now = System.currentTimeMillis() / 1000
        for (i in 0 until events.length()) {
            val e = parse(events.getJSONObject(i))
            if (e.id in seen || !FamilyRules.genuine(link.secret, e)) continue
            seen.add(e.id)
            if (!FamilyRules.fresh(e, now)) continue
            val shown = (e.kind in FamilyRules.ALERTS || e.kind in FamilyRules.ANSWERS) && show(context, link, e)
            if (shown && e.kind in FamilyRules.ALERTS) {
                send(link, FamilyRules.receiptId(e.id, link.phone), "got", e.id)
            }
        }
        store.edit()
            .putLong(cursor, answer.optLong("next"))
            .putString("seen", seen.takeLast(REMEMBERED).joinToString(","))
            .apply()
    }

    /** Sends an answer from a notification button. */
    fun answer(context: Context, secret: String, alertId: String, kind: String): Boolean {
        val link = links(context).firstOrNull { it.secret == secret } ?: return false
        val id = ByteArray(16).also { SecureRandom().nextBytes(it) }.joinToString("") { "%02x".format(it) }
        return try {
            send(link, id, kind, alertId)
            true
        } catch (_: IOException) {
            false
        } catch (_: JSONException) {
            false
        }
    }

    /** Kept so a repaired link can still be woken. */
    fun remember(context: Context, pushToken: String) {
        if (links(context).isEmpty()) return
        prefs(context).edit().putString("push", pushToken).apply()
    }

    /** Tells the server where to wake this phone. */
    fun join(context: Context, pushToken: String) {
        remember(context, pushToken)
        for (link in links(context)) {
            try {
                post(link, "join", request(link).put("push_token", pushToken))
            } catch (_: IOException) {
                // The 15-minute check still runs.
            } catch (_: JSONException) {
                // Not a WireBrake server.
            }
        }
    }

    private fun send(link: FamilyLink, id: String, kind: String, re: String) {
        val e = FamilyRules.signed(link.secret, link.phone, id, kind, re, System.currentTimeMillis() / 1000)
        val body = JSONObject().put("id", e.id).put("kind", e.kind).put("re", e.re).put("band", e.band)
            .put("rail", e.rail).put("at", e.at).put("phone", e.phone).put("mac", e.mac)
        post(link, "send", request(link).put("event", body))
    }

    private fun request(link: FamilyLink) =
        JSONObject().put("channel", FamilyRules.channel(link.secret)).put("phone", link.phone)

    private fun parse(o: JSONObject) = FamilyEvent(
        o.getString("id"), o.getString("kind"), o.getString("re"), o.getString("band"),
        o.getString("rail"), o.getLong("at"), o.getString("phone"), o.getString("mac"),
    )

    private fun post(link: FamilyLink, path: String, body: JSONObject): JSONObject {
        val connection = URL("${link.server}/v1/family/$path").openConnection() as? HttpsURLConnection
            ?: throw IOException("https only")
        try {
            connection.requestMethod = "POST"
            connection.instanceFollowRedirects = false
            connection.connectTimeout = 10_000
            connection.readTimeout = 10_000
            connection.doOutput = true
            connection.setRequestProperty("Content-Type", "application/json")
            connection.outputStream.use { it.write(body.toString().toByteArray()) }
            if (connection.responseCode == HttpURLConnection.HTTP_NOT_FOUND) throw UnknownLink()
            if (connection.responseCode !in HttpURLConnection.HTTP_OK..HttpURLConnection.HTTP_CREATED) {
                throw IOException("HTTP ${connection.responseCode}")
            }
            // A misbehaving server must not exhaust memory.
            val buffer = java.io.ByteArrayOutputStream()
            connection.inputStream.use { input ->
                val chunk = ByteArray(8192)
                while (true) {
                    val n = input.read(chunk)
                    if (n < 0) break
                    buffer.write(chunk, 0, n)
                    if (buffer.size() > MAX_RESPONSE) throw IOException("too large")
                }
            }
            return JSONObject(buffer.toString("UTF-8"))
        } finally {
            connection.disconnect()
        }
    }

    fun canNotify(context: Context): Boolean {
        val manager = context.getSystemService(NotificationManager::class.java) ?: return false
        return manager.areNotificationsEnabled() &&
            (
                Build.VERSION.SDK_INT < 33 ||
                    context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) ==
                    PackageManager.PERMISSION_GRANTED
                )
    }

    /** False when notifications are off, so no receipt is sent. */
    private fun show(context: Context, link: FamilyLink, e: FamilyEvent): Boolean {
        if (Build.VERSION.SDK_INT < 26 || !canNotify(context)) return false
        val manager = context.getSystemService(NotificationManager::class.java)
        manager.createNotificationChannel(
            NotificationChannel(
                CHANNEL,
                context.getString(R.string.family_channel),
                NotificationManager.IMPORTANCE_HIGH,
            ),
        )
        val (title, text) = when (e.kind) {
            "help" -> R.string.family_help_title to R.string.family_help_text
            "about_to_pay" -> R.string.family_pay_title to R.string.family_pay_text
            "paid" -> R.string.family_paid_title to R.string.family_paid_text
            "stop" -> R.string.family_stop_title to R.string.family_stop_text
            "calling" -> R.string.family_calling_title to R.string.family_calling_text
            else -> R.string.family_test_title to R.string.family_test_text
        }
        val number = e.id.hashCode()
        val open = PendingIntent.getActivity(
            context,
            number,
            HelpEntry.intent(context, ROUTE),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        val words = context.getString(text)
        val notice = Notification.Builder(context, CHANNEL)
            .setSmallIcon(android.R.drawable.stat_sys_warning)
            .setContentTitle(context.getString(title, link.name))
            .setContentText(words)
            .setStyle(Notification.BigTextStyle().bigText(words))
            .setCategory(Notification.CATEGORY_MESSAGE)
            .setWhen(e.at * 1000)
            .setShowWhen(true)
            .setContentIntent(open)
            .setAutoCancel(true)
        if (e.kind == "help" || e.kind == "about_to_pay") {
            val stop = Intent(context, FamilyReply::class.java)
                .putExtra("secret", link.secret)
                .putExtra("alert", e.id)
                .putExtra("notice", number)
            notice.addAction(
                Notification.Action.Builder(
                    null,
                    context.getString(R.string.family_say_stop),
                    PendingIntent.getBroadcast(
                        context,
                        number,
                        stop,
                        PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
                    ),
                ).build(),
            )
        }
        if (e.kind in FamilyRules.ALERTS && link.number.isNotEmpty()) {
            notice.addAction(
                Notification.Action.Builder(
                    null,
                    context.getString(R.string.family_call, link.name),
                    PendingIntent.getActivity(
                        context,
                        number,
                        // Opens the dialer with the saved number. Never calls.
                        Intent(Intent.ACTION_DIAL, Uri.fromParts("tel", link.number, null)),
                        PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
                    ),
                ).build(),
            )
        }
        manager.notify(number, notice.build())
        return true
    }

    /** Replaces the alert with what happened to the answer. */
    fun answered(context: Context, notice: Int, sent: Boolean) {
        if (Build.VERSION.SDK_INT < 26 || !canNotify(context)) return
        context.getSystemService(NotificationManager::class.java).notify(
            notice,
            Notification.Builder(context, CHANNEL)
                .setSmallIcon(android.R.drawable.stat_sys_warning)
                .setContentTitle(
                    context.getString(if (sent) R.string.family_stop_sent else R.string.family_stop_failed),
                )
                .setContentText(context.getString(R.string.family_call_now))
                .setAutoCancel(true)
                .build(),
        )
    }
}

/** The server does not know this phone on this link. */
private class UnknownLink : IOException()

/** The every-15-minutes check. */
class FamilyJob : JobService() {
    override fun onStartJob(params: JobParameters): Boolean {
        Thread {
            FamilyWatch.check(applicationContext)
            jobFinished(params, false)
        }.start()
        return true
    }

    override fun onStopJob(params: JobParameters): Boolean = true
}

/** "Say STOP" on a notification. */
class FamilyReply : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val secret = intent.getStringExtra("secret") ?: return
        val alert = intent.getStringExtra("alert") ?: return
        val notice = intent.getIntExtra("notice", 0)
        val waiting = goAsync()
        Thread {
            try {
                FamilyWatch.answered(context, notice, FamilyWatch.answer(context, secret, alert, "stop"))
            } finally {
                waiting.finish()
            }
        }.start()
    }
}
