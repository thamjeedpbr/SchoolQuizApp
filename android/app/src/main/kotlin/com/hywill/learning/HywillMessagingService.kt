package com.hywill.learning

import android.app.Notification
import android.app.NotificationManager
import android.content.Intent
import android.graphics.drawable.Icon
import android.os.Build
import android.service.notification.StatusBarNotification
import android.util.Log
import io.flutter.plugins.firebase.messaging.FlutterFirebaseMessagingService

/**
 * Puts our logo, in colour, on a notification.
 *
 * With the app closed Firebase draws the notification itself, and it can set only
 * the small icon - which Android paints in one colour. So the one it has just
 * shown is shown again, unchanged, with the logo as its large icon. Whatever goes
 * wrong here, Firebase's own notification is already on the screen.
 */
class HywillMessagingService : FlutterFirebaseMessagingService() {
    // Runs on Firebase's own background thread, and returns once it has shown the message.
    override fun handleIntent(intent: Intent) {
        val before = System.currentTimeMillis()
        super.handleIntent(intent)

        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.N) return
        // Not a message that Firebase shows.
        if (intent.extras?.getString("gcm.n.e") != "1" && intent.extras?.getString("gcm.notification.e") != "1") return

        try {
            addLogo(before)
        } catch (e: Exception) {
            Log.w("Hywill", "The notification keeps its plain icon.", e)
        }
    }

    private fun addLogo(since: Long) {
        val manager = getSystemService(NotificationManager::class.java)

        // The system lists a notification a moment after it was posted.
        repeat(TRIES) {
            val shown = manager.activeNotifications.filter { it.postTime >= since && it.notification.getLargeIcon() == null }
            if (shown.isNotEmpty()) return shown.forEach { manager.notify(it.tag, it.id, withLogo(it)) }
            Thread.sleep(WAIT_MS)
        }
    }

    private fun withLogo(shown: StatusBarNotification): Notification =
        Notification.Builder.recoverBuilder(this, shown.notification)
            .setLargeIcon(Icon.createWithResource(this, R.drawable.notification_logo))
            // The same message: no second sound.
            .setOnlyAlertOnce(true)
            .build()

    private companion object {
        const val TRIES = 5
        const val WAIT_MS = 100L
    }
}
