package com.fasosoft.safelink

import android.app.Activity
import android.content.ClipData
import android.content.ComponentName
import android.content.Intent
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
}
