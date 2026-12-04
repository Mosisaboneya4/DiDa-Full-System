package com.dida.driver_phone

import android.Manifest
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Intent
import android.content.pm.PackageManager
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder
import android.os.PowerManager

/**
 * Keeps the driver process alive while the driver is online so fare results
 * can still be announced when the app is in the background.
 */
class DriverKeepAliveService : Service() {
    companion object {
        const val CHANNEL_ID = "dida_driver_online"
        const val NOTIFICATION_ID = 4102
        const val ACTION_STOP = "com.dida.driver_phone.STOP_KEEPALIVE"
        const val EXTRA_SHARE_LOCATION = "com.dida.driver_phone.EXTRA_SHARE_LOCATION"
    }

    private var wakeLock: PowerManager.WakeLock? = null

    override fun onCreate() {
        super.onCreate()
        createChannel()

        val powerManager = getSystemService(POWER_SERVICE) as PowerManager
        wakeLock = powerManager.newWakeLock(
            PowerManager.PARTIAL_WAKE_LOCK,
            "DiDaDriver::Online"
        ).apply {
            setReferenceCounted(false)
            acquire()
        }
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == ACTION_STOP) {
            stopSelf()
            return START_NOT_STICKY
        }

        // Default to sharing location when the system restarts the service,
        // but only if the driver has actually granted a location permission.
        val shareLocation = (intent?.getBooleanExtra(EXTRA_SHARE_LOCATION, true) ?: true) &&
            hasLocationPermission()
        startForegroundCompat(shareLocation)
        return START_STICKY
    }

    private fun hasLocationPermission(): Boolean {
        return checkSelfPermission(Manifest.permission.ACCESS_FINE_LOCATION) ==
            PackageManager.PERMISSION_GRANTED ||
            checkSelfPermission(Manifest.permission.ACCESS_COARSE_LOCATION) ==
            PackageManager.PERMISSION_GRANTED
    }

    private fun startForegroundCompat(shareLocation: Boolean) {
        val notification = buildNotification(shareLocation)
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) {
            startForeground(NOTIFICATION_ID, notification)
            return
        }

        val connectedType = ServiceInfo.FOREGROUND_SERVICE_TYPE_CONNECTED_DEVICE
        if (shareLocation) {
            try {
                startForeground(
                    NOTIFICATION_ID,
                    notification,
                    connectedType or ServiceInfo.FOREGROUND_SERVICE_TYPE_LOCATION
                )
                return
            } catch (_: Exception) {
                // Fall back to the keep-alive type if location type is denied.
            }
        }
        startForeground(NOTIFICATION_ID, notification, connectedType)
    }

    private fun buildNotification(shareLocation: Boolean): Notification {
        val openIntent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val pendingIntent = PendingIntent.getActivity(
            this,
            0,
            openIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, CHANNEL_ID)
        } else {
            Notification.Builder(this).setPriority(Notification.PRIORITY_LOW)
        }

        return builder
            .setContentTitle("DiDa Driver is online")
            .setContentText(
                if (shareLocation) {
                    "Ready for fares. Sharing your live location."
                } else {
                    "Ready for fares. Tap to return to DiDa."
                }
            )
            .setSmallIcon(R.drawable.ic_stat_dida)
            .setColor(0xFFC8F31D.toInt())
            .setContentIntent(pendingIntent)
            .setOngoing(true)
            .setShowWhen(false)
            .setCategory(Notification.CATEGORY_SERVICE)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .build()
    }

    private fun createChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "Driver online",
                NotificationManager.IMPORTANCE_LOW
            ).apply {
                description = "Keeps DiDa Driver ready for fare payments in the background."
                setShowBadge(false)
            }
            getSystemService(NotificationManager::class.java)
                .createNotificationChannel(channel)
        }
    }

    override fun onDestroy() {
        wakeLock?.let { lock ->
            if (lock.isHeld) lock.release()
        }
        wakeLock = null
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null
}
