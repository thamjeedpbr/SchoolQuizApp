package com.hywill.learning

import android.app.Notification
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Intent
import android.graphics.drawable.Icon
import android.os.Build
import android.service.notification.StatusBarNotification
import android.util.Log
import com.google.firebase.messaging.RemoteMessage
import io.flutter.plugins.firebase.messaging.FlutterFirebaseMessagingService

/**
 * Shows a push in the notification bar while the app is open too, and puts our
 * logo, in colour, on every notification.
 *
 * With the app closed Firebase draws the notification itself, and it can set only
 * the small icon - which Android paints in one colour. So the one it has just
 * shown is shown again, unchanged, with the logo as its large icon. Whatever goes
 * wrong here, Firebase's own notification is already on the screen.
 */
class HywillMessagingService : FlutterFirebaseMessagingService() {
    /**
     * A message with a notification in it comes here only when the app is on the
     * screen: Firebase shows it itself otherwise, and never while the app is open.
     */
    override fun onMessageReceived(remoteMessage: RemoteMessage) {
        super.onMessageReceived(remoteMessage)
        val message = remoteMessage.notification ?: return

        try {
            val id = remoteMessage.messageId ?: return
            // What Firebase's own notification carries: the plugin knows the
            // message by its id, and opens what it is about.
            val open = Intent(this, MainActivity::class.java)
                .putExtras(remoteMessage.toIntent())
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
            val tap = PendingIntent.getActivity(
                this,
                id.hashCode(),
                open,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )

            val notification = builder()
                .setSmallIcon(R.drawable.ic_notification)
                .setLargeIcon(Icon.createWithResource(this, R.drawable.notification_logo))
                .setColor(getColor(R.color.notification))
                .setContentTitle(message.title)
                .setContentText(message.body)
                .setStyle(Notification.BigTextStyle().bigText(message.body))
                .setContentIntent(tap)
                .setAutoCancel(true)
                .build()
            getSystemService(NotificationManager::class.java).notify(id, 0, notification)
        } catch (e: Exception) {
            Log.w("Hywill", "The notification is only in the inbox.", e)
        }
    }

    private fun builder(): Notification.Builder =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            // The channel MainActivity makes, and AndroidManifest names.
            Notification.Builder(this, "general")
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this).setDefaults(Notification.DEFAULT_ALL)
        }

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
