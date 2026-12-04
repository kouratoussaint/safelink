package com.fasosoft.safelink

import android.accessibilityservice.AccessibilityServiceInfo
import android.app.admin.DevicePolicyManager
import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.content.pm.ApplicationInfo
import android.content.pm.PackageInfo
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.drawable.Drawable
import android.net.Uri
import android.os.Build
import android.provider.Settings
import android.view.accessibility.AccessibilityManager
import androidx.core.app.NotificationManagerCompat
import java.io.ByteArrayInputStream
import java.io.ByteArrayOutputStream
import java.io.File
import java.security.MessageDigest
import java.security.cert.CertificateFactory
import java.security.cert.X509Certificate

/**
 * Liste les applis installées pour le rapport « Mes applis » (ADR 0024).
 *
 * Pour chaque appli installée par l'utilisateur : nom, identifiant,
 * version (nom et numéro), versions d'Android visée et minimale, taille,
 * certificat de signature (empreinte SHA-256 et signataire), installeur (Google Play, magasin d'un fabricant, ou fichier)
 * et, sur Android 11+, l'appli qui a lancé l'installation (WhatsApp,
 * Xender, navigateur…), permissions accordées et déclarées, pouvoirs
 * **actifs** (accessibilité, lecture des notifications, administrateur),
 * clé de débogage, dates, icône. Les applis du système sont seulement
 * comptées. Rien n'est envoyé, rien n'est écrit dans les journaux.
 *
 * Voir toutes les applis demande `QUERY_ALL_PACKAGES` (Android 11+),
 * permission réservée par Google Play aux applis de sécurité.
 */
internal object AppScanner {
    private const val ICON_PX = 72

    fun scan(context: Context): Map<String, Any?> {
        val pm = context.packageManager
        val accessibility = enabledAccessibilityPackages(context)
        val listeners = NotificationManagerCompat.getEnabledListenerPackages(context)
        val admins = activeAdminPackages(context)
        var system = 0
        val apps = mutableListOf<Map<String, Any?>>()
        for (info in installedPackages(pm)) {
            val app = info.applicationInfo ?: continue
            if (info.packageName == context.packageName) continue
            val isSystem = app.flags and ApplicationInfo.FLAG_SYSTEM != 0
            if (isSystem) {
                system++
                continue
            }
            apps += describe(pm, info, app, accessibility, listeners, admins)
        }
        return mapOf("apps" to apps, "systemApps" to system)
    }

    /** Ouvre la fiche Android de l'appli (désinstaller, autorisations). */
    fun openAppSettings(context: Context, packageName: String): Boolean = start(
        context,
        Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.fromParts("package", packageName, null)),
    )

    /** Ouvre les réglages d'accessibilité. */
    fun openAccessibilitySettings(context: Context): Boolean =
        start(context, Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS))

    /** Ouvre les réglages de sécurité (administrateurs du téléphone). */
    fun openSecuritySettings(context: Context): Boolean =
        start(context, Intent(Settings.ACTION_SECURITY_SETTINGS))

    private fun start(context: Context, intent: Intent): Boolean = try {
        context.startActivity(intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        true
    } catch (e: ActivityNotFoundException) {
        false
    } catch (e: SecurityException) {
        false
    }

    @Suppress("DEPRECATION")
    private fun installedPackages(pm: PackageManager): List<PackageInfo> {
        val flags = PackageManager.GET_PERMISSIONS or
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                PackageManager.GET_SIGNING_CERTIFICATES
            } else {
                PackageManager.GET_SIGNATURES
            }
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            pm.getInstalledPackages(PackageManager.PackageInfoFlags.of(flags.toLong()))
        } else {
            pm.getInstalledPackages(flags)
        }
    }

    private fun describe(
        pm: PackageManager,
        info: PackageInfo,
        app: ApplicationInfo,
        accessibility: Set<String>,
        listeners: Set<String>,
        admins: Set<String>,
    ): Map<String, Any?> {
        val requested = info.requestedPermissions ?: emptyArray()
        val flags = info.requestedPermissionsFlags ?: IntArray(0)
        val granted = requested.filterIndexed { i, _ ->
            i < flags.size && flags[i] and PackageInfo.REQUESTED_PERMISSION_GRANTED != 0
        }
        val (installer, initiator) = installSource(pm, info.packageName)
        val history = certificates(info)
        val certificate = history.lastOrNull()
        return mapOf(
            "packageName" to info.packageName,
            "label" to runCatching { app.loadLabel(pm).toString() }.getOrNull(),
            "versionName" to info.versionName,
            "versionCode" to versionCode(info),
            "targetSdk" to app.targetSdkVersion,
            "minSdk" to if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) app.minSdkVersion else null,
            "size" to size(app),
            "certificateSha256" to certificate?.let { sha256(it.encoded) },
            // Clés précédentes (rotation de clé, Android 9+) : l'appli
            // officielle peut avoir changé de clé depuis nos données.
            "previousCertificatesSha256" to history.dropLast(1).map { sha256(it.encoded) },
            "certificateSubject" to certificate?.subjectX500Principal?.name,
            "installer" to installer,
            "initiator" to initiator,
            "initiatorLabel" to initiator?.let { label(pm, it) },
            "granted" to granted,
            "requested" to requested.toList(),
            "accessibility" to (info.packageName in accessibility),
            "notifications" to (info.packageName in listeners),
            "deviceAdmin" to (info.packageName in admins),
            "debugCertificate" to (
                certificate?.subjectX500Principal?.name?.contains("CN=Android Debug") == true
                ),
            "firstInstalled" to info.firstInstallTime,
            "lastUpdated" to info.lastUpdateTime,
            "icon" to runCatching { png(app.loadIcon(pm)) }.getOrNull(),
        )
    }

    /** Numéro de version interne (sur 64 bits depuis Android 9). */
    @Suppress("DEPRECATION")
    private fun versionCode(info: PackageInfo): Long =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) info.longVersionCode else info.versionCode.toLong()

    /** Taille de l'APK et de ses morceaux ; `null` si illisible. */
    private fun size(app: ApplicationInfo): Long? = runCatching {
        val files = listOfNotNull(app.sourceDir) + (app.splitSourceDirs?.toList() ?: emptyList())
        files.sumOf { File(it).length() }.takeIf { it > 0 }
    }.getOrNull()

    private fun sha256(bytes: ByteArray): String =
        MessageDigest.getInstance("SHA-256").digest(bytes).joinToString("") { "%02x".format(it) }

    /** Installeur et appli à l'origine de l'installation (Android 11+). */
    @Suppress("DEPRECATION")
    private fun installSource(pm: PackageManager, packageName: String): Pair<String?, String?> = try {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            val source = pm.getInstallSourceInfo(packageName)
            source.installingPackageName to source.initiatingPackageName
        } else {
            pm.getInstallerPackageName(packageName) to null
        }
    } catch (e: PackageManager.NameNotFoundException) {
        null to null
    } catch (e: IllegalArgumentException) {
        null to null
    }

    private fun label(pm: PackageManager, packageName: String): String? = try {
        pm.getApplicationLabel(pm.getApplicationInfo(packageName, 0)).toString()
    } catch (e: PackageManager.NameNotFoundException) {
        null
    }

    private fun enabledAccessibilityPackages(context: Context): Set<String> {
        val manager = context.getSystemService(Context.ACCESSIBILITY_SERVICE) as? AccessibilityManager
            ?: return emptySet()
        return manager
            .getEnabledAccessibilityServiceList(AccessibilityServiceInfo.FEEDBACK_ALL_MASK)
            .mapNotNull { it.resolveInfo?.serviceInfo?.packageName }
            .toSet()
    }

    private fun activeAdminPackages(context: Context): Set<String> {
        val manager = context.getSystemService(Context.DEVICE_POLICY_SERVICE) as? DevicePolicyManager
            ?: return emptySet()
        return manager.activeAdmins?.map { it.packageName }?.toSet() ?: emptySet()
    }

    /**
     * Certificats de signature, du plus ancien au plus récent (le dernier
     * est celui d'aujourd'hui) ; vide si illisible.
     */
    @Suppress("DEPRECATION")
    private fun certificates(info: PackageInfo): List<X509Certificate> {
        val signatures = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            info.signingInfo?.let { signing ->
                if (signing.hasMultipleSigners()) {
                    signing.apkContentsSigners
                } else {
                    signing.signingCertificateHistory
                }
            }
        } else {
            info.signatures?.take(1)?.toTypedArray()
        } ?: return emptyList()
        val factory = CertificateFactory.getInstance("X.509")
        return signatures.mapNotNull { signature ->
            try {
                factory.generateCertificate(ByteArrayInputStream(signature.toByteArray())) as X509Certificate
            } catch (e: Exception) {
                null
            }
        }
    }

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
}
