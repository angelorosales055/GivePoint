package com.example.givepoint

import android.Manifest
import android.app.Notification
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.BitmapFactory
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        private const val NOTIF_CHANNEL_METHOD = "com.givepoint.app/local_notifications"
        private const val DEEP_LINK_CHANNEL = "com.givepoint.app/deep_links"
        private const val PERMISSION_REQ_CODE = 4021
    }

    private var deepLinkChannel: MethodChannel? = null
    private var pendingInitialLink: String? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        ChatNotificationStore.ensureChannel(this)

        val initialData = intent?.dataString
        if (initialData != null && initialData.startsWith("givepoint://")) {
            pendingInitialLink = initialData
        }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, NOTIF_CHANNEL_METHOD)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "requestPermission" -> {
                        ChatNotificationStore.ensureChannel(this)
                        val granted = requestNotificationPermissionIfNeeded()
                        result.success(granted)
                    }
                    "show" -> {
                        val id = call.argument<Int>("id") ?: (System.currentTimeMillis() % 100000).toInt()
                        val title = call.argument<String>("title") ?: "GivePoint"
                        val body = call.argument<String>("body") ?: ""
                        val conversationId = call.argument<Int>("conversationId")
                        val senderName = call.argument<String>("senderName") ?: title
                        val apiBaseUrl = call.argument<String>("apiBaseUrl")
                        val apiKey = call.argument<String>("apiKey")
                        val authToken = call.argument<String>("authToken")
                        showLocalNotification(
                            id = id,
                            title = title,
                            body = body,
                            conversationId = conversationId,
                            senderName = senderName,
                            apiBaseUrl = apiBaseUrl,
                            apiKey = apiKey,
                            authToken = authToken
                        )
                        result.success(true)
                    }
                    "clearConversation" -> {
                        val conversationId = call.argument<Int>("conversationId")
                        if (conversationId != null && conversationId > 0) {
                            ChatNotificationStore.clearConversation(this, conversationId)
                        }
                        result.success(true)
                    }
                    "clearAll" -> {
                        ChatNotificationStore.clearAll(this)
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }

        deepLinkChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, DEEP_LINK_CHANNEL).apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "getInitialLink" -> {
                        val link = pendingInitialLink
                        pendingInitialLink = null
                        result.success(link)
                    }
                    else -> result.notImplemented()
                }
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val data = intent.dataString
        if (data != null && data.startsWith("givepoint://")) {
            if (deepLinkChannel != null) {
                deepLinkChannel?.invokeMethod("onLink", data)
            } else {
                pendingInitialLink = data
            }
        }
    }

    private fun requestNotificationPermissionIfNeeded(): Boolean {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            val status = checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS)
            if (status != PackageManager.PERMISSION_GRANTED) {
                requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), PERMISSION_REQ_CODE)
                return false
            }
        }
        return true
    }

    private fun showLocalNotification(
        id: Int,
        title: String,
        body: String,
        conversationId: Int?,
        senderName: String,
        apiBaseUrl: String?,
        apiKey: String?,
        authToken: String?
    ) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            if (checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) {
                return
            }
        }

        if (conversationId != null && conversationId > 0) {
            ChatNotificationStore.showStackedChatNotification(
                context = this,
                conversationId = conversationId,
                title = title,
                senderName = senderName,
                body = body,
                apiBaseUrl = apiBaseUrl,
                apiKey = apiKey,
                authToken = authToken,
                isSelfReply = false
            )
            return
        }

        ChatNotificationStore.ensureChannel(this)
        val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

        val launchIntent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        } else {
            PendingIntent.FLAG_UPDATE_CURRENT
        }
        val pendingIntent = PendingIntent.getActivity(this, id, launchIntent, flags)

        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, ChatNotificationStore.NOTIF_CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
                .setPriority(Notification.PRIORITY_HIGH)
                .setDefaults(Notification.DEFAULT_ALL)
        }

        val largeIcon = BitmapFactory.decodeResource(resources, R.mipmap.ic_launcher)

        val notification = builder
            .setSmallIcon(R.drawable.ic_stat_givepoint)
            .setColor(0xFF168A56.toInt())
            .setLargeIcon(largeIcon)
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(Notification.BigTextStyle().bigText(body))
            .setContentIntent(pendingIntent)
            .setAutoCancel(true)
            .setWhen(System.currentTimeMillis())
            .setShowWhen(true)
            .build()

        manager.notify(id, notification)
    }
}
