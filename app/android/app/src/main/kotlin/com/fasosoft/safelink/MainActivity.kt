package com.fasosoft.safelink

import android.Manifest
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.StatusBarManager
import android.content.ClipDescription
import android.content.ClipboardManager
import android.content.ComponentName
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.drawable.Icon
import android.media.AudioAttributes
import android.os.Build
import android.net.Uri
import android.os.Bundle
import android.os.ext.SdkExtensions
import android.provider.MediaStore
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.view.textclassifier.TextClassifier
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

/**
 * Activité principale de SafeLink ; l'interface est entièrement en Flutter.
 *
 * Elle reçoit aussi du texte venu d'ailleurs, sans aucune permission
 * (ADR 0004, 0014 et 0015) :
 * - « Partager → Vérifier avec SafeLink » (`ACTION_SEND`, `text/plain`) ;
 * - « Vérifier avec SafeLink » dans le menu de sélection de texte
 *   (`ACTION_PROCESS_TEXT`) ;
 * - « Tout voir dans SafeLink » depuis le panneau rapide
 *   ([QuickCheckActivity]), par l'alias non exporté `.OpenCheck` : la
 *   vérification choisie dans le panneau est refaite ici en entier. Une
 *   autre application ne peut pas emprunter ce chemin.
 *
 * La tuile du volet et la bulle flottante ouvrent le panneau rapide, pas
 * cette activité.
 *
 * Ce canal ne fait que transmettre : toutes les décisions (analyser,
 * proposer un choix, refuser) sont prises côté Dart, où elles sont
 * testées. Le partage reçu est gardé jusqu'à ce que l'interface le prenne
 * (méthode `take`) ; à chaud, l'interface est prévenue par `available`.
 * Aucun fichier n'est ouvert ; le texte n'est jamais écrit dans les
 * journaux.
 */
class MainActivity : FlutterActivity() {
    private var channel: MethodChannel? = null
    private var shortcuts: MethodChannel? = null
    private var closeVoice: (() -> Unit)? = null

    /** Dernier partage reçu, pas encore pris par l'interface. */
    private var pending: Map<String, Any?>? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        // Une activité recréée (par exemple après l'arrêt de l'application
        // par le système) a déjà traité son intention : ne pas relancer
        // l'analyse.
        CrashRecorder.install(this)
        if (savedInstanceState == null) receive(intent)
        super.onCreate(savedInstanceState)
        fileWorker.execute {
            ApkInspector.cleanUp(this)
            CaptureReader.cleanUp(this)
            AppUpdates.cleanUp(this)
        }
        // Bulle choisie et toujours permise : la relancer (par exemple après
        // un redémarrage du téléphone).
        BubbleService.startIfEnabled(this)
        createCommunityChannel()
    }

    /**
     * Canal des « Alertes de la communauté » (ADR 0031) : les notifications
     * envoyées par Firebase y arrivent quand l'appli est fermée.
     */
    private fun createCommunityChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        getSystemService(NotificationManager::class.java).createNotificationChannel(
            NotificationChannel(
                COMMUNITY_CHANNEL_ID,
                getString(R.string.community_channel),
                NotificationManager.IMPORTANCE_HIGH,
            ).apply { description = getString(R.string.community_channel_description) },
        )
        // Équipe SafeLink (console, 10/12/2026) : signalements à examiner,
        // retours… seulement pour les membres qui l'ont choisi.
        getSystemService(NotificationManager::class.java).createNotificationChannel(
            NotificationChannel(
                TEAM_CHANNEL_ID,
                getString(R.string.team_channel),
                NotificationManager.IMPORTANCE_DEFAULT,
            ).apply { description = getString(R.string.team_channel_description) },
        )
        // Alertes « Danger » : canal à part, avec le son du jeu B
        // (10/12/2026) et une vibration marquée. Réglable par l'utilisateur
        // dans les réglages d'Android.
        val sound = Uri.parse("android.resource://$packageName/${R.raw.alerte_urgente}")
        getSystemService(NotificationManager::class.java).createNotificationChannel(
            NotificationChannel(
                URGENT_CHANNEL_ID,
                getString(R.string.urgent_channel),
                NotificationManager.IMPORTANCE_HIGH,
            ).apply {
                description = getString(R.string.urgent_channel_description)
                setSound(
                    sound,
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_NOTIFICATION)
                        .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                        .build(),
                )
                enableVibration(true)
                vibrationPattern = longArrayOf(0, 300, 150, 300, 150, 500)
            },
        )
    }

    override fun onResume() {
        super.onResume()
        BubbleService.screenShown()
    }

    override fun onPause() {
        BubbleService.screenHidden()
        super.onPause()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        channel = MethodChannel(messenger, CHANNEL).apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "take" -> {
                        result.success(pending)
                        pending = null
                    }
                    else -> result.notImplemented()
                }
            }
        }
        MethodChannel(messenger, APK_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "pick" -> pickApk(result)
                "inspect" -> {
                    val uri = call.argument<String>("uri")?.let(Uri::parse)
                    if (uri == null) {
                        result.success(mapOf("status" to "unreadable"))
                    } else {
                        fileWorker.execute {
                            val description = ApkInspector.inspect(this, uri)
                            mainThread.post { result.success(description) }
                        }
                    }
                }
                else -> result.notImplemented()
            }
        }
        MethodChannel(messenger, APPS_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "scan" -> fileWorker.execute {
                    // Toute erreur (mémoire, certificat illisible…) donne une
                    // réponse : l'appli ne doit jamais attendre sans fin.
                    val report = try {
                        AppScanner.scan(this)
                    } catch (e: Throwable) {
                        null
                    }
                    mainThread.post { result.success(report) }
                }
                "openApp" -> result.success(
                    call.argument<String>("package")?.let { AppScanner.openAppSettings(this, it) } ?: false,
                )
                "openAccessibility" -> result.success(AppScanner.openAccessibilitySettings(this))
                "openSecurity" -> result.success(AppScanner.openSecuritySettings(this))
                else -> result.notImplemented()
            }
        }
        MethodChannel(messenger, DOCUMENT_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "pick" -> pickDocument(result)
                "read" -> {
                    val uri = call.argument<String>("uri")?.let(Uri::parse)
                    if (uri == null) {
                        result.success(mapOf("status" to "unreadable"))
                    } else {
                        fileWorker.execute {
                            val reading = DocumentFiles.read(this, uri)
                            mainThread.post { result.success(reading) }
                        }
                    }
                }
                else -> result.notImplemented()
            }
        }
        MethodChannel(messenger, CAPTURE_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "pick" -> pickImage(result)
                "read" -> {
                    val uri = call.argument<String>("uri")?.let(Uri::parse)
                    if (uri == null) {
                        result.success(mapOf("status" to "unreadable"))
                    } else {
                        fileWorker.execute {
                            val reading = CaptureReader.read(this, uri)
                            mainThread.post { result.success(reading) }
                        }
                    }
                }
                "discard" -> {
                    val path = call.argument<String>("path")
                    if (path != null) fileWorker.execute { CaptureReader.discard(this, path) }
                    result.success(null)
                }
                // Photo de profil (étape 2) : octets de l'image choisie, lus
                // sans copie, 15 Mo au plus.
                "bytes" -> {
                    val uri = call.argument<String>("uri")?.let(Uri::parse)
                    if (uri == null) {
                        result.success(null)
                    } else {
                        fileWorker.execute {
                            val bytes = try {
                                contentResolver.openInputStream(uri)?.use { input ->
                                    val limit = 15 * 1024 * 1024
                                    val out = java.io.ByteArrayOutputStream()
                                    val buffer = ByteArray(64 * 1024)
                                    var tooBig = false
                                    while (true) {
                                        val n = input.read(buffer)
                                        if (n < 0) break
                                        out.write(buffer, 0, n)
                                        if (out.size() > limit) {
                                            tooBig = true
                                            break
                                        }
                                    }
                                    if (tooBig) null else out.toByteArray()
                                }
                            } catch (e: Exception) {
                                null
                            }
                            mainThread.post { result.success(bytes) }
                        }
                    }
                }
                else -> result.notImplemented()
            }
        }
        MethodChannel(messenger, OUTGOING_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "shareImage" -> {
                    val png = call.argument<ByteArray>("png")
                    val title = call.argument<String>("title") ?: ""
                    val text = call.argument<String>("text")
                    if (png == null || png.isEmpty()) {
                        result.success(false)
                    } else {
                        try {
                            OutgoingShare.shareImage(this, png, title, text)
                            result.success(true)
                        } catch (e: RuntimeException) {
                            result.success(false)
                        } catch (e: java.io.IOException) {
                            result.success(false)
                        }
                    }
                }
                "shareFile" -> {
                    val bytes = call.argument<ByteArray>("bytes")
                    val name = call.argument<String>("name") ?: ""
                    val mime = call.argument<String>("mime") ?: ""
                    val title = call.argument<String>("title") ?: ""
                    if (bytes == null || bytes.isEmpty() || bytes.size > 5 * 1024 * 1024) {
                        result.success(false)
                    } else {
                        try {
                            OutgoingShare.shareFile(this, bytes, name, mime, title)
                            result.success(true)
                        } catch (e: RuntimeException) {
                            result.success(false)
                        }
                    }
                }
                "shareText" -> {
                    val text = call.argument<String>("text") ?: ""
                    val title = call.argument<String>("title") ?: ""
                    if (text.isBlank()) {
                        result.success(false)
                    } else {
                        try {
                            OutgoingShare.shareText(this, text, title)
                            result.success(true)
                        } catch (e: RuntimeException) {
                            result.success(false)
                        }
                    }
                }
                "dial" -> {
                    val number = call.argument<String>("number") ?: ""
                    try {
                        result.success(OutgoingShare.dial(this, number))
                    } catch (e: RuntimeException) {
                        result.success(false)
                    }
                }
                "openOfficial" -> {
                    val url = call.argument<String>("url") ?: ""
                    try {
                        result.success(OutgoingShare.openOfficial(this, url))
                    } catch (e: RuntimeException) {
                        result.success(false)
                    }
                }
                "systemVersion" ->
                    result.success("${Build.VERSION.RELEASE} (API ${Build.VERSION.SDK_INT})")
                "deviceModel" -> result.success("${Build.MANUFACTURER} ${Build.MODEL}")
                "openMail" -> {
                    val url = call.argument<String>("url") ?: ""
                    try {
                        result.success(OutgoingShare.openMail(this, url))
                    } catch (e: RuntimeException) {
                        result.success(false)
                    }
                }
                else -> result.notImplemented()
            }
        }
        MethodChannel(messenger, UPDATES_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "prepare" -> fileWorker.execute {
                    val prepared = AppUpdates.prepare(this)
                    mainThread.post { result.success(prepared) }
                }
                "inspect" -> {
                    val path = call.argument<String>("path") ?: ""
                    fileWorker.execute {
                        val description = AppUpdates.inspect(this, path)
                        mainThread.post { result.success(description) }
                    }
                }
                "abis" -> result.success(AppUpdates.abis())
                "canInstall" -> result.success(AppUpdates.canInstall(this))
                "openInstallSettings" -> result.success(AppUpdates.openInstallSettings(this))
                "install" -> result.success(AppUpdates.install(this, call.argument<String>("path") ?: ""))
                else -> result.notImplemented()
            }
        }
        MethodChannel(messenger, REMINDER_CHANNEL).setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "schedule" -> {
                        AppsReminder.schedule(this)
                        result.success(true)
                    }
                    "cancel" -> {
                        AppsReminder.cancel(this)
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            } catch (e: RuntimeException) {
                result.success(false)
            }
        }
        MethodChannel(messenger, ALERTS_CHANNEL).setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "schedule" -> {
                        ScamAlerts.schedule(
                            this,
                            call.argument<String>("publicKey") ?: "",
                            call.argument<String>("url") ?: "",
                            call.argument<List<String>>("seen") ?: emptyList(),
                            call.argument<Boolean>("runNow") == true,
                        )
                        result.success(true)
                    }
                    "cancel" -> {
                        ScamAlerts.cancel(this)
                        result.success(true)
                    }
                    "markSeen" -> {
                        ScamAlerts.markSeen(this, call.argument<List<String>>("ids") ?: emptyList())
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            } catch (e: RuntimeException) {
                result.success(false)
            }
        }
        closeVoice = VoicePlayer.register(messenger, this)
        shortcuts = MethodChannel(messenger, SHORTCUTS_CHANNEL).apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "canRequestTile" ->
                        result.success(Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU)
                    "requestTile" -> requestTile(result)
                    "canPinWidget" -> result.success(PasteCheckWidget.canPin(this@MainActivity))
                    "pinWidget" -> result.success(PasteCheckWidget.pin(this@MainActivity))
                    "bubbleState" -> result.success(BubbleService.state(this@MainActivity))
                    "openOverlaySettings" -> {
                        result.success(openOverlaySettings())
                    }
                    "requestNotifications" -> requestNotifications(result)
                    "openAppSettings" -> result.success(openAppSettings())
                    "clipHint" -> result.success(clipHint())
                    "takeCrash" -> result.success(CrashRecorder.take(this@MainActivity))
                    "setBubble" -> {
                        val enabled = call.argument<Boolean>("enabled") == true
                        if (enabled && BubbleService.canDraw(this@MainActivity)) {
                            BubbleService.setEnabled(this@MainActivity, true)
                            BubbleService.startIfEnabled(this@MainActivity)
                        } else if (!enabled) {
                            BubbleService.setEnabled(this@MainActivity, false)
                            BubbleService.stop(this@MainActivity)
                        }
                        result.success(BubbleService.state(this@MainActivity))
                    }
                    else -> result.notImplemented()
                }
            }
        }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        channel?.setMethodCallHandler(null)
        channel = null
        shortcuts?.setMethodCallHandler(null)
        shortcuts = null
        closeVoice?.invoke()
        closeVoice = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        receive(intent)
        if (pending != null) channel?.invokeMethod("available", null)
    }

    /** Range ce qu'apporte [intent] : un partage, ou une vérification. */
    private fun receive(intent: Intent?) {
        if (intent == null) return
        // Rouverte depuis les applications récentes : Android redonne
        // l'intention d'origine, déjà traitée.
        if (intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0) return
        // Rappel mensuel touché : ouvrir « Mes applis ».
        if (intent.getBooleanExtra(AppsReminder.EXTRA_OPEN_APPS, false)) {
            intent.removeExtra(AppsReminder.EXTRA_OPEN_APPS)
            pending = mapOf("source" to "apps-reminder")
            return
        }
        val handOver = if (intent.component?.className == OPEN_CHECK_ALIAS) {
            handedOver(intent)
        } else {
            describe(intent)
        }
        handOver?.let { pending = it }
    }

    /**
     * Vérification transmise par le panneau rapide : `source` = `quick`,
     * `kind` (`link` ou `message`), `text`, et `historyId`, l'identifiant
     * sous lequel le panneau l'a peut-être enregistrée (la nouvelle analyse
     * la remplace, sans doublon).
     */
    private fun handedOver(intent: Intent): Map<String, Any?>? = try {
        val kind = intent.getStringExtra(QuickCheckActivity.EXTRA_KIND)
        val text = intent.getStringExtra(QuickCheckActivity.EXTRA_TEXT)
        if ((kind != "link" && kind != "message") || text.isNullOrEmpty()) {
            null
        } else {
            mapOf(
                "source" to "quick",
                "kind" to kind,
                "text" to text.take(SharedPayload.MAX_TEXT),
                "historyId" to intent.getStringExtra(QuickCheckActivity.EXTRA_HISTORY_ID),
            )
        }
    } catch (e: RuntimeException) {
        null
    }

    /**
     * Décrit un partage ou une sélection reçus, ou `null` si [intent] n'en
     * est pas un.
     *
     * Champs : voir [SharedPayload] ; `source` vaut `share` ou
     * `selection`.
     */
    private fun describe(intent: Intent): Map<String, Any?>? {
        val action = intent.action
        val selection = action == Intent.ACTION_PROCESS_TEXT
        if (!selection && action != Intent.ACTION_SEND && action != Intent.ACTION_SEND_MULTIPLE) {
            return null
        }
        val source = if (selection) "selection" else "share"
        return try {
            val clip = intent.clipData
            val hasFiles = !selection && (
                action == Intent.ACTION_SEND_MULTIPLE ||
                    intent.hasExtra(Intent.EXTRA_STREAM) ||
                    (clip != null && (0 until clip.itemCount).any { clip.getItemAt(it).uri != null })
                )
            val text = when (action) {
                Intent.ACTION_PROCESS_TEXT ->
                    intent.getCharSequenceExtra(Intent.EXTRA_PROCESS_TEXT)?.toString()
                Intent.ACTION_SEND ->
                    intent.getCharSequenceExtra(Intent.EXTRA_TEXT)?.toString()
                else -> null
            }
            SharedPayload.text(
                source,
                intent.type,
                text,
                files = hasFiles,
                apk = sharedApk(intent),
                image = sharedImage(intent),
                document = sharedDocument(intent),
            )
        } catch (e: RuntimeException) {
            // Extras mal formés (BadParcelableException…) envoyés par
            // l'application d'origine : refusés sans planter.
            SharedPayload.unreadable(source)
        }
    }

    /**
     * Adresse de l'APK partagé (un seul fichier, annoncé comme APK ou nommé
     * `.apk`), ou `null`. Le fichier n'est pas ouvert ici.
     */
    private fun sharedApk(intent: Intent): String? {
        val uri = sharedStream(intent) ?: return null
        val named = uri.lastPathSegment?.lowercase()?.endsWith(".apk") == true
        return if (intent.type == ApkInspector.MIME || named) uri.toString() else null
    }

    /**
     * Adresse de l'image partagée (une seule, capture d'écran ou photo), ou
     * `null`. L'image n'est pas ouverte ici (issue #74).
     */
    private fun sharedImage(intent: Intent): String? {
        val uri = sharedStream(intent) ?: return null
        return if (intent.type?.startsWith("image/") == true) uri.toString() else null
    }

    /**
     * Adresse du document partagé (PDF, Word, Excel, page web…, annoncé
     * comme tel ou nommé ainsi), ou `null`. Le fichier n'est pas ouvert ici.
     */
    private fun sharedDocument(intent: Intent): String? {
        val uri = sharedStream(intent) ?: return null
        val type = intent.type?.lowercase()
        if (type == ApkInspector.MIME || type?.startsWith("image/") == true) return null
        if (DocumentFiles.isDocumentType(type)) return uri.toString()
        val name = DocumentFiles.displayName(this, uri)?.lowercase() ?: return null
        return if (DOCUMENT_NAME.containsMatchIn(name)) uri.toString() else null
    }

    /** Fichier unique d'un partage, s'il vient d'une autre appli. */
    @Suppress("DEPRECATION")
    private fun sharedStream(intent: Intent): Uri? {
        if (intent.action != Intent.ACTION_SEND) return null
        val uri = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            intent.getParcelableExtra(Intent.EXTRA_STREAM, Uri::class.java)
        } else {
            intent.getParcelableExtra<Uri>(Intent.EXTRA_STREAM)
        } ?: return null
        return if (ReceivedFiles.accepts(this, uri)) uri else null
    }

    /** Fil d'examen des fichiers reçus (APK, captures), hors du fil d'affichage. */
    private val fileWorker = Executors.newSingleThreadExecutor()
    private val mainThread = Handler(Looper.getMainLooper())

    /** Réponse en attente du sélecteur de fichiers. */
    private var pickResult: MethodChannel.Result? = null

    /**
     * Sélecteur de fichiers du système, limité aux APK : SafeLink ne reçoit
     * que le fichier choisi, sans permission de stockage. Répond l'adresse
     * choisie, ou `null`.
     */
    private fun pickApk(result: MethodChannel.Result) {
        if (pickResult != null) {
            result.success(null)
            return
        }
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT)
            .addCategory(Intent.CATEGORY_OPENABLE)
            .setType(ApkInspector.MIME)
        try {
            pickResult = result
            @Suppress("DEPRECATION")
            startActivityForResult(intent, REQUEST_PICK_APK)
        } catch (e: RuntimeException) {
            pickResult = null
            result.success(null)
        }
    }

    /**
     * Sélecteur de fichiers du système, limité aux documents : SafeLink ne
     * reçoit que le fichier choisi, sans permission de stockage. Répond
     * l'adresse choisie, ou `null`.
     */
    private fun pickDocument(result: MethodChannel.Result) {
        if (pickResult != null) {
            result.success(null)
            return
        }
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT)
            .addCategory(Intent.CATEGORY_OPENABLE)
            .setType("*/*")
            .putExtra(Intent.EXTRA_MIME_TYPES, DocumentFiles.MIME_TYPES)
        try {
            pickResult = result
            @Suppress("DEPRECATION")
            startActivityForResult(intent, REQUEST_PICK_DOCUMENT)
        } catch (e: RuntimeException) {
            pickResult = null
            result.success(null)
        }
    }

    /**
     * Sélecteur de photos du système (Android 13 et suivants, ou Android 11
     * et 12 mis à jour), sinon sélecteur de fichiers limité aux images :
     * SafeLink ne reçoit que l'image choisie, sans permission de stockage.
     * Répond l'adresse choisie, ou `null`.
     */
    private fun pickImage(result: MethodChannel.Result) {
        if (pickResult != null) {
            result.success(null)
            return
        }
        val photoPicker = Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU ||
            (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R &&
                SdkExtensions.getExtensionVersion(Build.VERSION_CODES.R) >= 2)
        val intent = if (photoPicker) {
            Intent(MediaStore.ACTION_PICK_IMAGES).setType("image/*")
        } else {
            Intent(Intent.ACTION_OPEN_DOCUMENT)
                .addCategory(Intent.CATEGORY_OPENABLE)
                .setType("image/*")
        }
        try {
            pickResult = result
            @Suppress("DEPRECATION")
            startActivityForResult(intent, REQUEST_PICK_IMAGE)
        } catch (e: RuntimeException) {
            pickResult = null
            result.success(null)
        }
    }

    @Deprecated("Toujours appelée par FlutterActivity")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        @Suppress("DEPRECATION")
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != REQUEST_PICK_APK &&
            requestCode != REQUEST_PICK_IMAGE &&
            requestCode != REQUEST_PICK_DOCUMENT
        ) {
            return
        }
        val chosen = if (resultCode == RESULT_OK) data?.data?.toString() else null
        pickResult?.success(chosen)
        pickResult = null
    }

    override fun onDestroy() {
        fileWorker.shutdown()
        super.onDestroy()
    }

    /** Réponse en attente d'une demande d'autorisation des notifications. */
    private var notificationsResult: MethodChannel.Result? = null

    /**
     * Demande l'autorisation des notifications (Android 13 et suivants),
     * pour que la notification de la bulle soit visible. Répond `true` si
     * elles sont permises.
     */
    private fun requestNotifications(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU ||
            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) ==
            PackageManager.PERMISSION_GRANTED
        ) {
            result.success(BubbleService.notificationsAllowed(this))
            return
        }
        if (notificationsResult != null) {
            result.success(false)
            return
        }
        notificationsResult = result
        requestPermissions(
            arrayOf(Manifest.permission.POST_NOTIFICATIONS),
            REQUEST_NOTIFICATIONS,
        )
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != REQUEST_NOTIFICATIONS) return
        val granted = grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED
        // Publiée avant l'autorisation, la notification n'a pas été montrée.
        if (granted) BubbleService.refreshNotification()
        notificationsResult?.success(granted)
        notificationsResult = null
    }

    /**
     * Propose d'ajouter la tuile au volet (Android 13 et suivants) ; répond
     * `added`, `already`, `refused` ou `unsupported`.
     */
    private fun requestTile(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
            result.success("unsupported")
            return
        }
        val manager = getSystemService(StatusBarManager::class.java)
        if (manager == null) {
            result.success("unsupported")
            return
        }
        var answered = false
        manager.requestAddTileService(
            ComponentName(this, ClipboardTileService::class.java),
            getString(R.string.tile_label),
            Icon.createWithResource(this, R.drawable.ic_tile),
            mainExecutor,
        ) { code ->
            if (answered) return@requestAddTileService
            answered = true
            result.success(
                when (code) {
                    StatusBarManager.TILE_ADD_REQUEST_RESULT_TILE_ADDED -> "added"
                    StatusBarManager.TILE_ADD_REQUEST_RESULT_TILE_ALREADY_ADDED -> "already"
                    StatusBarManager.TILE_ADD_REQUEST_RESULT_TILE_NOT_ADDED -> "refused"
                    else -> "unsupported"
                },
            )
        }
    }

    /** Ouvre le réglage « Afficher par-dessus d'autres applis » de SafeLink. */
    /** Fiche de SafeLink dans les réglages (autorisation de la caméra refusée). */
    /**
     * Ce qui vient d'être copié, d'après la seule description du
     * presse-papiers : le texte n'est pas lu (Android 12 et plus ne montre
     * donc pas « SafeLink a collé… »). Android 12 et plus dit si c'est un
     * lien ; avant, seulement que c'est du texte. `null` : rien, contenu
     * marqué sensible (mot de passe), texte qui n'est pas un lien, ou
     * Android 7 (pas d'heure de copie pour ne pas reproposer le même).
     */
    private fun clipHint(): Map<String, Any>? {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return null
        val clipboard = getSystemService(ClipboardManager::class.java) ?: return null
        return try {
            if (!clipboard.hasPrimaryClip()) return null
            val description = clipboard.primaryClipDescription ?: return null
            if (!description.hasMimeType("text/*")) return null
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
                description.extras?.getBoolean(ClipDescription.EXTRA_IS_SENSITIVE) == true
            ) {
                return null
            }
            val stamp = description.timestamp
            if (stamp <= 0L) return null
            var kind = "text"
            if (description.hasMimeType(ClipDescription.MIMETYPE_TEXT_URILIST)) {
                kind = "link"
            } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                if (description.classificationStatus != ClipDescription.CLASSIFICATION_COMPLETE) {
                    return null
                }
                if (description.getConfidenceScore(TextClassifier.TYPE_URL) < 0.5f) return null
                kind = "link"
            }
            mapOf(
                "kind" to kind,
                "stamp" to stamp,
                "age" to (System.currentTimeMillis() - stamp).coerceAtLeast(0L),
            )
        } catch (e: RuntimeException) {
            null
        }
    }

    private fun openAppSettings(): Boolean =
        try {
            startActivity(
                Intent(
                    Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                    Uri.fromParts("package", packageName, null),
                ),
            )
            true
        } catch (e: RuntimeException) {
            false
        }

    private fun openOverlaySettings(): Boolean {
        if (!BubbleService.supported(this)) return false
        return try {
            startActivity(
                Intent(
                    Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                    Uri.parse("package:$packageName"),
                ),
            )
            true
        } catch (e: RuntimeException) {
            false
        }
    }

    companion object {
        private const val CHANNEL = "com.fasosoft.safelink/share"
        private const val SHORTCUTS_CHANNEL = "com.fasosoft.safelink/shortcuts"

        /**
         * Alias non exporté par lequel le panneau rapide ouvre une
         * vérification en entier.
         */
        const val OPEN_CHECK_ALIAS = "com.fasosoft.safelink.OpenCheck"

        private const val REQUEST_NOTIFICATIONS = 42
        private const val REQUEST_PICK_APK = 43
        private const val APK_CHANNEL = "com.fasosoft.safelink/apk"
        private const val APPS_CHANNEL = "com.fasosoft.safelink/applis"
        private const val REQUEST_PICK_IMAGE = 44
        private const val CAPTURE_CHANNEL = "com.fasosoft.safelink/capture"
        private const val REQUEST_PICK_DOCUMENT = 45
        private const val DOCUMENT_CHANNEL = "com.fasosoft.safelink/document"
        const val COMMUNITY_CHANNEL_ID = "safelink_alertes"
        const val URGENT_CHANNEL_ID = "safelink_urgentes"
        const val TEAM_CHANNEL_ID = "safelink_equipe"
        private val DOCUMENT_NAME = Regex(
            "\\.(pdf|docx?|docm|xlsx?|xlsm|pptx?|pptm|odt|ods|odp|rtf|html?|zip)$",
        )
        private const val OUTGOING_CHANNEL = "com.fasosoft.safelink/outgoing"
        private const val ALERTS_CHANNEL = "com.fasosoft.safelink/arnaques"
        private const val REMINDER_CHANNEL = "com.fasosoft.safelink/rappel"
        private const val UPDATES_CHANNEL = "com.fasosoft.safelink/maj"
    }
}
