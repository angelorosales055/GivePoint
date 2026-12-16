package com.example.givepoint

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Person
import android.app.RemoteInput
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.graphics.BitmapFactory
import android.media.AudioAttributes
import android.media.RingtoneManager
import android.os.Build
import org.json.JSONObject
import java.io.OutputStreamWriter
import java.net.HttpURLConnection
import java.net.URL
import java.util.concurrent.ConcurrentHashMap

data class StackedChatMessage(
    val sender: String,
    val text: String,
    val timestampMs: Long,
    val isSelf: Boolean = false
)

object ChatNotificationStore {
    const val NOTIF_CHANNEL_ID = "givepoint_alerts_v1"
    const val NOTIF_CHANNEL_NAME = "GivePoint Messages & Updates"
    const val KEY_REPLY_TEXT = "key_givepoint_reply_text"
    const val ACTION_INLINE_REPLY = "com.example.givepoint.ACTION_INLINE_REPLY"

    private val historyMap = ConcurrentHashMap<Int, MutableList<StackedChatMessage>>()

    fun notifIdForConversation(conversationId: Int): Int = 10000 + conversationId

    fun appendMessage(conversationId: Int, sender: String, text: String, isSelf: Boolean = false): List<StackedChatMessage> {
        val list = historyMap.getOrPut(conversationId) { mutableListOf() }
        synchronized(list) {
            list.add(StackedChatMessage(sender = sender, text = text, timestampMs = System.currentTimeMillis(), isSelf = isSelf))
            while (list.size > 6) {
                list.removeAt(0)
            }
            return list.toList()
        }
    }

    fun clearConversation(context: Context, conversationId: Int) {
        historyMap.remove(conversationId)
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        manager.cancel(notifIdForConversation(conversationId))
    }

    fun clearAll(context: Context) {
        historyMap.clear()
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        manager.cancelAll()
    }

    fun ensureChannel(context: Context) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            if (manager.getNotificationChannel(NOTIF_CHANNEL_ID) == null) {
                val soundUri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
                val audioAttrs = AudioAttributes.Builder()
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .setUsage(AudioAttributes.USAGE_NOTIFICATION)
                    .build()
                val channel = NotificationChannel(
                    NOTIF_CHANNEL_ID,
                    NOTIF_CHANNEL_NAME,
                    NotificationManager.IMPORTANCE_HIGH
                ).apply {
                    description = "Alerts for new chat messages, donation offers, and center updates."
                    enableVibration(true)
                    vibrationPattern = longArrayOf(0, 220, 120, 220)
                    setSound(soundUri, audioAttrs)
                    setShowBadge(true)
                }
                manager.createNotificationChannel(channel)
            }
        }
    }

    fun showStackedChatNotification(
        context: Context,
        conversationId: Int,
        title: String,
        senderName: String,
        body: String,
        apiBaseUrl: String?,
        apiKey: String?,
        authToken: String?,
        isSelfReply: Boolean = false
    ) {
        ensureChannel(context)
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val notifId = notifIdForConversation(conversationId)
        val messages = appendMessage(conversationId, if (isSelfReply) "You" else senderName, body, isSelf = isSelfReply)

        val launchIntent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val launchFlags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        } else {
            PendingIntent.FLAG_UPDATE_CURRENT
        }
        val contentIntent = PendingIntent.getActivity(context, notifId, launchIntent, launchFlags)

        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(context, NOTIF_CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(context)
                .setPriority(Notification.PRIORITY_HIGH)
                .setDefaults(Notification.DEFAULT_ALL)
        }

        val largeIcon = BitmapFactory.decodeResource(context.resources, R.mipmap.ic_launcher)

        builder
            .setSmallIcon(R.drawable.ic_stat_givepoint)
            .setColor(0xFF168A56.toInt())
            .setLargeIcon(largeIcon)
            .setContentTitle(title)
            .setContentText(body)
            .setContentIntent(contentIntent)
            .setAutoCancel(true)
            .setOnlyAlertOnce(isSelfReply)
            .setWhen(System.currentTimeMillis())
            .setShowWhen(true)

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            val me = Person.Builder().setName("You").build()
            val style = Notification.MessagingStyle(me).setConversationTitle(title)
            for (msg in messages) {
                val author = if (msg.isSelf) me else Person.Builder().setName(msg.sender).build()
                style.addMessage(msg.text, msg.timestampMs, author)
            }
            builder.setStyle(style)
        } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            @Suppress("DEPRECATION")
            val style = Notification.MessagingStyle("You").setConversationTitle(title)
            for (msg in messages) {
                @Suppress("DEPRECATION")
                style.addMessage(msg.text, msg.timestampMs, if (msg.isSelf) null else msg.sender)
            }
            builder.setStyle(style)
        } else {
            val combined = messages.joinToString("\n") { "${it.sender}: ${it.text}" }
            builder.setStyle(Notification.BigTextStyle().bigText(combined))
        }

        // Direct Inline Reply action (Android 7+) when we have an authenticated token
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N &&
            !apiBaseUrl.isNullOrBlank() &&
            !authToken.isNullOrBlank()
        ) {
            val remoteInput = RemoteInput.Builder(KEY_REPLY_TEXT)
                .setLabel("Reply to $senderName...")
                .build()

            val replyIntent = Intent(context, NotificationReplyReceiver::class.java).apply {
                action = ACTION_INLINE_REPLY
                putExtra("conversationId", conversationId)
                putExtra("title", title)
                putExtra("senderName", senderName)
                putExtra("apiBaseUrl", apiBaseUrl)
                putExtra("apiKey", apiKey ?: "")
                putExtra("authToken", authToken)
            }

            // RemoteInput requires FLAG_MUTABLE on Android 12+ so the OS can attach the reply Bundle
            val replyFlags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_MUTABLE
            } else {
                PendingIntent.FLAG_UPDATE_CURRENT
            }
            val replyPendingIntent = PendingIntent.getBroadcast(
                context,
                notifId + 50000,
                replyIntent,
                replyFlags
            )

            @Suppress("DEPRECATION")
            val replyAction = Notification.Action.Builder(
                android.R.drawable.ic_menu_send,
                "Reply",
                replyPendingIntent
            ).addRemoteInput(remoteInput).build()

            builder.addAction(replyAction)
        }

        manager.notify(notifId, builder.build())
    }
}

class NotificationReplyReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != ChatNotificationStore.ACTION_INLINE_REPLY) return

        val remoteResults = RemoteInput.getResultsFromIntent(intent) ?: return
        val replyText = remoteResults.getCharSequence(ChatNotificationStore.KEY_REPLY_TEXT)?.toString()?.trim()
        if (replyText.isNullOrEmpty()) return

        val conversationId = intent.getIntExtra("conversationId", -1)
        val title = intent.getStringExtra("title") ?: "GivePoint"
        val senderName = intent.getStringExtra("senderName") ?: "Chat"
        val apiBaseUrl = intent.getStringExtra("apiBaseUrl") ?: ""
        val apiKey = intent.getStringExtra("apiKey") ?: ""
        val authToken = intent.getStringExtra("authToken") ?: ""
        if (conversationId <= 0 || apiBaseUrl.isBlank() || authToken.isBlank()) return

        val pendingResult = goAsync()
        Thread {
            try {
                val endpoint = "${apiBaseUrl.trimEnd('/')}/conversations/$conversationId/messages"
                val conn = (URL(endpoint).openConnection() as HttpURLConnection).apply {
                    requestMethod = "POST"
                    connectTimeout = 10000
                    readTimeout = 12000
                    doOutput = true
                    setRequestProperty("Content-Type", "application/json")
                    setRequestProperty("Accept", "application/json")
                    setRequestProperty("Authorization", "Bearer $authToken")
                    if (apiKey.isNotBlank()) {
                        setRequestProperty("apikey", apiKey)
                    }
                }
                val payload = JSONObject().put("body", replyText).toString()
                OutputStreamWriter(conn.outputStream, Charsets.UTF_8).use { writer ->
                    writer.write(payload)
                    writer.flush()
                }
                val code = conn.responseCode
                conn.disconnect()

                if (code in 200..299) {
                    ChatNotificationStore.showStackedChatNotification(
                        context = context,
                        conversationId = conversationId,
                        title = title,
                        senderName = senderName,
                        body = replyText,
                        apiBaseUrl = apiBaseUrl,
                        apiKey = apiKey,
                        authToken = authToken,
                        isSelfReply = true
                    )
                } else {
                    ChatNotificationStore.showStackedChatNotification(
                        context = context,
                        conversationId = conversationId,
                        title = title,
                        senderName = senderName,
                        body = "Could not send reply — tap to open GivePoint.",
                        apiBaseUrl = apiBaseUrl,
                        apiKey = apiKey,
                        authToken = authToken,
                        isSelfReply = true
                    )
                }
            } catch (_: Exception) {
                ChatNotificationStore.showStackedChatNotification(
                    context = context,
                    conversationId = conversationId,
                    title = title,
                    senderName = senderName,
                    body = "Offline — tap to retry reply in GivePoint.",
                    apiBaseUrl = apiBaseUrl,
                    apiKey = apiKey,
                    authToken = authToken,
                    isSelfReply = true
                )
            } finally {
                pendingResult.finish()
            }
        }.start()
    }
}
