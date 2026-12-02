package com.fasosoft.safelink

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.content.pm.PackageInfo
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import java.io.File
import java.security.MessageDigest

/**
 * Mises à jour de SafeLink (ADR 0023).
 *
 * L'interface télécharge le nouvel APK de la publication GitHub dans
 * `cache/maj/` et vérifie son empreinte ; ici, avant de le confier à
 * l'installateur d'Android, on vérifie qu'il s'agit bien de SafeLink, signé
 * avec **le même certificat** que l'appli installée. Android refuserait de
 * toute façon une mise à jour signée par une autre clé : c'est une
 * vérification de plus, avec un message clair.
 *
 * Seuls les fichiers de `cache/maj/` sont prêtés à l'installateur, par le
 * FileProvider `…partage`, le temps de l'installation.
 */
object AppUpdates {
    private const val DIRECTORY = "maj"

    /** Architectures du téléphone, préférée d'abord. */
    fun abis(): List<String> = Build.SUPPORTED_ABIS.toList()

    /** Dossier des téléchargements, vidé. */
    fun prepare(context: Context): Map<String, Any> {
        val dir = directory(context)
        dir.listFiles()?.forEach { it.delete() }
        return mapOf("dir" to dir.path)
    }

    /** Efface les téléchargements laissés par une mise à jour précédente. */
    fun cleanUp(context: Context) {
        File(context.cacheDir, DIRECTORY).listFiles()?.forEach { it.delete() }
    }

    /**
     * Décrit l'APK [path] : identifiant, version et vrai si son certificat
     * est celui de l'appli installée. `null` si le fichier n'est pas un APK
     * lisible ou n'est pas dans `cache/maj/`.
     */
    fun inspect(context: Context, path: String): Map<String, Any?>? {
        val file = inside(context, path) ?: return null
        val pm = context.packageManager
        val archive = archiveInfo(pm, file) ?: return null
        val installed = installedInfo(pm, context.packageName) ?: return null
        val archiveSigners = signers(archive)
        return mapOf(
            "packageName" to archive.packageName,
            "versionName" to archive.versionName,
            "versionCode" to versionCode(archive),
            "sameSigner" to (archiveSigners.isNotEmpty() && archiveSigners == signers(installed)),
        )
    }

    /** Vrai si SafeLink a le droit de demander une installation. */
    fun canInstall(context: Context): Boolean =
        Build.VERSION.SDK_INT < Build.VERSION_CODES.O ||
            context.packageManager.canRequestPackageInstalls()

    /** Ouvre le réglage « Installer des applis inconnues » de SafeLink. */
    fun openInstallSettings(activity: Activity): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return false
        return try {
            activity.startActivity(
                Intent(
                    Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                    Uri.parse("package:" + activity.packageName),
                ),
            )
            true
        } catch (e: ActivityNotFoundException) {
            false
        }
    }

    /** Confie l'APK [path] (déjà vérifié) à l'installateur d'Android. */
    fun install(activity: Activity, path: String): Boolean {
        val file = inside(activity, path) ?: return false
        val uri = FileProvider.getUriForFile(activity, activity.packageName + ".partage", file)
        val intent = Intent(Intent.ACTION_VIEW)
            .setDataAndType(uri, "application/vnd.android.package-archive")
            .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
        return try {
            activity.startActivity(intent)
            true
        } catch (e: ActivityNotFoundException) {
            false
        }
    }

    private fun directory(context: Context): File =
        File(context.cacheDir, DIRECTORY).apply { mkdirs() }

    /** [path] seulement s'il désigne un fichier de `cache/maj/`. */
    private fun inside(context: Context, path: String): File? {
        val dir = directory(context).canonicalFile
        val file = File(path).canonicalFile
        return if (file.parentFile == dir && file.isFile) file else null
    }

    @Suppress("DEPRECATION")
    private fun flags(): Int =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            PackageManager.GET_SIGNING_CERTIFICATES
        } else {
            PackageManager.GET_SIGNATURES
        }

    private fun archiveInfo(pm: PackageManager, file: File): PackageInfo? =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            pm.getPackageArchiveInfo(file.path, PackageManager.PackageInfoFlags.of(flags().toLong()))
        } else {
            pm.getPackageArchiveInfo(file.path, flags())
        }

    private fun installedInfo(pm: PackageManager, name: String): PackageInfo? =
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                pm.getPackageInfo(name, PackageManager.PackageInfoFlags.of(flags().toLong()))
            } else {
                pm.getPackageInfo(name, flags())
            }
        } catch (e: PackageManager.NameNotFoundException) {
            null
        }

    /** Empreintes SHA-256 des certificats de signature en cours. */
    @Suppress("DEPRECATION")
    private fun signers(info: PackageInfo): Set<String> {
        val signatures = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            info.signingInfo?.let { signing ->
                if (signing.hasMultipleSigners()) {
                    signing.apkContentsSigners
                } else {
                    signing.signingCertificateHistory?.takeLast(1)?.toTypedArray()
                }
            }
        } else {
            info.signatures
        } ?: return emptySet()
        return signatures.map { signature ->
            MessageDigest.getInstance("SHA-256").digest(signature.toByteArray())
                .joinToString("") { "%02x".format(it) }
        }.toSet()
    }

    @Suppress("DEPRECATION")
    private fun versionCode(info: PackageInfo): Long =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) info.longVersionCode else info.versionCode.toLong()
}
