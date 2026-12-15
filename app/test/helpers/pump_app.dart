import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:safelink/app/app.dart';
import 'package:safelink/core/platform/platform_features.dart';
import 'package:safelink/core/settings/expert_mode_controller.dart';
import 'package:safelink/core/settings/preferences.dart';
import 'package:safelink/core/speech/speaker.dart';
import 'package:safelink/core/speech/verdict_sound.dart';
import 'package:safelink/core/speech/voice.dart';
import 'package:safelink/features/account/apple_auth.dart';
import 'package:safelink/features/account/avatar.dart';
import 'package:safelink/features/account/google_auth.dart';
import 'package:safelink/features/admin/content_image.dart';
import 'package:safelink/features/ai/ai_advice.dart';
import 'package:safelink/features/analysis/analysis_service.dart';
import 'package:safelink/features/apk/apk_check.dart';
import 'package:safelink/features/apps/apps_reminder.dart';
import 'package:safelink/features/apps/apps_scan.dart';
import 'package:safelink/features/capture/capture_reader.dart';
import 'package:safelink/features/community/account_session.dart';
import 'package:safelink/features/community/community_api.dart';
import 'package:safelink/features/community/photo_redaction.dart';
import 'package:safelink/features/community/push_alerts.dart';
import 'package:safelink/features/data/reference_data.dart';
import 'package:safelink/features/document/document_check.dart';
import 'package:safelink/features/feedback/crash_report.dart';
import 'package:safelink/features/feedback/feedback_mail.dart';
import 'package:safelink/features/history/history_controller.dart';
import 'package:safelink/features/history/history_store.dart';
import 'package:safelink/features/home/copied_hint.dart';
import 'package:safelink/features/install/install_offer.dart';
import 'package:safelink/features/install/install_sheet.dart';
import 'package:safelink/features/onboarding/onboarding_controller.dart';
import 'package:safelink/features/online/online_checker.dart';
import 'package:safelink/features/online/online_controller.dart';
import 'package:safelink/features/online/page_preview.dart';
import 'package:safelink/features/online/short_links.dart';
import 'package:safelink/features/online/transports.dart';
import 'package:safelink/features/results/share_card.dart';
import 'package:safelink/features/scanner/scanner_screen.dart';
import 'package:safelink/features/share/share_source.dart';
import 'package:safelink/features/share/shortcuts.dart';
import 'package:safelink/features/tips/scam_alerts.dart';
import 'package:safelink/features/tips/scam_notifications.dart';
import 'package:safelink/features/update/update_offer.dart';
import 'package:safelink/features/update/update_platform.dart';
import 'package:safelink_engine/safelink_engine.dart' show DataBundle;
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_ai.dart';
import 'fake_apk.dart';
import 'fake_apps.dart';
import 'fake_apps_reminder.dart';
import 'fake_capture.dart';
import 'fake_document.dart';
import 'fake_google.dart';
import 'fake_online.dart';
import 'fake_outgoing.dart';
import 'fake_qr_scanner.dart';
import 'fake_scam_alerts.dart';
import 'fake_share.dart';
import 'fake_shortcuts.dart';
import 'fake_speaker.dart';
import 'fake_updates.dart';
import 'fake_verdict_feedback.dart';
import 'fake_voice.dart';

/// Taille de référence des maquettes (cahier des charges, §4).
const referenceSize = Size(393, 852);

/// Démarre l'application complète dans un environnement de test isolé.
///
/// [preferences] initialise les réglages enregistrés, [size] la taille de
/// l'écran et [textScale] le grossissement du texte (accessibilité). Sauf
/// si [onboarded] est faux, la présentation de première ouverture est
/// considérée comme déjà vue. L'analyse se fait par défaut sans isolat, de
/// façon synchrone : [analysisService] permet de la remplacer ; les
/// vérifications en ligne sont simulées ([onlineChecker], sans connexion par
/// défaut) et désactivées sauf choix contraire ([online] ; `null` : rien
/// d'enregistré, comme à l'installation, donc activées) ; les services
/// Google sont désactivés sauf si [googleKey] est fournie. Le mode expert
/// est actif sauf si [expert] est faux : les tests de contenu voient ainsi
/// toutes les explications ; la lecture à voix haute est simulée
/// ([speaker]), comme les enregistrements en langue nationale
/// ([voicePlayer], [voiceRecordings] ; aucun par défaut). L'historique
/// est gardé en mémoire ([historyBackend]). Les partages venus d'autres
/// applications sont simulés ([shareSource], aucun par défaut). Les
/// fichiers APK sont simulés ([apkPlatform]), comme la
/// lecture des captures ([capturePlatform], [captureQrReader]) et le
/// partage d'une image vers une autre appli ([outgoingShare]). Sans
/// [contactAddress], les boutons qui écrivent un e-mail restent cachés.
/// [referenceData] : données de référence reçues (aucune par défaut) ;
/// [now] : heure utilisée pour juger de leur fraîcheur. [github] répond à
/// la place de GitHub (rien de publié par défaut), [dataPublicKey]
/// remplace la clé des fichiers signés. Mises à jour : version installée
/// sans canal par défaut ([installedBuild]), Android et téléchargement
/// simulés ([updatePlatform], [updateDownloader], [updateHasher]).
Future<SharedPreferences> pumpSafeLinkApp(
  WidgetTester tester, {
  Map<String, Object> preferences = const {},
  Size size = referenceSize,
  double textScale = 1,
  bool onboarded = true,
  OnlineChoice? online = OnlineChoice.disabled,
  AnalysisService? analysisService,
  OnlineChecker? onlineChecker,
  String googleKey = '',
  PagePreviewClient? pagePreviewClient,
  bool expert = true,
  Speaker? speaker,
  VoicePlayer? voicePlayer,
  VerdictFeedback? verdictFeedback,
  VoiceRecordings? voiceRecordings,
  Map<String, String>? frenchClips,
  ShortLinkResolver? shortLinks,
  HistoryBackend? historyBackend,
  ShareSource? shareSource,
  ShortcutsPlatform? shortcuts,
  CopiedClipSource? copiedClips,
  String? nativeCrash,
  FakeQrScanner? qrScanner,
  ApkPlatform? apkPlatform,
  DocumentPlatform? documentPlatform,
  CommunityTransport? communityTransport,
  PhotoRedactor? photoRedactor,
  Future<Uint8List> Function(Uint8List)? avatarProcessor,
  Future<Uint8List> Function(Uint8List)? contentImageProcessor,
  SessionVault? sessionVault,
  GoogleAuth? googleAuth,
  AppleAuth? appleAuth,
  Set<String> serverAuthProviders = const {'email', 'google'},
  AppsPlatform? appsPlatform,
  AiTransport? aiTransport,
  String aiRelayUrl = '',
  DateTime Function()? appsClock,
  CapturePlatform? capturePlatform,
  QrImageReader? captureQrReader,
  OutgoingSharePlatform? outgoingShare,
  String? contactAddress,
  DataBundle? referenceData,
  DateTime? now,
  ScamAlertsPlatform? scamAlerts,
  FakeAppsReminder? appsReminder,
  HttpReply Function(Uri uri)? github,
  String? dataPublicKey,
  InstalledBuild? installedBuild,
  UpdatePlatform? updatePlatform,
  UpdateDownloader? updateDownloader,
  PlatformFeatures? platformFeatures,
  BrowserInfo? browser,
  bool Function(Uri)? installOpener,
  Future<String> Function(String path)? updateHasher,
}) async {
  resetCrashPrompt();
  resetInstallPrompt();
  SharedPreferences.setMockInitialValues({
    if (onboarded) OnboardingController.storageKey: true,
    if (online != null) OnlineChoiceController.storageKey: online.name,
    if (expert) ExpertModeController.storageKey: true,
    ...preferences,
  });
  PackageInfo.setMockInitialValues(
    appName: 'SafeLink',
    packageName: 'com.fasosoft.safelink',
    version: '0.0.1',
    buildNumber: '1',
    buildSignature: '',
  );
  final prefs = await SharedPreferences.getInstance();

  tester.view
    ..physicalSize = size * tester.view.devicePixelRatio
    ..platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        analysisServiceProvider.overrideWithValue(
          analysisService ??
              DeviceAnalysisService(
                checker: onlineChecker ?? offlineChecker(),
                shortLinks: shortLinks,
                useIsolates: false,
              ),
        ),
        googleApiKeyProvider.overrideWithValue(googleKey),
        // Pas d'avis de l'IA sauf demande, jamais de vraie connexion.
        aiRelayUrlProvider.overrideWithValue(aiRelayUrl),
        aiTransportProvider.overrideWithValue(aiTransport ?? FakeAiTransport()),
        aiClockProvider.overrideWithValue(() => DateTime(2026, 12, 7, 15, 32)),
        speakerProvider.overrideWithValue(speaker ?? FakeSpeaker()),
        voicePlayerProvider.overrideWithValue(voicePlayer ?? FakeVoicePlayer()),
        verdictFeedbackProvider.overrideWithValue(
          verdictFeedback ?? FakeVerdictFeedback(),
        ),
        frenchClipsProvider.overrideWith(
          (ref) async => frenchClips ?? const {},
        ),
        voiceRecordingsProvider.overrideWith(
          (ref) async => voiceRecordings ?? VoiceRecordings.empty,
        ),
        pagePreviewClientProvider.overrideWithValue(pagePreviewClient),
        historyBackendProvider.overrideWithValue(
          historyBackend ?? MemoryHistoryBackend(),
        ),
        shareSourceProvider.overrideWithValue(shareSource ?? FakeShareSource()),
        shortcutsProvider.overrideWithValue(shortcuts ?? FakeShortcuts()),
        // Rien de copié sauf demande : pas de bandeau « lien copié ».
        copiedClipSourceProvider.overrideWithValue(
          copiedClips ?? FakeCopiedClips(),
        ),
        // Pas d'arrêt d'Android sauf demande.
        nativeCrashSourceProvider.overrideWithValue(
          FakeNativeCrash(nativeCrash),
        ),
        // Jamais la vraie caméra dans les tests.
        qrScannerViewProvider.overrideWithValue(
          (qrScanner ?? FakeQrScanner()).build,
        ),
        apkPlatformProvider.overrideWithValue(apkPlatform ?? FakeApkPlatform()),
        documentPlatformProvider.overrideWithValue(
          documentPlatform ?? FakeDocumentPlatform(),
        ),
        documentIsolateProvider.overrideWithValue(false),
        // Sans serveur simulé, pas de signalements : jamais d'appel réseau
        // pendant les tests.
        communityEnabledProvider.overrideWithValue(communityTransport != null),
        if (communityTransport != null)
          communityTransportProvider.overrideWithValue(communityTransport),
        // Captures des signalements : rendues telles quelles par défaut.
        photoRedactorProvider.overrideWithValue(
          photoRedactor ?? (capture) async => capture.image,
        ),
        avatarProcessorProvider.overrideWithValue(
          avatarProcessor ?? (bytes) async => bytes,
        ),
        contentImageProcessorProvider.overrideWithValue(
          contentImageProcessor ?? (bytes) async => bytes,
        ),
        sessionVaultProvider.overrideWithValue(
          sessionVault ?? MemorySessionVault(),
        ),
        pushPlatformProvider.overrideWithValue(const NoPushPlatform()),
        googleAuthProvider.overrideWithValue(
          googleAuth ?? const NoGoogleAuth(),
        ),
        appleAuthProvider.overrideWithValue(appleAuth ?? const NoAppleAuth()),
        serverAuthProvidersProvider.overrideWithValue(
          AsyncData(serverAuthProviders),
        ),
        appsPlatformProvider.overrideWithValue(
          appsPlatform ?? FakeAppsPlatform(),
        ),
        appsClockProvider.overrideWithValue(
          appsClock ?? () => DateTime(2026, 12, 3, 22),
        ),
        capturePlatformProvider.overrideWithValue(
          capturePlatform ?? FakeCapturePlatform(),
        ),
        captureQrReaderProvider.overrideWithValue(
          captureQrReader ?? fakeQrReader(),
        ),
        outgoingShareProvider.overrideWithValue(
          outgoingShare ?? FakeOutgoingShare(),
        ),
        contactAddressProvider.overrideWithValue(contactAddress),
        referenceDataProvider.overrideWith(
          () => FixedReferenceData(referenceData),
        ),
        nowProvider.overrideWithValue(() => now ?? DateTime.now()),
        scamAlertsPlatformProvider.overrideWithValue(
          scamAlerts ?? FakeScamAlerts(),
        ),
        appsReminderPlatformProvider.overrideWithValue(
          appsReminder ?? FakeAppsReminder(),
        ),
        // Jamais de vrai téléchargement des données de référence.
        dataTransportProvider.overrideWithValue(
          FakeHttpTransport(
            github ?? (_) => HttpReply(404, 'text/html', Uint8List(0)),
          ),
        ),
        if (dataPublicKey != null)
          dataPublicKeyProvider.overrideWithValue(dataPublicKey),
        installedBuildProvider.overrideWithValue(
          installedBuild ??
              const InstalledBuild(
                channel: UpdateChannel.none,
                revision: '',
                commitTime: 0,
              ),
        ),
        updatePlatformProvider.overrideWithValue(
          updatePlatform ?? FakeUpdatePlatform(),
        ),
        updateDownloaderProvider.overrideWithValue(
          updateDownloader ?? FakeUpdateDownloader(),
        ),
        updateHasherProvider.overrideWithValue(
          updateHasher ?? (_) async => testArm64Sha256,
        ),
        // Système simulé (SafeLink Web, par exemple).
        if (platformFeatures != null)
          platformFeaturesProvider.overrideWithValue(platformFeatures),
        // Navigateur simulé (guide d'installation de SafeLink Web).
        if (browser != null) browserInfoProvider.overrideWithValue(browser),
        installOpenerProvider.overrideWithValue(installOpener ?? (_) => true),
        siteAddressProvider.overrideWithValue(
          'https://fasosoft.com/projets/safelink/app/',
        ),
      ],
      child: const SafeLinkApp(),
    ),
  );
  await tester.pumpAndSettle();
  return prefs;
}

/// Trouve le titre de la barre d'application courante.
Finder appBarTitle(String text) =>
    find.descendant(of: find.byType(AppBar), matching: find.text(text));

/// Touche une destination de la barre de navigation par son libellé.
Future<void> tapDestination(WidgetTester tester, String label) async {
  await tester.tap(
    find.descendant(of: find.byType(NavigationBar), matching: find.text(label)),
  );
  await tester.pumpAndSettle();
}

/// Rubriques des Paramètres.
abstract final class SettingsSection {
  static const checks = 'Vérifications';
  static const display = 'Voix et affichage';
  static const notifications = 'Notifications';
  static const shortcuts = 'Raccourcis';
  static const data = 'Mes données';
  static const info = 'Aide et informations';
}

/// Ouvre l'onglet Paramètres, puis la rubrique [section] (voir
/// [SettingsSection]).
Future<void> openSettings(WidgetTester tester, [String? section]) async {
  await tapDestination(tester, 'Paramètres');
  if (section == null) return;
  final row = find.text(section);
  // Liste construite au fil du défilement : sur un petit écran, la rubrique
  // n'existe qu'une fois atteinte.
  if (row.evaluate().isEmpty) {
    await tester.scrollUntilVisible(
      row,
      200,
      scrollable: find
          .descendant(
            of: find.byType(ListView).last,
            matching: find.byType(Scrollable),
          )
          .first,
    );
  }
  await tester.ensureVisible(row);
  await tester.pumpAndSettle();
  await tester.tap(row);
  await tester.pumpAndSettle();
}

/// Ouvre « Mon compte » et se connecte avec [email] et un mot de passe.
Future<void> signInAccount(
  WidgetTester tester, {
  String email = 'admin@fasosoft.com',
  String password = 'motdepasse',
}) async {
  await openSettings(tester);
  await tester.tap(find.text('Se connecter ou créer un compte'));
  await tester.pumpAndSettle();
  await tester.enterText(find.byType(TextField).at(0), email);
  await tester.enterText(find.byType(TextField).at(1), password);
  await tester.tap(find.widgetWithText(FilledButton, 'Se connecter'));
  await tester.pumpAndSettle();
}

/// Ouvre « À propos » depuis les paramètres.
Future<void> openAbout(WidgetTester tester) async {
  await openSettings(tester, SettingsSection.info);
  await tester.ensureVisible(find.text('À propos de SafeLink'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('À propos de SafeLink'));
  await tester.pumpAndSettle();
}

/// Données de référence fixées pour un test ; aucune mise à jour.
class FixedReferenceData extends ReferenceDataController {
  new(this.bundle);

  final DataBundle? bundle;

  @override
  Future<DataBundle?> build() async => bundle;

  @override
  Future<void> refreshIfDue({DateTime? now}) async {}
}

/// Presse-papiers d'essai : la copie décrite par [clip].
class FakeCopiedClips implements CopiedClipSource {
  new([this.clip]);

  CopiedClip? clip;
  int peeks = 0;

  @override
  Future<CopiedClip?> peek() async {
    peeks++;
    return clip;
  }
}

/// Rapport laissé par un arrêt d'Android, rendu une seule fois.
class FakeNativeCrash implements NativeCrashSource {
  new(this.text);

  String? text;

  @override
  Future<String?> take() async {
    final out = text;
    text = null;
    return out;
  }
}
