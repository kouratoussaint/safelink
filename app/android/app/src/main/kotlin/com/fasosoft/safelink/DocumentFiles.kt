package com.fasosoft.safelink

import android.content.Context
import android.net.Uri
import android.provider.OpenableColumns
import java.io.ByteArrayOutputStream

/**
 * Documents reçus (PDF, Word, Excel, page web…), choisis dans le sélecteur
 * du système ou partagés vers SafeLink. Leurs octets sont lus en mémoire et
 * remis à Flutter, qui les examine sans les ouvrir : rien n'est écrit sur le
 * téléphone, rien n'est envoyé.
 *
 * Réponse de [read] : `status` (`ok`, `tooLarge`, `unreadable`), et si `ok`,
 * `bytes` et `name` (nom affiché du fichier, s'il est connu).
 */
internal object DocumentFiles {
    /** Taille maximale lue. */
    const val MAX_BYTES = 30L * 1024 * 1024

    /** Types proposés par le sélecteur. */
    val MIME_TYPES = arrayOf(
        "application/pdf",
        "application/msword",
        "application/vnd.openxmlformats-officedocument.wordprocessingml.document",
        "application/vnd.ms-word.document.macroEnabled.12",
        "application/vnd.ms-excel",
        "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
        "application/vnd.ms-excel.sheet.macroEnabled.12",
        "application/vnd.ms-powerpoint",
        "application/vnd.openxmlformats-officedocument.presentationml.presentation",
        "application/vnd.oasis.opendocument.text",
        "application/vnd.oasis.opendocument.spreadsheet",
        "application/vnd.oasis.opendocument.presentation",
        "application/rtf",
        "text/rtf",
        "text/html",
        "text/plain",
        "text/csv",
        "application/zip",
        "application/octet-stream",
    )

    /** Vrai si [type] désigne un document que SafeLink sait lire. */
    fun isDocumentType(type: String?): Boolean {
        val mime = type?.lowercase() ?: return false
        return mime in MIME_TYPES && mime != "text/plain" ||
            mime.startsWith("application/vnd.openxmlformats") ||
            mime.startsWith("application/vnd.oasis.opendocument") ||
            mime.startsWith("application/vnd.ms-")
    }

    fun read(context: Context, uri: Uri): Map<String, Any?> {
        if (!ReceivedFiles.accepts(context, uri)) return mapOf("status" to "unreadable")
        val name = displayName(context, uri)
        return try {
            val input = context.contentResolver.openInputStream(uri)
                ?: return mapOf("status" to "unreadable", "name" to name)
            input.use { source ->
                val output = ByteArrayOutputStream()
                val buffer = ByteArray(64 * 1024)
                var total = 0L
                while (true) {
                    val read = source.read(buffer)
                    if (read < 0) break
                    total += read
                    if (total > MAX_BYTES) return mapOf("status" to "tooLarge", "name" to name)
                    output.write(buffer, 0, read)
                }
                mapOf("status" to "ok", "name" to name, "bytes" to output.toByteArray())
            }
        } catch (e: Exception) {
            mapOf("status" to "unreadable", "name" to name)
        } catch (e: OutOfMemoryError) {
            mapOf("status" to "tooLarge", "name" to name)
        }
    }

    /** Nom affiché du fichier, ou `null`. */
    fun displayName(context: Context, uri: Uri): String? = try {
        context.contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)
            ?.use { cursor ->
                if (cursor.moveToFirst()) cursor.getString(0) else null
            }
    } catch (e: Exception) {
        null
    } ?: uri.lastPathSegment?.substringAfterLast('/')
}
