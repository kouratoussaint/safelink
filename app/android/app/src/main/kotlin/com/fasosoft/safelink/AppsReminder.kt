package com.fasosoft.safelink

import android.Manifest
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.work.ExistingPeriodicWorkPolicy
import androidx.work.PeriodicWorkRequestBuilder
import androidx.work.WorkManager
import androidx.work.Worker
import androidx.work.WorkerParameters
import java.util.concurrent.TimeUnit

/**
 * Rappel mensuel « Vérifier mes applis », au choix de l'utilisateur et
 * désactivé par défaut. Une fois par mois, une notification invite à
 * relancer la vérification ; la toucher ouvre « Mes applis ». Rien n'est
 * lu ni envoyé en arrière-plan : c'est un simple rappel.
 */
object AppsReminder {
    private const val WORK = "rappel-mes-applis"
    const val CHANNEL = "rappels"
    const val NOTIFICATION_ID = 124

    /** Extra de l'intention qui ouvre « Mes applis ». */
    const val EXTRA_OPEN_APPS = "com.fasosoft.safelink.OUVRIR_MES_APPLIS"

    private const val PERIOD_DAYS = 30L

    /**
     * Programme le rappel, tous les 30 jours, le premier dans 30 jours ; un
     * rappel déjà programmé est gardé tel quel.
     */
    fun schedule(context: Context) {
        val request = PeriodicWorkRequestBuilder<AppsReminderWorker>(PERIOD_DAYS, TimeUnit.DAYS)
            .setInitialDelay(PERIOD_DAYS, TimeUnit.DAYS)
            .build()
        WorkManager.getInstance(context)
            .enqueueUniquePeriodicWork(WORK, ExistingPeriodicWorkPolicy.KEEP, request)
    }

    /** Arrête le rappel. */
    fun cancel(context: Context) {
        WorkManager.getInstance(context).cancelUniqueWork(WORK)
    }

    private fun canNotify(context: Context): Boolean =
        Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU ||
            context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) ==
            PackageManager.PERMISSION_GRANTED

    /** Montre le rappel ; `false` si Android ne permet pas de notifier. */
    fun notify(context: Context): Boolean {
        if (!canNotify(context)) return false
        val manager = context.getSystemService(NotificationManager::class.java)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            manager.createNotificationChannel(
                NotificationChannel(
                    CHANNEL,
                    context.getString(R.string.reminder_channel),
                    NotificationManager.IMPORTANCE_DEFAULT,
                ),
            )
        }
        val open = PendingIntent.getActivity(
            context,
            NOTIFICATION_ID,
            Intent(context, MainActivity::class.java)
                .putExtra(EXTRA_OPEN_APPS, true)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        val notification = NotificationCompat.Builder(context, CHANNEL)
            .setSmallIcon(R.drawable.ic_tile)
            .setContentTitle(context.getString(R.string.reminder_title))
            .setContentText(context.getString(R.string.reminder_text))
            .setStyle(NotificationCompat.BigTextStyle().bigText(context.getString(R.string.reminder_text)))
            .setContentIntent(open)
            .setAutoCancel(true)
            .build()
        return try {
            NotificationManagerCompat.from(context).notify(NOTIFICATION_ID, notification)
            true
        } catch (e: SecurityException) {
            false
        }
    }
}

/** Travail mensuel : montre le rappel. */
class AppsReminderWorker(context: Context, params: WorkerParameters) : Worker(context, params) {
    override fun doWork(): Result {
        AppsReminder.notify(applicationContext)
        return Result.success()
    }
}
