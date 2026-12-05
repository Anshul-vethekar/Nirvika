package com.nirvika.nirvika_mobile

import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.location.LocationManager
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.os.BatteryManager
import android.os.Build
import android.os.PowerManager
import androidx.core.app.NotificationManagerCompat

/**
 * Read-only snapshots of device state used by the Dart layer to render honest
 * status such as battery level, charging state, connectivity, whether location
 * is enabled, and whether the OS is allowed to kill the app aggressively.
 *
 * Every value is best-effort: when a system service is unavailable we return a
 * clearly-invalid sentinel (-1 / "NONE" / false) rather than guessing.
 */
object DeviceStatusProvider {

    /** @return battery percentage in [0, 100], or -1 if unknown. */
    fun getBatteryLevel(context: Context): Int {
        val manager = context.getSystemService(Context.BATTERY_SERVICE) as? BatteryManager
            ?: return -1
        val level = manager.getIntProperty(BatteryManager.BATTERY_PROPERTY_CAPACITY)
        return if (level in 0..100) level else -1
    }

    /** @return true when the battery is charging or full. */
    fun isCharging(context: Context): Boolean {
        val intent = batteryIntent(context) ?: return false
        val status = intent.getIntExtra(BatteryManager.EXTRA_STATUS, -1)
        return status == BatteryManager.BATTERY_STATUS_CHARGING ||
            status == BatteryManager.BATTERY_STATUS_FULL
    }

    /** @return "NONE" | "WIFI" | "CELLULAR" | "OTHER". */
    fun getNetworkType(context: Context): String {
        val manager = context.getSystemService(Context.CONNECTIVITY_SERVICE) as? ConnectivityManager
            ?: return "NONE"
        val network = manager.activeNetwork ?: return "NONE"
        val capabilities = manager.getNetworkCapabilities(network) ?: return "NONE"
        return when {
            capabilities.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) -> "WIFI"
            capabilities.hasTransport(NetworkCapabilities.TRANSPORT_CELLULAR) -> "CELLULAR"
            capabilities.hasTransport(NetworkCapabilities.TRANSPORT_ETHERNET) -> "OTHER"
            capabilities.hasTransport(NetworkCapabilities.TRANSPORT_VPN) -> "OTHER"
            else -> "OTHER"
        }
    }

    /** @return true when the system location service is enabled. */
    fun isLocationEnabled(context: Context): Boolean {
        val manager = context.getSystemService(Context.LOCATION_SERVICE) as? LocationManager
            ?: return false
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            manager.isLocationEnabled
        } else {
            @Suppress("DEPRECATION")
            manager.isProviderEnabled(LocationManager.GPS_PROVIDER)
        }
    }

    /**
     * @return true when the app is EXEMPT from battery optimizations
     *         (i.e. it may run in the background). False otherwise.
     */
    fun isIgnoringBatteryOptimizations(context: Context): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return true
        val manager = context.getSystemService(Context.POWER_SERVICE) as? PowerManager
            ?: return true
        return manager.isIgnoringBatteryOptimizations(context.packageName)
    }

    /** @return true when notifications are enabled for the app. */
    fun areNotificationsEnabled(context: Context): Boolean =
        try {
            NotificationManagerCompat.from(context).areNotificationsEnabled()
        } catch (_: Throwable) {
            false
        }

    /** Convenience bundle used by the `getDeviceStatus` channel method. */
    fun getStatus(context: Context): Map<String, Any> = mapOf(
        "batteryLevel" to getBatteryLevel(context),
        "charging" to isCharging(context),
        "networkType" to getNetworkType(context),
        "locationEnabled" to isLocationEnabled(context),
    )

    private fun batteryIntent(context: Context): Intent? =
        context.registerReceiver(null, IntentFilter(Intent.ACTION_BATTERY_CHANGED))
}
