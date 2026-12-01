package com.fasosoft.safelink

import android.Manifest
import android.content.Context
import android.content.pm.PackageInfo
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.drawable.Drawable
import android.net.Uri
import android.os.Build
import android.provider.OpenableColumns
import java.io.ByteArrayInputStream
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.IOException
import java.security.MessageDigest
import java.security.cert.CertificateFactory
import java.security.cert.X509Certificate

/**
 * Lit la description d'un fichier APK **sans l'installer ni l'exécuter**
 * (issue #72) : `PackageManager.getPackageArchiveInfo` lit le manifeste et
 * la signature, comme le ferait l'installeur avant de demander quoi que ce
 * soit.
 *
 * Le fichier, désigné par une adresse `content://` (partage ou sélecteur
 * de fichiers du système, sans permission de stockage), est copié dans le
 * cache privé de SafeLink, lu, puis effacé dans tous les cas. Au-delà de
 * [MAX_BYTES], il n'est pas copié.
 *
 * Réponse : `status` (`ok`, `unreadable`, `tooLarge`) et, si `ok`, la
 * description attendue par `ApkFacts` côté Dart (`packageName`, `label`,
 * `fileName`, `versionName`, `targetSdk`, `permissions`, `accessibility`,
 * `notifications`, `deviceAdmin`, `certificateSha256`, `debugCertificate`,
 * `sizeBytes`) et l'icône en PNG (`icon`, 96 px au plus). Rien n'est écrit
 * dans les journaux.
 */
internal object ApkInspector {
    /** Type MIME d'un APK. */
    const val MIME = "application/vnd.android.package-archive"

    /** Taille maximale copiée (les applis courantes pèsent bien moins). */
    const val MAX_BYTES = 300L * 1024 * 1024

    private const val ICON_PX = 96
    private const val DIRECTORY = "apk-inspection"

    /** Efface les copies restées après un arrêt brutal. */
    fun cleanUp(context: Context) {
        File(context.cacheDir, DIRECTORY).listFiles()?.forEach { it.delete() }
    }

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

    fun inspect(context: Context, uri: Uri): Map<String, Any?> {
        if (!accepts(context, uri)) return mapOf("status" to "unreadable")
        val directory = File(context.cacheDir, DIRECTORY).apply { mkdirs() }
        val file = File.createTempFile("examen", ".apk", directory)
        val name = displayName(context, uri)
        try {
            val size = copy(context, uri, file)
                ?: return mapOf("status" to "tooLarge", "fileName" to name)
            val info = archiveInfo(context.packageManager, file)
                ?: return mapOf("status" to "unreadable", "fileName" to name, "sizeBytes" to size)
            return describe(context.packageManager, info, file, name, size)
        } catch (e: IOException) {
            return mapOf("status" to "unreadable", "fileName" to name)
        } catch (e: RuntimeException) {
            return mapOf("status" to "unreadable", "fileName" to name)
        } finally {
            file.delete()
        }
    }

    /** Copie [uri] dans [file] ; `null` au-delà de [MAX_BYTES]. */
    private fun copy(context: Context, uri: Uri, file: File): Long? {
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
                    if (total > MAX_BYTES) return null
                    target.write(buffer, 0, read)
                }
                return total
            }
        }
    }

    @Suppress("DEPRECATION")
    private fun archiveInfo(pm: PackageManager, file: File): PackageInfo? {
        val flags = PackageManager.GET_PERMISSIONS or
            PackageManager.GET_SERVICES or
            PackageManager.GET_RECEIVERS or
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                PackageManager.GET_SIGNING_CERTIFICATES
            } else {
                PackageManager.GET_SIGNATURES
            }
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            pm.getPackageArchiveInfo(file.path, PackageManager.PackageInfoFlags.of(flags.toLong()))
        } else {
            pm.getPackageArchiveInfo(file.path, flags)
        }
    }

    private fun describe(
        pm: PackageManager,
        info: PackageInfo,
        file: File,
        name: String?,
        size: Long,
    ): Map<String, Any?> {
        val app = info.applicationInfo?.apply {
            // Indispensable pour lire le nom et l'icône d'une archive.
            sourceDir = file.path
            publicSourceDir = file.path
        }
        val certificate = certificate(info)
        return mapOf(
            "status" to "ok",
            "packageName" to info.packageName,
            "label" to app?.loadLabel(pm)?.toString(),
            "fileName" to name,
            "versionName" to info.versionName,
            "targetSdk" to app?.targetSdkVersion,
            "permissions" to (info.requestedPermissions?.toList() ?: emptyList<String>()),
            "accessibility" to (
                info.services?.any { it.permission == Manifest.permission.BIND_ACCESSIBILITY_SERVICE } == true
                ),
            "notifications" to (
                info.services?.any {
                    it.permission == Manifest.permission.BIND_NOTIFICATION_LISTENER_SERVICE
                } == true
                ),
            "deviceAdmin" to (
                info.receivers?.any { it.permission == Manifest.permission.BIND_DEVICE_ADMIN } == true
                ),
            "certificateSha256" to certificate?.let { sha256(it.encoded) },
            "debugCertificate" to (
                certificate?.subjectX500Principal?.name?.contains("CN=Android Debug") == true
                ),
            "sizeBytes" to size,
            "icon" to app?.let { runCatching { png(it.loadIcon(pm)) }.getOrNull() },
        )
    }

    @Suppress("DEPRECATION")
    private fun certificate(info: PackageInfo): X509Certificate? {
        val bytes = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            info.signingInfo?.let { signing ->
                if (signing.hasMultipleSigners()) {
                    signing.apkContentsSigners
                } else {
                    signing.signingCertificateHistory
                }
            }?.lastOrNull()?.toByteArray()
        } else {
            info.signatures?.firstOrNull()?.toByteArray()
        } ?: return null
        return try {
            CertificateFactory.getInstance("X.509")
                .generateCertificate(ByteArrayInputStream(bytes)) as X509Certificate
        } catch (e: Exception) {
            null
        }
    }

    private fun sha256(bytes: ByteArray): String =
        MessageDigest.getInstance("SHA-256").digest(bytes).joinToString("") { "%02x".format(it) }

    private fun png(drawable: Drawable): ByteArray {
        val bitmap = Bitmap.createBitmap(ICON_PX, ICON_PX, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap)
        drawable.setBounds(0, 0, ICON_PX, ICON_PX)
        drawable.draw(canvas)
        return ByteArrayOutputStream().use { out ->
            bitmap.compress(Bitmap.CompressFormat.PNG, 100, out)
            bitmap.recycle()
            out.toByteArray()
        }
    }

    private fun displayName(context: Context, uri: Uri): String? = try {
        context.contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)
            ?.use { cursor ->
                if (cursor.moveToFirst()) cursor.getString(0) else null
            }
    } catch (e: RuntimeException) {
        null
    } ?: uri.lastPathSegment
}
