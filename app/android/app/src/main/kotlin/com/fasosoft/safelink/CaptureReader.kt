package com.fasosoft.safelink

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.net.Uri
import com.googlecode.tesseract.android.TessBaseAPI
import java.io.File
import java.io.IOException

/**
 * Lit le texte d'une capture d'écran **sur le téléphone** (issue #74), par
 * Tesseract (Tesseract4Android, Apache-2.0) et le modèle français
 * `tessdata_fast` (Apache-2.0), embarqué dans l'APK. Ni ML Kit ni réseau :
 * l'image et le texte ne quittent pas le téléphone.
 *
 * L'image, désignée par une adresse `content://` d'une autre appli
 * (partage ou sélecteur de photos du système, sans permission de
 * stockage), est copiée dans le cache privé de SafeLink. La copie est
 * gardée le temps que l'écran montre l'image et y cherche un QR code, puis
 * effacée par [discard] ; les copies restées après un arrêt brutal sont
 * effacées au lancement suivant ([cleanUp]).
 *
 * Réponse : `status` (`ok`, `unreadable`, `tooLarge`) et, si `ok`, `text`
 * (texte brut lu, peut-être vide), `confidence` (0 à 100), `path` (copie
 * de l'image), `width`, `height` et `words` : chaque mot lu, dans l'ordre
 * de lecture, avec sa ligne et sa position dans l'image (`l`, `t`, `r`, `b`
 * en pixels de l'image lue, qui peut être réduite : `width` et `height`
 * sont ceux de cette image). SafeLink s'en sert pour marquer les passages
 * suspects sur la capture. Rien n'est écrit dans les journaux.
 */
internal object CaptureReader {
    /** Taille maximale copiée : une capture pèse quelques centaines de Ko. */
    const val MAX_BYTES = 30L * 1024 * 1024

    /** Plus grand côté lu : au-delà, l'image est réduite. */
    private const val MAX_SIDE = 3200

    /** Mots placés au plus : une capture en compte quelques centaines. */
    private const val MAX_WORDS = 3000

    private const val DIRECTORY = "capture"
    private const val LANGUAGE = "fra"
    private const val MODEL_ASSET = "tessdata/$LANGUAGE.traineddata"

    /** Efface les copies restées après un arrêt brutal. */
    fun cleanUp(context: Context) {
        directory(context).listFiles()?.forEach { it.delete() }
    }

    /** Efface la copie [path], seulement si elle est dans le dossier des captures. */
    fun discard(context: Context, path: String) {
        val file = File(path).canonicalFile
        if (file.parentFile == directory(context).canonicalFile) file.delete()
    }

    fun read(context: Context, uri: Uri): Map<String, Any?> {
        if (!ReceivedFiles.accepts(context, uri)) return mapOf("status" to "unreadable")
        val folder = directory(context).apply { mkdirs() }
        val file = File.createTempFile("capture", ".img", folder)
        var keep = false
        try {
            ReceivedFiles.copy(context, uri, file, MAX_BYTES)
                ?: return mapOf("status" to "tooLarge")
            val bitmap = decode(file) ?: return mapOf("status" to "unreadable")
            try {
                val (text, confidence, words) = recognize(context, bitmap)
                keep = true
                return mapOf(
                    "status" to "ok",
                    "text" to text,
                    "confidence" to confidence,
                    "words" to words,
                    "path" to file.absolutePath,
                    "width" to bitmap.width,
                    "height" to bitmap.height,
                )
            } finally {
                bitmap.recycle()
            }
        } catch (e: IOException) {
            return mapOf("status" to "unreadable")
        } catch (e: RuntimeException) {
            return mapOf("status" to "unreadable")
        } catch (e: OutOfMemoryError) {
            return mapOf("status" to "tooLarge")
        } finally {
            if (!keep) file.delete()
        }
    }

    private fun directory(context: Context) = File(context.cacheDir, DIRECTORY)

    /** Image décodée, réduite si un côté dépasse [MAX_SIDE] ; `null` si ce n'est pas une image. */
    private fun decode(file: File): Bitmap? {
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeFile(file.path, bounds)
        if (bounds.outWidth <= 0 || bounds.outHeight <= 0) return null
        var sample = 1
        while (maxOf(bounds.outWidth, bounds.outHeight) / sample > MAX_SIDE) sample *= 2
        val options = BitmapFactory.Options().apply {
            inSampleSize = sample
            inPreferredConfig = Bitmap.Config.ARGB_8888
        }
        return BitmapFactory.decodeFile(file.path, options)
    }

    /** Texte lu, confiance moyenne de Tesseract et mots placés. */
    private fun recognize(
        context: Context,
        bitmap: Bitmap,
    ): Triple<String, Int, List<Map<String, Any>>> {
        val api = TessBaseAPI()
        try {
            if (!api.init(modelFolder(context).path, LANGUAGE, TessBaseAPI.OEM_LSTM_ONLY)) {
                throw IOException("modèle illisible")
            }
            api.setPageSegMode(TessBaseAPI.PageSegMode.PSM_AUTO)
            api.setImage(bitmap)
            val text = api.getUTF8Text() ?: ""
            return Triple(text, api.meanConfidence().coerceIn(0, 100), words(api))
        } finally {
            api.recycle()
        }
    }

    /**
     * Mots lus, dans l'ordre de lecture : texte, numéro de ligne, position
     * et confiance. Liste vide si Tesseract ne donne pas le détail.
     */
    private fun words(api: TessBaseAPI): List<Map<String, Any>> {
        val iterator = api.resultIterator ?: return emptyList()
        val words = ArrayList<Map<String, Any>>()
        try {
            iterator.begin()
            var line = -1
            do {
                if (iterator.isAtBeginningOf(TessBaseAPI.PageIteratorLevel.RIL_TEXTLINE)) line++
                val word = iterator.getUTF8Text(TessBaseAPI.PageIteratorLevel.RIL_WORD)
                    ?.trim().orEmpty()
                if (word.isEmpty() || words.size >= MAX_WORDS) continue
                val box = iterator.getBoundingRect(TessBaseAPI.PageIteratorLevel.RIL_WORD)
                words.add(
                    mapOf(
                        "text" to word,
                        "line" to maxOf(line, 0),
                        "l" to box.left,
                        "t" to box.top,
                        "r" to box.right,
                        "b" to box.bottom,
                        "c" to iterator.confidence(TessBaseAPI.PageIteratorLevel.RIL_WORD)
                            .toInt().coerceIn(0, 100),
                    ),
                )
            } while (iterator.next(TessBaseAPI.PageIteratorLevel.RIL_WORD))
        } catch (e: RuntimeException) {
            return emptyList()
        } finally {
            iterator.delete()
        }
        return words
    }

    /**
     * Dossier qui contient `tessdata/fra.traineddata` : Tesseract lit un
     * fichier, pas un élément de l'APK. Le modèle est copié une fois, et de
     * nouveau après chaque mise à jour de SafeLink (date d'installation
     * notée à côté).
     */
    @Suppress("DEPRECATION")
    private fun modelFolder(context: Context): File {
        val root = File(context.noBackupFilesDir, "ocr")
        val model = File(root, MODEL_ASSET)
        val stamp = File(root, "modele.version")
        val installed = context.packageManager
            .getPackageInfo(context.packageName, 0).lastUpdateTime.toString()
        val current = if (stamp.exists()) stamp.readText() else null
        if (!model.exists() || current != installed) {
            model.parentFile?.mkdirs()
            val partial = File(model.path + ".part")
            context.assets.open(MODEL_ASSET).use { input ->
                partial.outputStream().use { input.copyTo(it) }
            }
            if (!partial.renameTo(model)) throw IOException("modèle non copié")
            stamp.writeText(installed)
        }
        return root
    }
}
