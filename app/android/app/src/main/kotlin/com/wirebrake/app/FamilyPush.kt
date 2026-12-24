package com.wirebrake.app

import android.content.Context
import com.google.firebase.FirebaseApp
import com.google.firebase.messaging.FirebaseMessaging
import com.google.firebase.messaging.FirebaseMessagingService
import com.google.firebase.messaging.RemoteMessage

/**
 * Instant wake-up for family alerts, through Firebase Cloud Messaging.
 * Present only in builds made with the Firebase values (see
 * docs/family-alerts.md), and silent until a phone is linked. The push
 * holds no content: it only starts the same check that runs every 15
 * minutes.
 */
class FamilyPush : FirebaseMessagingService() {
    override fun onMessageReceived(message: RemoteMessage) {
        if (message.data["wirebrake"] == "family") FamilyWatch.check(applicationContext)
    }

    override fun onNewToken(token: String) {
        FamilyWatch.join(applicationContext, token)
    }

    companion object {
        /** This app's push address on this phone, or null without Firebase. */
        fun address(context: Context, done: (String?) -> Unit) {
            if (FirebaseApp.getApps(context).isEmpty()) {
                done(null)
                return
            }
            FirebaseMessaging.getInstance().token.addOnCompleteListener { task ->
                val token = if (task.isSuccessful) task.result else null
                if (token != null) FamilyWatch.remember(context, token)
                done(token)
            }
        }
    }
}
