package com.fasosoft.safelink

import android.app.Activity
import android.content.ClipData
import android.content.ComponentName
import android.content.Intent
import android.net.Uri
import androidx.core.content.FileProvider
import java.io.File

/**
 * Partage vers une autre appli de l'image d'un résultat (issue #75), par le
 * menu de partage d'Android, et seulement quand l'utilisateur le demande.
 *
 * L'image, dessinée par l'interface, est écrite dans `cache/partage/`
 * (l'ancienne est effacée), puis prêtée à l'appli choisie par une adresse
 * `content://` du [FileProvider] `…partage`, lisible le temps du partage.
 * SafeLink lui-même est retiré de la liste.
 *
 * Ouvre aussi, à la demande de l'utilisateur, l'une des pages officielles
 * de signalement (issue #76), et aucune autre : SafeLink n'ouvre jamais un
 * lien analysé.
 */
internal object OutgoingShare {
    private const val DIRECTORY = "partage"
    private const val FILE = "safelink-resultat.png"

    fun shareImage(activity: Activity, png: ByteArray, title: String, text: String? = null) {
        val folder = File(activity.cacheDir, DIRECTORY).apply { mkdirs() }
        folder.listFiles()?.forEach { it.delete() }
        val file = File(folder, FILE).apply { writeBytes(png) }
        val uri = FileProvider.getUriForFile(activity, activity.packageName + ".partage", file)
        val send = Intent(Intent.ACTION_SEND)
            .setType("image/png")
            .putExtra(Intent.EXTRA_STREAM, uri)
            .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        // Message joint : WhatsApp l'envoie comme légende de l'image.
        if (!text.isNullOrBlank()) send.putExtra(Intent.EXTRA_TEXT, text)
        send.clipData = ClipData.newRawUri("", uri)
        val chooser = Intent.createChooser(send, title)
            .putExtra(
                Intent.EXTRA_EXCLUDE_COMPONENTS,
                arrayOf(ComponentName(activity, MainActivity::class.java)),
            )
        activity.startActivity(chooser)
    }

    /**
     * Partage un fichier produit par SafeLink (export CSV de la console
     * d'administration) : écrit dans `cache/partage/`, prêté le temps du
     * partage. [name] ne garde que lettres, chiffres, points, tirets ;
     * seuls les types texte (CSV) sont acceptés.
     */
    fun shareFile(activity: Activity, bytes: ByteArray, name: String, mime: String, title: String) {
        require(mime == "text/csv" || mime == "text/plain")
        val safeName = name.replace(Regex("[^A-Za-z0-9._-]"), "_").take(80)
        val folder = File(activity.cacheDir, DIRECTORY).apply { mkdirs() }
        folder.listFiles()?.forEach { it.delete() }
        val file = File(folder, safeName.ifBlank { "safelink.csv" }).apply { writeBytes(bytes) }
        val uri = FileProvider.getUriForFile(activity, activity.packageName + ".partage", file)
        val send = Intent(Intent.ACTION_SEND)
            .setType(mime)
            .putExtra(Intent.EXTRA_STREAM, uri)
            .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        send.clipData = ClipData.newRawUri("", uri)
        val chooser = Intent.createChooser(send, title)
            .putExtra(
                Intent.EXTRA_EXCLUDE_COMPONENTS,
                arrayOf(ComponentName(activity, MainActivity::class.java)),
            )
        activity.startActivity(chooser)
    }

    /**
     * Ouvre le menu de partage avec un texte (invitation à installer
     * SafeLink) ; SafeLink est retiré de la liste.
     */
    fun shareText(activity: Activity, text: String, title: String) {
        val send = Intent(Intent.ACTION_SEND)
            .setType("text/plain")
            .putExtra(Intent.EXTRA_TEXT, text)
        val chooser = Intent.createChooser(send, title)
            .putExtra(
                Intent.EXTRA_EXCLUDE_COMPONENTS,
                arrayOf(ComponentName(activity, MainActivity::class.java)),
            )
        activity.startActivity(chooser)
    }

    /**
     * Numéro composable : chiffres seulement, « + » permis au début (ni
     * « * » ni « # » : jamais de code USSD). La liste des numéros officiels
     * vient de la console (fiche « Déjà piégé ? »), côté Dart.
     */
    private val DIAL = Regex("^\\+?[0-9]{3,15}$")

    /**
     * Ouvre le clavier d'appel avec [number] déjà composé : la personne
     * appelle elle-même. `false` si ce n'est pas un numéro.
     */
    fun dial(activity: Activity, number: String): Boolean {
        if (!DIAL.matches(number)) return false
        activity.startActivity(Intent(Intent.ACTION_DIAL, Uri.fromParts("tel", number, null)))
        return true
    }

    /** Pages autorisées : nom du site → chemin. */
    private val OFFICIAL_PAGES = mapOf(
        "www.google.com" to "/safebrowsing/report_phish/",
        "alerte.bclcc.gov.bf" to "/",
        // Règles de confidentialité de SafeLink (ADR 0025).
        "fasosoft.com" to "/projets/safelink/confidentialite.html",
        // « Services vocaux Google », pour une voix plus naturelle.
        "play.google.com" to "/store/apps/details",
    )

    /** Seule fiche du Play Store autorisée. */
    private const val GOOGLE_TTS_QUERY = "id=com.google.android.tts"

    /** Vrai si [url] est l'une des pages officielles de signalement. */
    fun isOfficial(url: String): Boolean {
        val uri = Uri.parse(url)
        return uri.scheme == "https" &&
            uri.userInfo == null &&
            uri.port == -1 &&
            OFFICIAL_PAGES[uri.host] == uri.path &&
            (uri.host != "play.google.com" || uri.encodedQuery == GOOGLE_TTS_QUERY)
    }

    /** Ouvre [url] dans le navigateur ; `false` si la page n'est pas autorisée. */
    fun openOfficial(activity: Activity, url: String): Boolean {
        if (!isOfficial(url)) return false
        val view = Intent(Intent.ACTION_VIEW, Uri.parse(url))
            .addCategory(Intent.CATEGORY_BROWSABLE)
        activity.startActivity(view)
        return true
    }

    /**
     * Ouvre l'appli d'e-mail avec un message prêt (`mailto:`), que
     * l'utilisateur relit et envoie lui-même ; `false` si [url] n'est pas
     * une adresse `mailto:`.
     */
    fun openMail(activity: Activity, url: String): Boolean {
        val uri = Uri.parse(url)
        if (uri.scheme != "mailto") return false
        activity.startActivity(Intent(Intent.ACTION_SENDTO, uri))
        return true
    }
}
