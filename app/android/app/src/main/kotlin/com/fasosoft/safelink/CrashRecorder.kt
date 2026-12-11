package com.fasosoft.safelink

import android.content.Context
import android.os.Build
import org.json.JSONArray
import org.json.JSONObject
import java.io.File

/**
 * Rapport d'erreur (lot F des recommandations du 10/12/2026) : quand
 * SafeLink s'arrête sur une erreur Android, garde le détail technique dans
 * un fichier privé de l'appli. Au lancement suivant, l'interface le lit
 * (méthode `takeCrash`) et propose de l'envoyer par e-mail ; rien ne part
 * sans l'accord de l'utilisateur, et aucun outil de suivi n'est utilisé.
 *
 * Seuls le type de l'erreur, un message court et la pile d'appels (noms de
 * classes et de lignes du code) sont gardés : jamais le contenu vérifié.
 */
object CrashRecorder {
    private const val FILE = "dernier_arret.json"
    private const val MAX_FRAMES = 30

    @Volatile
    private var installed = false

    /** Installe le gardien une seule fois pour tout le processus. */
    fun install(context: Context) {
        if (installed) return
        installed = true
        val app = context.applicationContext
        val previous = Thread.getDefaultUncaughtExceptionHandler()
        Thread.setDefaultUncaughtExceptionHandler { thread, error ->
            try {
                save(app, error)
            } catch (ignored: Throwable) {
                // Le rapport ne doit jamais empêcher l'arrêt normal.
            }
            previous?.uncaughtException(thread, error)
        }
    }

    private fun save(context: Context, error: Throwable) {
        val root = generateSequence(error) { it.cause }.last()
        val frames = JSONArray()
        for (frame in error.stackTrace.take(MAX_FRAMES)) frames.put(frame.toString())
        val json = JSONObject()
            .put("at", System.currentTimeMillis())
            .put("origin", "android")
            .put("type", error.javaClass.name)
            .put("cause", if (root === error) JSONObject.NULL else root.javaClass.name)
            .put("message", (error.message ?: "").take(300))
            .put("stack", frames)
            .put("model", "${Build.MANUFACTURER} ${Build.MODEL}")
        File(context.filesDir, FILE).writeText(json.toString())
    }

    /** Rapport laissé par le dernier arrêt, effacé une fois lu ; `null` sinon. */
    fun take(context: Context): String? {
        val file = File(context.filesDir, FILE)
        if (!file.exists()) return null
        return try {
            file.readText()
        } catch (e: Exception) {
            null
        } finally {
            file.delete()
        }
    }
}
