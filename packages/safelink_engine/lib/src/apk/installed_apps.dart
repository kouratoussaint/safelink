import 'package:meta/meta.dart';
import 'package:safelink_engine/src/apk/safelink_app.dart';
import 'package:safelink_engine/src/common/signal.dart';
import 'package:safelink_engine/src/common/verdicts.dart';
import 'package:safelink_engine/src/url/brands.dart';

// Vérification des applis installées sur le téléphone (ADR 0024).
//
// Contrairement à un fichier APK reçu, une appli installée dit d'où elle
// vient (magasin ou fichier) et quels pouvoirs sont **réellement actifs**
// (accessibilité, administrateur, notifications, SMS accordés). Rien ne
// quitte le téléphone ; SafeLink voit les réglages et la déclaration de
// l'appli, pas ce qu'elle fait.

/// D'où vient une appli installée.
enum InstallSource {
  /// Google Play.
  playStore,

  /// Magasin d'un fabricant (Samsung, Huawei, Xiaomi, Oppo, Vivo,
  /// Palm Store de Tecno, Infinix et itel, Amazon).
  otherStore,

  /// Fichier installé à la main (reçu par WhatsApp, Xender, Bluetooth,
  /// téléchargé dans le navigateur…), ou origine inconnue.
  outsideStore,
}

/// Magasins reconnus : identifiant Android de l'installeur → nom affiché.
const knownStores = <String, String>{
  'com.android.vending': 'Google Play',
  'com.google.android.feedback': 'Google Play',
  'com.sec.android.app.samsungapps': 'Galaxy Store',
  'com.huawei.appmarket': 'AppGallery',
  'com.xiaomi.market': 'GetApps',
  'com.xiaomi.mipicks': 'GetApps',
  'com.heytap.market': 'App Market',
  'com.oppo.market': 'App Market',
  'com.vivo.appstore': 'V-Appstore',
  'com.transsnet.store': 'Palm Store',
  'com.amazon.venezia': 'Amazon Appstore',
};

/// Ce qu'Android dit d'une appli installée.
@immutable
final class InstalledAppFacts {
  /// Crée la description.
  const new({
    required this.packageName,
    this.label,
    this.versionName,
    this.versionCode,
    this.targetSdk,
    this.minSdk,
    this.sizeBytes,
    this.certificateSha256,
    this.previousCertificatesSha256 = const {},
    this.certificateSubject,
    this.installer,
    this.initiator,
    this.initiatorLabel,
    this.grantedPermissions = const {},
    this.requestedPermissions = const {},
    this.accessibilityEnabled = false,
    this.notificationListenerEnabled = false,
    this.deviceAdminActive = false,
    this.debugCertificate = false,
    this.firstInstalled,
    this.lastUpdated,
  });

  /// Identifiant (`com.wave.personal`).
  final String packageName;

  /// Nom affiché.
  final String? label;

  /// Version lisible.
  final String? versionName;

  /// Numéro de version interne (`versionCode`).
  final int? versionCode;

  /// Version d'Android visée.
  final int? targetSdk;

  /// Version d'Android minimale.
  final int? minSdk;

  /// Taille des fichiers de l'appli (APK et morceaux), en octets.
  final int? sizeBytes;

  /// Empreinte SHA-256 du certificat de signature, en hexadécimal
  /// minuscule ; permet de comparer avec l'appli officielle.
  final String? certificateSha256;

  /// Empreintes SHA-256 des certificats précédents, quand la clé a été
  /// changée (rotation de clé, Android 9+).
  final Set<String> previousCertificatesSha256;

  /// Toutes les empreintes de signature connues de l'appli.
  Set<String> get certificatesSha256 => {
    ?certificateSha256,
    ...previousCertificatesSha256,
  };

  /// Signataire indiqué dans le certificat (`CN=…, O=…`).
  final String? certificateSubject;

  /// Appli qui a installé (`com.android.vending` pour Google Play).
  final String? installer;

  /// Appli qui a lancé l'installation (WhatsApp, navigateur…), Android 11+.
  final String? initiator;

  /// Nom affiché de [initiator], s'il est connu.
  final String? initiatorLabel;

  /// Permissions accordées.
  final Set<String> grantedPermissions;

  /// Permissions déclarées.
  final Set<String> requestedPermissions;

  /// Un service d'accessibilité de l'appli est activé.
  final bool accessibilityEnabled;

  /// L'appli lit les notifications (accès activé).
  final bool notificationListenerEnabled;

  /// L'appli est administrateur du téléphone.
  final bool deviceAdminActive;

  /// Signée avec une clé de débogage.
  final bool debugCertificate;

  /// Première installation.
  final DateTime? firstInstalled;

  /// Dernière mise à jour.
  final DateTime? lastUpdated;

  /// Origine de l'appli.
  InstallSource get source => switch (installer) {
    'com.android.vending' ||
    'com.google.android.feedback' => InstallSource.playStore,
    final String id when knownStores.containsKey(id) =>
      InstallSource.otherStore,
    _ => InstallSource.outsideStore,
  };

  /// Nom du magasin, pour une appli qui vient d'un magasin.
  String? get storeName => knownStores[installer];
}

/// Verdict pour une appli installée.
enum InstalledAppVerdict {
  /// « Dangereuse probable ».
  dangerous('APP_DANGEROUS', RiskLevel.danger),

  /// « Suspecte ».
  suspicious('APP_SUSPICIOUS', RiskLevel.attention),

  /// « À vérifier » : installée hors magasin, ou pouvoir fort actif.
  toCheck('APP_TO_CHECK', RiskLevel.uncertain),

  /// « Rien de suspect ».
  nothingFound('APP_NOTHING_FOUND', RiskLevel.nothingObvious);

  new(this.code, this.level);

  /// Code stable.
  final String code;

  /// Niveau de synthèse.
  final RiskLevel level;
}

/// Codes des indices des applis installées.
abstract final class InstalledAppSignalCodes {
  /// Nom d'une marque, identifiant d'aucune de ses applis officielles.
  static const fakeBrand = 'APP_FAKE_BRAND';

  /// Identifiant ou nom de SafeLink sans la signature de FasoSoft.
  static const fakeSafeLink = 'APP_FAKE_SAFELINK';

  /// Appli officielle SafeLink (identifiant et signature de FasoSoft).
  static const safeLinkOfficial = 'APP_SAFELINK_OFFICIAL';

  /// Identifiant d'une appli officielle, installée hors magasin.
  static const officialOutsideStore = 'APP_OFFICIAL_OUTSIDE_STORE';

  /// Lecture des codes (SMS ou notifications) et contrôle de l'écran actifs.
  static const stealerActive = 'APP_STEALER_ACTIVE';

  /// Service d'accessibilité activé.
  static const accessibilityOn = 'APP_ACCESSIBILITY_ON';

  /// Administrateur du téléphone.
  static const deviceAdminOn = 'APP_DEVICE_ADMIN_ON';

  /// Lecture des SMS accordée.
  static const smsGranted = 'APP_SMS_GRANTED';

  /// Lecture des notifications activée.
  static const notificationsOn = 'APP_NOTIFICATIONS_ON';

  /// Appels accordés.
  static const callsGranted = 'APP_CALLS_GRANTED';

  /// Envoi de SMS accordé.
  static const sendsSmsGranted = 'APP_SENDS_SMS_GRANTED';

  /// Peut installer d'autres applis.
  static const installsApps = 'APP_INSTALLS_APPS';

  /// Clé de débogage.
  static const debugSigned = 'APP_DEBUG_SIGNED';

  /// Installée hors magasin.
  static const outsideStore = 'APP_OUTSIDE_STORE';

  /// Tous les codes, du plus grave au plus léger.
  static const all = <String>[
    fakeSafeLink,
    fakeBrand,
    stealerActive,
    accessibilityOn,
    deviceAdminOn,
    officialOutsideStore,
    smsGranted,
    notificationsOn,
    callsGranted,
    sendsSmsGranted,
    installsApps,
    debugSigned,
    outsideStore,
    safeLinkOfficial,
  ];
}

/// Résultat pour une appli.
@immutable
final class InstalledAppResult {
  /// Crée le résultat.
  const new({
    required this.facts,
    required this.verdict,
    required this.signals,
    this.brand,
  });

  /// Description lue.
  final InstalledAppFacts facts;

  /// Verdict.
  final InstalledAppVerdict verdict;

  /// Indices, du plus grave au plus léger.
  final List<RiskSignal> signals;

  /// Marque dont l'appli porte le nom, si c'est le cas.
  final Brand? brand;
}

/// Rapport complet.
@immutable
final class InstalledAppsReport {
  /// Crée le rapport.
  const new({
    required this.results,
    required this.systemAppsSkipped,
    required this.scannedAt,
  });

  /// Résultats, les plus graves d'abord, puis par nom.
  final List<InstalledAppResult> results;

  /// Applis du système, non examinées.
  final int systemAppsSkipped;

  /// Date de la vérification.
  final DateTime scannedAt;

  /// Résultats d'un verdict.
  List<InstalledAppResult> withVerdict(InstalledAppVerdict verdict) => [
    for (final r in results)
      if (r.verdict == verdict) r,
  ];

  /// Verdict le plus grave du rapport.
  InstalledAppVerdict get worst => results.isEmpty
      ? InstalledAppVerdict.nothingFound
      : results.first.verdict;
}

/// Juge les applis installées.
final class InstalledAppAnalyzer {
  /// Crée l'analyseur.
  new({BrandMatcher? brandMatcher})
    : brandMatcher = brandMatcher ?? BrandMatcher();

  /// Version des règles.
  static const rulesVersion = 'apps-1.0.0';

  /// Marques et applis officielles.
  final BrandMatcher brandMatcher;

  /// Rapport pour [apps] (applis du système déjà retirées).
  InstalledAppsReport report(
    Iterable<InstalledAppFacts> apps, {
    required int systemAppsSkipped,
    required DateTime scannedAt,
  }) {
    final results = [for (final app in apps) analyze(app, now: scannedAt)]
      ..sort((a, b) {
        final byVerdict = a.verdict.index.compareTo(b.verdict.index);
        if (byVerdict != 0) return byVerdict;
        return (a.facts.label ?? a.facts.packageName).toLowerCase().compareTo(
          (b.facts.label ?? b.facts.packageName).toLowerCase(),
        );
      });
    return InstalledAppsReport(
      results: results,
      systemAppsSkipped: systemAppsSkipped,
      scannedAt: scannedAt,
    );
  }

  /// Juge une appli.
  InstalledAppResult analyze(InstalledAppFacts app, {required DateTime now}) {
    final signals = <RiskSignal>[];
    void add(
      String code,
      Severity severity,
      String reason, {
      String? evidence,
      Confidence confidence = Confidence.high,
    }) => signals.add(
      RiskSignal(
        code: code,
        severity: severity,
        confidence: confidence,
        reason: reason,
        source: SignalSource.apkInspection,
        detectedAt: now,
        evidence: evidence,
      ),
    );

    final fromStore = app.source != InstallSource.outsideStore;
    final granted = app.grantedPermissions.contains;
    final readsSms =
        granted('android.permission.READ_SMS') ||
        granted('android.permission.RECEIVE_SMS');
    final overlay = app.requestedPermissions.contains(
      'android.permission.SYSTEM_ALERT_WINDOW',
    );
    // Hors magasin, un pouvoir fort est grave ; depuis un magasin, il est
    // seulement à vérifier (claviers, gestionnaires de mots de passe…).
    final strong = fromStore ? Severity.medium : Severity.high;
    final sensitive = fromStore ? Severity.low : Severity.medium;

    switch (SafeLinkApp.identify(
      packageName: app.packageName,
      label: app.label,
      certificatesSha256: app.certificatesSha256,
    )) {
      case SafeLinkIdentity.official:
        return InstalledAppResult(
          facts: app,
          verdict: InstalledAppVerdict.nothingFound,
          signals: [
            RiskSignal(
              code: InstalledAppSignalCodes.safeLinkOfficial,
              severity: Severity.info,
              confidence: Confidence.high,
              reason:
                  'Appli officielle SafeLink, signée par '
                  '${SafeLinkApp.publisher}.',
              source: SignalSource.apkInspection,
              detectedAt: now,
              evidence: app.packageName,
            ),
          ],
        );
      // Google Play vérifie lui-même la signature : la version du Play
      // Store, signée par Google pour FasoSoft, n'est pas une copie.
      case SafeLinkIdentity.copy when app.source != InstallSource.playStore:
        add(
          InstalledAppSignalCodes.fakeSafeLink,
          Severity.high,
          'Porte l’identifiant de SafeLink, mais n’est pas signée par '
          '${SafeLinkApp.publisher} : c’est une fausse copie de SafeLink.',
          evidence: app.packageName,
        );
      case SafeLinkIdentity.impostor:
        add(
          InstalledAppSignalCodes.fakeSafeLink,
          fromStore ? Severity.medium : Severity.high,
          'Se présente comme SafeLink, mais ce n’est pas l’appli de '
          '${SafeLinkApp.publisher} : la vraie a l’identifiant '
          '${SafeLinkApp.packageName}.',
          evidence: app.packageName,
        );
      case SafeLinkIdentity.copy ||
          SafeLinkIdentity.unreadableSignature ||
          SafeLinkIdentity.other:
        break;
    }

    final brand = _brandOf(app);
    if (brand != null && brand.androidApps.isNotEmpty) {
      if (brand.isOfficialAndroidApp(app.packageName)) {
        final signature = brand.signatureOf(
          app.packageName,
          app.certificatesSha256,
        );
        if (signature == SignatureCheck.different &&
            app.source != InstallSource.playStore) {
          // Google Play vérifie lui-même la signature : un écart avec
          // nos données viendrait d'un changement de clé, pas d'une copie.
          add(
            InstalledAppSignalCodes.fakeBrand,
            fromStore ? Severity.medium : Severity.high,
            'Porte l’identifiant de l’appli officielle ${brand.name}, mais '
            'n’est pas signée par ${brand.name} : c’est une copie modifiée, '
            'qui peut voler vos codes.',
            evidence: app.packageName,
          );
        } else if (signature == SignatureCheck.official) {
          // Même certificat que l'appli officielle : elle vient de la
          // marque, même installée depuis un fichier.
        } else if (!fromStore) {
          add(
            InstalledAppSignalCodes.officialOutsideStore,
            Severity.medium,
            'Porte l’identifiant de l’appli officielle ${brand.name}, mais '
            'n’a pas été installée depuis un magasin d’applis : c’est '
            'peut-être une copie modifiée.',
            evidence: brand.name,
            confidence: Confidence.medium,
          );
        }
      } else if (app.label case final label?
          when brandMatcher.namesOnly(brand, label)) {
        add(
          InstalledAppSignalCodes.fakeBrand,
          fromStore ? Severity.medium : Severity.high,
          'Se présente comme l’appli ${brand.name}, mais son identifiant '
          '(${app.packageName}) n’est celui d’aucune appli officielle '
          '${brand.name}.',
          evidence: app.packageName,
        );
      }
    }
    if ((readsSms || app.notificationListenerEnabled) &&
        (app.accessibilityEnabled || overlay) &&
        !fromStore) {
      add(
        InstalledAppSignalCodes.stealerActive,
        Severity.high,
        'Peut lire vos codes de confirmation et agir sur l’écran à votre '
        'place : c’est ainsi que les fausses applis vident les comptes de '
        'mobile money.',
      );
    }
    if (app.accessibilityEnabled) {
      add(
        InstalledAppSignalCodes.accessibilityOn,
        strong,
        'Son accessibilité est activée : elle voit tout l’écran et peut '
        'toucher à votre place. Vérifiez que c’est bien vous qui l’avez '
        'voulu.',
      );
    }
    if (app.deviceAdminActive) {
      add(
        InstalledAppSignalCodes.deviceAdminOn,
        strong,
        'Elle est administrateur du téléphone : elle peut le verrouiller et '
        'empêcher qu’on la supprime.',
      );
    }
    if (readsSms) {
      add(
        InstalledAppSignalCodes.smsGranted,
        sensitive,
        'Elle a le droit de lire vos SMS, donc vos codes de confirmation.',
      );
    }
    if (app.notificationListenerEnabled) {
      add(
        InstalledAppSignalCodes.notificationsOn,
        sensitive,
        'Elle lit vos notifications, y compris les messages et les codes.',
      );
    }
    if (!fromStore) {
      if (granted('android.permission.CALL_PHONE')) {
        add(
          InstalledAppSignalCodes.callsGranted,
          Severity.medium,
          'Elle a le droit de passer des appels et de composer des codes '
          '(*144#…).',
        );
      }
      if (granted('android.permission.SEND_SMS')) {
        add(
          InstalledAppSignalCodes.sendsSmsGranted,
          Severity.medium,
          'Elle a le droit d’envoyer des SMS.',
        );
      }
      if (app.requestedPermissions.contains(
        'android.permission.REQUEST_INSTALL_PACKAGES',
      )) {
        add(
          InstalledAppSignalCodes.installsApps,
          Severity.low,
          'Elle peut proposer d’installer d’autres applis.',
        );
      }
      if (app.debugCertificate) {
        add(
          InstalledAppSignalCodes.debugSigned,
          Severity.medium,
          'Signée avec une clé d’essai, qu’aucune vraie entreprise n’utilise '
          'pour ses applis.',
        );
      }
      add(
        InstalledAppSignalCodes.outsideStore,
        Severity.low,
        switch (app.initiatorLabel) {
          final String via =>
            'Installée depuis un fichier, via $via, et non depuis un magasin '
                'd’applis : personne ne l’a vérifiée avant vous.',
          null =>
            'Installée depuis un fichier, et non depuis un magasin '
                'd’applis : personne ne l’a vérifiée avant vous.',
        },
        evidence: app.initiatorLabel,
      );
    }

    const order = InstalledAppSignalCodes.all;
    signals.sort((a, b) {
      final bySeverity = b.severity.index.compareTo(a.severity.index);
      if (bySeverity != 0) return bySeverity;
      return order.indexOf(a.code).compareTo(order.indexOf(b.code));
    });

    final high = signals.any((s) => s.severity == Severity.high);
    final medium = signals.any((s) => s.severity == Severity.medium);
    final verdict = high
        ? InstalledAppVerdict.dangerous
        : medium && !fromStore
        ? InstalledAppVerdict.suspicious
        : medium || !fromStore
        ? InstalledAppVerdict.toCheck
        : InstalledAppVerdict.nothingFound;
    return InstalledAppResult(
      facts: app,
      verdict: verdict,
      signals: signals,
      brand: brand,
    );
  }

  /// Marque dont l'appli porte l'identifiant officiel, sinon le nom.
  Brand? _brandOf(InstalledAppFacts app) {
    for (final brand in brandMatcher.registry.brands) {
      if (brand.isOfficialAndroidApp(app.packageName)) return brand;
    }
    final label = app.label;
    if (label == null || label.trim().isEmpty) return null;
    final brands = brandMatcher.brandsMentionedIn(label).toList()
      ..sort((a, b) => a.id.compareTo(b.id));
    return brands.isEmpty ? null : brands.first;
  }
}
