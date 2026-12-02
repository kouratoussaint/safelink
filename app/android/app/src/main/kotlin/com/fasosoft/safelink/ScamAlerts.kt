package com.fasosoft.safelink

import android.Manifest
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.util.Base64
import android.util.Log
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.work.Constraints
import androidx.work.ExistingPeriodicWorkPolicy
import androidx.work.ExistingWorkPolicy
import androidx.work.NetworkType
import androidx.work.OneTimeWorkRequestBuilder
import androidx.work.PeriodicWorkRequestBuilder
import androidx.work.WorkManager
import androidx.work.Worker
import androidx.work.WorkerParameters
import com.google.crypto.tink.subtle.Ed25519Verify
import org.json.JSONObject
import java.io.ByteArrayOutputStream
import java.net.HttpURLConnection
import java.net.URL
import java.security.GeneralSecurityException
import java.text.ParseException
import java.text.SimpleDateFormat
import java.util.Locale
import java.util.TimeZone
import java.util.concurrent.TimeUnit

/**
 * Notifications des nouvelles « Arnaques du moment » (issue #79), au choix
 * de l'utilisateur et désactivées par défaut.
 *
 * Une fois par jour, avec une connexion, [ScamAlertWorker] télécharge le
 * fichier de données publié par le projet (ADR 0019), vérifie sa signature
 * Ed25519 avec la clé publique transmise par l'appli, et prévient s'il
 * contient une arnaque que l'utilisateur n'a pas encore vue. Rien n'est
 * envoyé : c'est un simple téléchargement d'un fichier public.
 */
object ScamAlerts {
    private const val PREFS = "safelink_arnaques"
    private const val KEY_ENABLED = "enabled"
    private const val KEY_PUBLIC_KEY = "public_key"
    private const val KEY_URL = "url"
    private const val KEY_SEEN = "seen"
    private const val WORK = "arnaques-du-moment"
    private const val WORK_NOW = "arnaques-du-moment-maintenant"
    const val CHANNEL = "arnaques"
    const val NOTIFICATION_ID = 79

    /** Étiquette du journal : résultats seulement, jamais d'adresse. */
    const val TAG = "SafeLinkArnaques"

    /** Sites que le téléchargement peut suivre. */
    val HOSTS = setOf(
        "github.com",
        "release-assets.githubusercontent.com",
        "objects.githubusercontent.com",
    )

    /** Au-delà, le fichier est trop ancien pour parler « du moment ». */
    private const val MAX_AGE_DAYS = 120L
    private const val MAX_BYTES = 2 * 1024 * 1024

    private fun prefs(context: Context) =
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    /**
     * Active la vérification quotidienne. [seen] : arnaques déjà connues de
     * l'utilisateur, ajoutées à celles déjà notifiées, jamais notifiées.
     * [runNow] : vérifie aussi tout de suite (tests sur émulateur).
     */
    fun schedule(
        context: Context,
        publicKey: String,
        url: String,
        seen: List<String>,
        runNow: Boolean,
    ) {
        require(url.startsWith("https://")) { "adresse non HTTPS" }
        val store = prefs(context)
        val known = store.getStringSet(KEY_SEEN, emptySet()).orEmpty() + seen
        store.edit()
            .putBoolean(KEY_ENABLED, true)
            .putString(KEY_PUBLIC_KEY, publicKey)
            .putString(KEY_URL, url)
            .putStringSet(KEY_SEEN, known)
            .apply()
        val constraints = Constraints.Builder()
            .setRequiredNetworkType(NetworkType.CONNECTED)
            .build()
        val work = WorkManager.getInstance(context)
        work.enqueueUniquePeriodicWork(
            WORK,
            ExistingPeriodicWorkPolicy.UPDATE,
            PeriodicWorkRequestBuilder<ScamAlertWorker>(1, TimeUnit.DAYS)
                .setConstraints(constraints)
                .build(),
        )
        if (runNow) {
            work.enqueueUniqueWork(
                WORK_NOW,
                ExistingWorkPolicy.REPLACE,
                OneTimeWorkRequestBuilder<ScamAlertWorker>()
                    .setConstraints(constraints)
                    .build(),
            )
        }
    }

    /** Arrête la vérification. */
    fun cancel(context: Context) {
        prefs(context).edit().putBoolean(KEY_ENABLED, false).apply()
        val work = WorkManager.getInstance(context)
        work.cancelUniqueWork(WORK)
        work.cancelUniqueWork(WORK_NOW)
    }

    /** Arnaques vues dans l'appli : elles ne seront pas notifiées. */
    fun markSeen(context: Context, ids: List<String>) {
        val store = prefs(context)
        val seen = store.getStringSet(KEY_SEEN, emptySet()).orEmpty() + ids
        store.edit().putStringSet(KEY_SEEN, seen).apply()
    }

    /** Fait le travail ; `true` si tout s'est déroulé normalement. */
    fun check(context: Context): Boolean {
        val store = prefs(context)
        if (!store.getBoolean(KEY_ENABLED, false)) return log("désactivées")
        if (!canNotify(context)) return log("notifications non autorisées")
        val key = Base64.decode(store.getString(KEY_PUBLIC_KEY, "") ?: "", Base64.DEFAULT)
        val url = store.getString(KEY_URL, null) ?: return log("adresse absente")
        if (key.size != 32) return log("clé publique invalide")
        val envelope = download(url) ?: return log("fichier non reçu", ok = false)
        val alerts = open(envelope, key) ?: return log("signature ou contenu refusés")
        val seen = store.getStringSet(KEY_SEEN, emptySet()).orEmpty()
        val fresh = alerts.filter { it.first !in seen }
        if (fresh.isNotEmpty()) notify(context, fresh)
        store.edit().putStringSet(KEY_SEEN, seen + alerts.map { it.first }).apply()
        return log("${alerts.size} arnaque(s), ${fresh.size} nouvelle(s)")
    }

    private fun log(outcome: String, ok: Boolean = true): Boolean {
        Log.i(TAG, "vérification : $outcome")
        return ok
    }

    private fun canNotify(context: Context): Boolean =
        (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU ||
            context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) ==
            PackageManager.PERMISSION_GRANTED) &&
            NotificationManagerCompat.from(context).areNotificationsEnabled()

    /** Fichier publié, en suivant seulement les redirections de GitHub. */
    private fun download(start: String): ByteArray? {
        var url = URL(start)
        repeat(4) {
            if (url.protocol != "https" || url.host !in HOSTS) return null
            val connection = url.openConnection() as HttpURLConnection
            try {
                connection.instanceFollowRedirects = false
                connection.connectTimeout = 20_000
                connection.readTimeout = 20_000
                connection.setRequestProperty("User-Agent", "SafeLink")
                when (val code = connection.responseCode) {
                    200 -> return connection.inputStream.use { input ->
                        val out = ByteArrayOutputStream()
                        val buffer = ByteArray(16 * 1024)
                        while (true) {
                            val read = input.read(buffer)
                            if (read < 0) break
                            out.write(buffer, 0, read)
                            if (out.size() > MAX_BYTES) return null
                        }
                        out.toByteArray()
                    }
                    301, 302, 303, 307, 308 -> {
                        val location = connection.getHeaderField("Location") ?: return null
                        url = URL(url, location)
                    }
                    else -> {
                        Log.i(TAG, "réponse HTTP $code")
                        return null
                    }
                }
            } finally {
                connection.disconnect()
            }
        }
        return null
    }

    /**
     * Arnaques du fichier (identifiant, titre), ou `null` si la signature ne
     * correspond pas à [key], si le contenu est illisible ou trop ancien.
     */
    internal fun open(envelope: ByteArray, key: ByteArray): List<Pair<String, String>>? =
        try {
            val doc = JSONObject(String(envelope, Charsets.UTF_8))
            if (doc.getInt("format") != 1) throw IllegalArgumentException("format")
            val payload = Base64.decode(doc.getString("payload"), Base64.DEFAULT)
            val signature = Base64.decode(doc.getString("signature"), Base64.DEFAULT)
            Ed25519Verify(key).verify(signature, payload)
            val content = JSONObject(String(payload, Charsets.UTF_8))
            // Format écrit par tools/build_data_bundle.py (UTC).
            val format = SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss'Z'", Locale.ROOT)
                .apply { timeZone = TimeZone.getTimeZone("UTC") }
            val published = format.parse(content.getString("published_at"))
                ?: throw IllegalArgumentException("date")
            val age = System.currentTimeMillis() - published.time
            if (age > TimeUnit.DAYS.toMillis(MAX_AGE_DAYS)) {
                emptyList()
            } else {
                val scams = content.optJSONArray("scams")
                (0 until (scams?.length() ?: 0)).map { i ->
                    val scam = scams!!.getJSONObject(i)
                    scam.getString("id") to scam.getString("title")
                }
            }
        } catch (e: GeneralSecurityException) {
            null
        } catch (e: org.json.JSONException) {
            null
        } catch (e: IllegalArgumentException) {
            null
        } catch (e: ParseException) {
            null
        }

    private fun notify(context: Context, fresh: List<Pair<String, String>>) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            context.getSystemService(NotificationManager::class.java)
                .createNotificationChannel(
                    NotificationChannel(
                        CHANNEL,
                        context.getString(R.string.scam_channel),
                        NotificationManager.IMPORTANCE_DEFAULT,
                    ),
                )
        }
        val open = PendingIntent.getActivity(
            context,
            NOTIFICATION_ID,
            Intent(context, MainActivity::class.java)
                .setAction(Intent.ACTION_MAIN)
                .addCategory(Intent.CATEGORY_LAUNCHER)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        val title = if (fresh.size == 1) {
            context.getString(R.string.scam_notification_title)
        } else {
            context.getString(R.string.scam_notification_title_many, fresh.size)
        }
        val notification = NotificationCompat.Builder(context, CHANNEL)
            .setSmallIcon(R.drawable.ic_tile)
            .setContentTitle(title)
            .setContentText(fresh.first().second)
            .setStyle(
                NotificationCompat.BigTextStyle()
                    .bigText(fresh.joinToString("\n") { it.second }),
            )
            .setContentIntent(open)
            .setAutoCancel(true)
            .build()
        try {
            NotificationManagerCompat.from(context).notify(NOTIFICATION_ID, notification)
        } catch (e: SecurityException) {
            // Permission retirée entre-temps : rien à montrer.
        }
    }
}

/** Vérification quotidienne des arnaques du moment. */
class ScamAlertWorker(context: Context, params: WorkerParameters) : Worker(context, params) {
    override fun doWork(): Result =
        try {
            ScamAlerts.check(applicationContext)
            Result.success()
        } catch (e: java.io.IOException) {
            // Message de l'erreur TLS (« Trust anchor… ») : jamais d'adresse.
            Log.w(
                ScamAlerts.TAG,
                "vérification interrompue : ${e.javaClass.simpleName} : " +
                    (generateSequence<Throwable>(e) { it.cause }.last().message ?: ""),
            )
            Result.success()
        } catch (e: RuntimeException) {
            Log.w(ScamAlerts.TAG, "vérification interrompue : ${e.javaClass.simpleName}")
            Result.success()
        }
}
