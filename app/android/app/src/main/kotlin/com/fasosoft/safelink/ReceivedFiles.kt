package com.fasosoft.safelink

import android.content.Context
import android.net.Uri
import java.io.File
import java.io.IOException

/**
 * Fichiers reçus d'autres applis (partage ou sélecteur du système) : APK
 * (issue #72) et captures d'écran (issue #74). Ils ne sont lus que par une
 * copie privée, dans le cache de SafeLink.
 */
internal object ReceivedFiles {
    /**
     * Vrai si [uri] désigne un fichier fourni par une autre appli : seules
     * les adresses `content://` d'un fournisseur étranger sont lues. Une
     * adresse `file://` ou un fournisseur de SafeLink permettrait à une
     * appli malveillante de faire lire les fichiers privés de SafeLink.
     */
    fun accepts(context: Context, uri: Uri): Boolean {
        val authority = uri.authority ?: return false
        return uri.scheme == "content" &&
            authority != context.packageName &&
            !authority.startsWith(context.packageName + ".")
    }

    /**
     * Copie [uri] dans [file] ; rend le nombre d'octets, ou `null` au-delà
     * de [maxBytes] (la copie est alors incomplète et doit être effacée).
     */
    fun copy(context: Context, uri: Uri, file: File, maxBytes: Long): Long? {
        val input = context.contentResolver.openInputStream(uri)
            ?: throw IOException("flux absent")
        input.use { source ->
            file.outputStream().use { target ->
                val buffer = ByteArray(64 * 1024)
                var total = 0L
                while (true) {
                    val read = source.read(buffer)
                    if (read < 0) break
                    total += read
                    if (total > maxBytes) return null
                    target.write(buffer, 0, read)
                }
                return total
            }
        }
    }
}
