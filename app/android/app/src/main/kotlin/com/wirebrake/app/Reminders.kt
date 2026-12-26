package com.wirebrake.app

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.job.JobInfo
import android.app.job.JobParameters
import android.app.job.JobScheduler
import android.app.job.JobService
import android.content.ComponentName
import android.content.Context
import android.os.Build
import android.os.PersistableBundle

/**
 * A reminder the user asked for, such as "check this tomorrow". The notice
 * says only that a WireBrake reminder is due: no money, name, or reason,
 * because other people can see it. Android may show it some minutes late.
 */
internal object Reminders {
    const val ROUTE = "/cases"
    const val ID = "id"
    private const val CHANNEL = "reminders"

    /** Job ids 1000 to 65535. The family check uses a lower number. */
    private const val FIRST = 1000
    private const val COUNT = 64536
    private const val LATE = 15 * 60_000L
    private const val LONGEST = 366L * 24 * 3600_000

    fun jobId(id: String): Int = FIRST + Math.floorMod(id.hashCode(), COUNT)

    /** Milliseconds from [now] to [at], or null for a time that makes no sense. */
    fun delay(at: Long, now: Long): Long? = (at - now).takeIf { it in 1..LONGEST }

    fun set(context: Context, id: String, at: Long): Boolean {
        val wait = delay(at, System.currentTimeMillis()) ?: return false
        if (id.isEmpty()) return false
        val jobs = context.getSystemService(JobScheduler::class.java) ?: return false
        return jobs.schedule(
            JobInfo.Builder(jobId(id), ComponentName(context, ReminderJob::class.java))
                .setMinimumLatency(wait)
                .setOverrideDeadline(wait + LATE)
                .setPersisted(true)
                .setExtras(PersistableBundle().apply { putString(ID, id) })
                .build(),
        ) == JobScheduler.RESULT_SUCCESS
    }

    fun cancel(context: Context, id: String) {
        context.getSystemService(JobScheduler::class.java)?.cancel(jobId(id))
        context.getSystemService(NotificationManager::class.java)?.cancel(jobId(id))
    }

    fun cancelAll(context: Context) {
        val jobs = context.getSystemService(JobScheduler::class.java) ?: return
        val ours = jobs.allPendingJobs.filter { it.service.className == ReminderJob::class.java.name }
        for (job in ours) jobs.cancel(job.id)
        val notices = context.getSystemService(NotificationManager::class.java) ?: return
        for (notice in notices.activeNotifications) {
            if (notice.id >= FIRST && notice.notification.channelIdOrNull() == CHANNEL) notices.cancel(notice.id)
        }
    }

    private fun Notification.channelIdOrNull(): String? =
        if (Build.VERSION.SDK_INT >= 26) channelId else null

    fun show(context: Context, id: String) {
        if (Build.VERSION.SDK_INT < 26 || !FamilyWatch.canNotify(context)) return
        val manager = context.getSystemService(NotificationManager::class.java)
        manager.createNotificationChannel(
            NotificationChannel(
                CHANNEL,
                context.getString(R.string.reminder_channel),
                NotificationManager.IMPORTANCE_DEFAULT,
            ),
        )
        manager.notify(
            jobId(id),
            Notification.Builder(context, CHANNEL)
                .setSmallIcon(android.R.drawable.ic_popup_reminder)
                .setContentTitle(context.getString(R.string.reminder_title))
                .setCategory(Notification.CATEGORY_REMINDER)
                .setContentIntent(
                    PendingIntent.getActivity(
                        context,
                        jobId(id),
                        HelpEntry.intent(context, ROUTE),
                        PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
                    ),
                )
                .setAutoCancel(true)
                .build(),
        )
    }
}

class ReminderJob : JobService() {
    override fun onStartJob(params: JobParameters): Boolean {
        Reminders.show(applicationContext, params.extras.getString(Reminders.ID).orEmpty())
        return false
    }

    override fun onStopJob(params: JobParameters): Boolean = false
}
