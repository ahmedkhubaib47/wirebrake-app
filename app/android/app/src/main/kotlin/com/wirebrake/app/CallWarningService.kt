package com.wirebrake.app

import android.Manifest
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.telecom.Call
import android.telecom.CallScreeningService
import android.telecom.Connection
import java.io.IOException

/**
 * Shows a warning next to an incoming call from an unknown number.
 *
 * Runs only after the user makes WireBrake the caller ID app. Android
 * skips it for saved contacts. Every call is allowed to ring: a wrong
 * warning must never cost someone a call from a hospital. Nothing about
 * the call is stored or sent.
 */
class CallWarningService : CallScreeningService() {
    override fun onScreenCall(details: Call.Details) {
        // Answer the system first. The lookup must not delay the ring.
        respondToCall(details, CallResponse.Builder().build())
        if (Build.VERSION.SDK_INT >= 29 && details.callDirection != Call.Details.DIRECTION_INCOMING) return
        val failed = Build.VERSION.SDK_INT >= 30 &&
            details.callerNumberVerificationStatus == Connection.VERIFICATION_STATUS_FAILED
        val warning = CallRules.warningFor(
            details.handle?.schemeSpecificPart,
            failed,
        ) { ten ->
            try {
                val list = SafetyStore.numbersFile(this)
                list.exists() && CallRules.contains(list.bufferedReader(), ten)
            } catch (_: IOException) {
                false
            }
        } ?: return
        show(warning)
    }

    private fun show(warning: CallRules.Warning) {
        if (Build.VERSION.SDK_INT < 26) return
        if (Build.VERSION.SDK_INT >= 33 &&
            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
        ) return
        val manager = getSystemService(NotificationManager::class.java)
        manager.createNotificationChannel(
            NotificationChannel(CHANNEL, getString(R.string.call_channel), NotificationManager.IMPORTANCE_HIGH),
        )
        val text = getString(
            when (warning) {
                CallRules.Warning.REPORTED -> R.string.call_reported
                CallRules.Warning.FAKED -> R.string.call_faked
                CallRules.Warning.COSTLY -> R.string.call_costly
            },
        )
        val open = PendingIntent.getActivity(
            this,
            0,
            Intent(this, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        manager.notify(
            NOTIFICATION_ID,
            Notification.Builder(this, CHANNEL)
                .setSmallIcon(android.R.drawable.stat_sys_warning)
                .setContentTitle(getString(R.string.call_title))
                .setContentText(text)
                .setStyle(Notification.BigTextStyle().bigText(text))
                .setCategory(Notification.CATEGORY_CALL)
                .setContentIntent(open)
                .setAutoCancel(true)
                .setTimeoutAfter(TEN_MINUTES)
                .build(),
        )
    }

    companion object {
        private const val CHANNEL = "call_warnings"
        private const val NOTIFICATION_ID = 41
        private const val TEN_MINUTES = 600_000L
    }
}
