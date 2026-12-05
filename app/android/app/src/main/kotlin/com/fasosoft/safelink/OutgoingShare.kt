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

    fun shareImage(activity: Activity, png: ByteArray, title: String) {
        val folder = File(activity.cacheDir, DIRECTORY).apply { mkdirs() }
        folder.listFiles()?.forEach { it.delete() }
        val file = File(folder, FILE).apply { writeBytes(png) }
        val uri = FileProvider.getUriForFile(activity, activity.packageName + ".partage", file)
        val send = Intent(Intent.ACTION_SEND)
            .setType("image/png")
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
     * Numéros officiels des services clients (fiche d'urgence), et aucun
     * autre : même liste que `OfficialNumbers` côté Dart.
     */
    private val OFFICIAL_NUMBERS = setOf(
        "127",
        "121",
        "+22625334001",
        "80001257",
        "+22625491000",
    )

    /**
     * Ouvre le clavier d'appel avec [number] déjà composé : la personne
     * appelle elle-même. `false` si le numéro n'est pas autorisé.
     */
    fun dial(activity: Activity, number: String): Boolean {
        if (number !in OFFICIAL_NUMBERS) return false
        activity.startActivity(Intent(Intent.ACTION_DIAL, Uri.fromParts("tel", number, null)))
        return true
    }

    /** Pages autorisées : nom du site → chemin. */
    private val OFFICIAL_PAGES = mapOf(
        "www.google.com" to "/safebrowsing/report_phish/",
        "alerte.bclcc.gov.bf" to "/",
        // Règles de confidentialité de SafeLink (ADR 0025).
        "fasosoft.com" to "/projets/safelink/confidentialite.html",
    )

    /** Vrai si [url] est l'une des pages officielles de signalement. */
    fun isOfficial(url: String): Boolean {
        val uri = Uri.parse(url)
        return uri.scheme == "https" &&
            uri.userInfo == null &&
            uri.port == -1 &&
            OFFICIAL_PAGES[uri.host] == uri.path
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
