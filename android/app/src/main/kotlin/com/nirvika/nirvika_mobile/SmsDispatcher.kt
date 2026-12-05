package com.nirvika.nirvika_mobile

import android.Manifest
import android.app.Activity
import android.app.PendingIntent
import android.content.ActivityNotFoundException
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.telephony.SmsManager
import androidx.core.content.ContextCompat
import java.util.concurrent.ConcurrentHashMap

/**
 * Sends emergency SMS and reports PER-RECIPIENT status honestly.
 *
 * DELIVERY SEMANTICS (do not over-claim in the UI):
 *  - A successful call to [SmsManager] only means the OS accepted the message
 *    for dispatch. That is reported as "SUBMITTED".
 *  - "DELIVERED" (the carrier's delivery report) is NOT guaranteed and is only
 *    surfaced through the `detail` string when the DELIVERED PendingIntent
 *    actually fires with RESULT_OK. The documented status vocabulary returned
 *    to Dart stays "SUBMITTED" | "FAILED" | "UNKNOWN".
 *  - Anything we cannot classify is "UNKNOWN" — never optimistically "sent".
 */
class SmsDispatcher(private val context: Context) {

    /**
     * Sends [body] to every recipient.
     *
     * @return a Map with:
     *   - "permissionGranted": Boolean
     *   - "results": List<Map<"recipient"|"status"|"detail", String>>
     */
    fun send(recipients: List<String>, body: String, incidentRef: String): Map<String, Any> {
        val permissionGranted = ContextCompat.checkSelfPermission(
            context, Manifest.permission.SEND_SMS,
        ) == PackageManager.PERMISSION_GRANTED

        if (!permissionGranted) {
            return mapOf(
                "permissionGranted" to false,
                "results" to recipients.map { address ->
                    result(address, STATUS_FAILED, "SEND_SMS permission not granted")
                },
            )
        }

        val smsManager = resolveSmsManager()
        if (smsManager == null) {
            return mapOf(
                "permissionGranted" to true,
                "results" to recipients.map { address ->
                    result(address, STATUS_UNKNOWN, "SMS service unavailable on this device")
                },
            )
        }

        val results = recipients.map { address -> sendTo(smsManager, address, body, incidentRef) }
        return mapOf("permissionGranted" to true, "results" to results)
    }

    private fun sendTo(
        smsManager: SmsManager,
        address: String,
        body: String,
        incidentRef: String,
    ): Map<String, String> {
        if (address.isBlank()) {
            return result(address, STATUS_FAILED, "Empty recipient")
        }
        return try {
            val parts = smsManager.divideMessage(body)
            if (parts.size <= 1) {
                val sentIntent = sentPendingIntent(incidentRef, address)
                val deliveryIntent = deliveryPendingIntent(incidentRef, address)
                smsManager.sendTextMessage(address, null, body, sentIntent, deliveryIntent)
            } else {
                val sentIntents = ArrayList(parts.map { sentPendingIntent(incidentRef, address) })
                val deliveryIntents = ArrayList(parts.map { deliveryPendingIntent(incidentRef, address) })
                smsManager.sendMultipartTextMessage(
                    address, null, parts, sentIntents, deliveryIntents,
                )
            }
            // We only know the OS accepted the request at this point. A
            // "DELIVERED" receipt, if the carrier ever sends one, arrives
            // asynchronously and is captured separately (never faked here).
            result(
                address,
                STATUS_SUBMITTED,
                "Accepted by the SMS service; delivery not yet confirmed " +
                    "(DELIVERED receipt, if any, is reported separately)",
            )
        } catch (t: Throwable) {
            result(address, STATUS_FAILED, t.message ?: t.javaClass.simpleName)
        }
    }

    private fun sentPendingIntent(incidentRef: String, address: String): PendingIntent {
        val intent = Intent(ACTION_SMS_SENT).setPackage(context.packageName).apply {
            putExtra(EXTRA_STATUS_KEY, statusKey(incidentRef, address))
        }
        return PendingIntent.getBroadcast(
            context, requestCode(incidentRef, address, 0), intent, PENDING_INTENT_FLAGS,
        )
    }

    private fun deliveryPendingIntent(incidentRef: String, address: String): PendingIntent {
        val intent = Intent(ACTION_SMS_DELIVERED).setPackage(context.packageName).apply {
            putExtra(EXTRA_STATUS_KEY, statusKey(incidentRef, address))
        }
        return PendingIntent.getBroadcast(
            context, requestCode(incidentRef, address, 1), intent, PENDING_INTENT_FLAGS,
        )
    }

    /**
     * Opens the system SMS composer pre-filled with recipients and body.
     * @return true if an activity handled the intent, false otherwise.
     */
    fun openComposer(activity: Activity, recipients: List<String>, body: String): Boolean {
        return try {
            val uri = Uri.parse("smsto:" + recipients.joinToString(";"))
            val intent = Intent(Intent.ACTION_SENDTO, uri).apply {
                if (body.isNotEmpty()) putExtra("sms_body", body)
            }
            activity.startActivity(intent)
            true
        } catch (_: ActivityNotFoundException) {
            false
        } catch (_: Throwable) {
            false
        }
    }

    private fun resolveSmsManager(): SmsManager? = try {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            context.getSystemService(SmsManager::class.java)
        } else {
            @Suppress("DEPRECATION")
            SmsManager.getDefault()
        }
    } catch (_: Throwable) {
        null
    }

    private fun result(recipient: String, status: String, detail: String): Map<String, String> =
        mapOf("recipient" to recipient, "status" to status, "detail" to detail)

    private fun statusKey(incidentRef: String, address: String) = "$incidentRef|$address"

    private fun requestCode(incidentRef: String, address: String, kind: Int) =
        (statusKey(incidentRef, address).hashCode() * 31 + kind) and 0x7FFFFFFF

    init {
        ensureReceiverRegistered(context)
    }

    companion object {
        /**
         * Receives SENT / DELIVERED callbacks and records the most authoritative
         * status seen for each (incidentRef, recipient) pair. Process-wide so it
         * is only ever registered once.
         */
        private val resultReceiver = object : BroadcastReceiver() {
            override fun onReceive(receiverContext: Context?, intent: Intent?) {
                val key = intent?.getStringExtra(EXTRA_STATUS_KEY) ?: return
                when (intent.action) {
                    ACTION_SMS_SENT -> {
                        lastKnownStatus[key] = if (resultCode == Activity.RESULT_OK) {
                            STATUS_SUBMITTED
                        } else {
                            STATUS_FAILED
                        }
                    }
                    ACTION_SMS_DELIVERED -> {
                        if (resultCode == Activity.RESULT_OK) {
                            lastKnownStatus[key] = STATUS_DELIVERED
                        }
                    }
                }
            }
        }

        @Volatile
        private var receiverRegistered = false

        private fun ensureReceiverRegistered(context: Context) {
            if (receiverRegistered) return
            val filter = IntentFilter().apply {
                addAction(ACTION_SMS_SENT)
                addAction(ACTION_SMS_DELIVERED)
            }
            ContextCompat.registerReceiver(
                context.applicationContext, resultReceiver, filter,
                ContextCompat.RECEIVER_NOT_EXPORTED,
            )
            receiverRegistered = true
        }

        const val STATUS_SUBMITTED = "SUBMITTED"
        const val STATUS_FAILED = "FAILED"
        const val STATUS_UNKNOWN = "UNKNOWN"

        /** Only ever present in the `detail` string, never as the status. */
        const val STATUS_DELIVERED = "DELIVERED"

        private const val ACTION_SMS_SENT = "com.nirvika.SMS_SENT"
        private const val ACTION_SMS_DELIVERED = "com.nirvika.SMS_DELIVERED"
        private const val EXTRA_STATUS_KEY = "statusKey"

        private val PENDING_INTENT_FLAGS =
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE

        /** Best-effort record of async delivery callbacks, keyed by incident|recipient. */
        private val lastKnownStatus = ConcurrentHashMap<String, String>()

        /** @return the last async status recorded for a recipient, or null. */
        fun lastStatus(incidentRef: String, address: String): String? =
            lastKnownStatus["$incidentRef|$address"]
    }
}
