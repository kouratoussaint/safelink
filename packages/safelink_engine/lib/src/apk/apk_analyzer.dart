import 'package:meta/meta.dart';
import 'package:safelink_engine/src/apk/safelink_app.dart';
import 'package:safelink_engine/src/common/analysis.dart';
import 'package:safelink_engine/src/common/content_type.dart';
import 'package:safelink_engine/src/common/notes.dart';
import 'package:safelink_engine/src/common/signal.dart';
import 'package:safelink_engine/src/common/verdicts.dart';
import 'package:safelink_engine/src/url/brands.dart';

/// Ce que le téléphone a lu d'un fichier APK, sans l'installer (Android
/// `PackageManager.getPackageArchiveInfo`).
///
/// Seule la description déclarée de l'appli est connue : son code n'est
/// jamais exécuté ni examiné.
@immutable
final class ApkFacts {
  /// Crée la description d'un APK.
  const new({
    required this.packageName,
    this.label,
    this.fileName,
    this.versionName,
    this.targetSdk,
    this.permissions = const {},
    this.accessibilityService = false,
    this.notificationListener = false,
    this.deviceAdmin = false,
    this.certificateSha256,
    this.debugCertificate = false,
    this.sizeBytes,
  });

  /// Identifiant de l'appli (`com.exemple.appli`).
  final String packageName;

  /// Nom affiché sous l'icône.
  final String? label;

  /// Nom du fichier reçu.
  final String? fileName;

  /// Version annoncée.
  final String? versionName;

  /// Version d'Android visée par l'appli.
  final int? targetSdk;

  /// Permissions demandées (`android.permission.READ_SMS`…).
  final Set<String> permissions;

  /// Déclare un service d'accessibilité : peut lire l'écran et toucher à
  /// la place de l'utilisateur.
  final bool accessibilityService;

  /// Déclare un lecteur de notifications.
  final bool notificationListener;

  /// Déclare un administrateur de l'appareil.
  final bool deviceAdmin;

  /// Empreinte SHA-256 du certificat de signature, en hexadécimal ; absente
  /// si le téléphone n'a pas pu la lire.
  final String? certificateSha256;

  /// Signée avec une clé de débogage (« Android Debug »).
  final bool debugCertificate;

  /// Taille du fichier, en octets.
  final int? sizeBytes;
}

/// Codes stables des indices d'un APK.
abstract final class ApkSignalCodes {
  /// Fichier venu d'ailleurs que le Play Store : personne ne l'a vérifié.
  static const notFromStore = 'APK_NOT_FROM_STORE';

  /// Le nom de l'appli ou du fichier cite une marque connue.
  static const brandName = 'APK_BRAND_NAME';

  /// Appli officielle SafeLink : identifiant et signature de FasoSoft.
  static const safeLinkOfficial = 'APK_SAFELINK_OFFICIAL';

  /// Identifiant ou nom de SafeLink sans la signature de FasoSoft : fausse
  /// copie de SafeLink.
  static const fakeSafeLink = 'APK_FAKE_SAFELINK';

  /// L'appli porte le nom d'une marque dont SafeLink connaît les applis
  /// officielles, mais n'en a pas l'identifiant : c'est une fausse appli.
  static const fakeBrandApp = 'APK_FAKE_BRAND_APP';

  /// Lit ou reçoit les SMS (codes de confirmation).
  static const readsSms = 'APK_READS_SMS';

  /// Envoie des SMS.
  static const sendsSms = 'APK_SENDS_SMS';

  /// Service d'accessibilité.
  static const accessibility = 'APK_ACCESSIBILITY';

  /// Lecteur de notifications.
  static const notifications = 'APK_NOTIFICATIONS';

  /// Affichage par-dessus les autres applis.
  static const overlay = 'APK_OVERLAY';

  /// Administrateur de l'appareil.
  static const deviceAdmin = 'APK_DEVICE_ADMIN';

  /// Installe d'autres applis.
  static const installsApps = 'APK_INSTALLS_APPS';

  /// Passe des appels et compose des codes USSD.
  static const calls = 'APK_CALLS';

  /// Lit les contacts.
  static const contacts = 'APK_CONTACTS';

  /// Signée avec une clé de débogage.
  static const debugSigned = 'APK_DEBUG_SIGNED';

  /// Vise une version d'Android très ancienne, pour obtenir ses
  /// permissions sans les demander.
  static const oldTarget = 'APK_OLD_TARGET';

  /// Combinaison typique des applis qui volent l'argent mobile : lecture
  /// des codes (SMS ou notifications) et contrôle de l'écran (accessibilité
  /// ou fenêtres par-dessus).
  static const stealerPattern = 'APK_STEALER_PATTERN';

  /// Pouvoirs de l'appli, dans l'ordre d'affichage.
  static const capabilities = <String>[
    stealerPattern,
    accessibility,
    readsSms,
    deviceAdmin,
    notifications,
    overlay,
    calls,
    installsApps,
    sendsSms,
    contacts,
  ];

  /// Tous les codes, dans l'ordre d'affichage : les pouvoirs, puis les
  /// indices sur l'origine du fichier.
  static const all = <String>[
    fakeSafeLink,
    fakeBrandApp,
    ...capabilities,
    brandName,
    debugSigned,
    oldTarget,
    notFromStore,
    safeLinkOfficial,
  ];
}

/// Codes stables des gestes conseillés.
abstract final class ApkActionCodes {
  /// Ne pas installer.
  static const doNotInstall = 'APK_DO_NOT_INSTALL';

  /// Supprimer le fichier reçu.
  static const deleteFile = 'APK_DELETE_FILE';

  /// Installer l'appli officielle depuis le Play Store.
  static const useStore = 'APK_USE_STORE';

  /// Déjà installée : désinstaller et changer ses codes secrets.
  static const ifInstalled = 'APK_IF_INSTALLED';

  /// Prévenir l'expéditeur.
  static const warnSender = 'APK_WARN_SENDER';

  /// Appli officielle SafeLink : elle peut être installée ou gardée.
  static const keepSafeLink = 'APK_KEEP_SAFELINK';

  /// Tous les codes.
  static const all = <String>[
    doNotInstall,
    deleteFile,
    useStore,
    ifInstalled,
    warnSender,
    keepSafeLink,
  ];
}

/// Codes stables des limites.
abstract final class ApkLimitationCodes {
  /// Le code de l'appli n'est pas examiné.
  static const declaredOnly = 'APK_DECLARED_ONLY';

  /// La signature n'est pas comparée à celle de l'appli officielle.
  static const noOfficialSignature = 'APK_NO_OFFICIAL_SIGNATURE';

  /// Le fichier n'a pas pu être lu.
  static const unreadable = 'APK_UNREADABLE';
}

/// Résultat de l'examen d'un APK.
final class ApkAnalysisResult extends AnalysisResult {
  /// Crée un résultat ; utilisé par [ApkAnalyzer].
  new({
    required this.verdict,
    required this.confidence,
    required super.signals,
    required super.limitations,
    required super.recommendedActions,
    required super.analyzedAt,
    required super.rulesVersion,
    this.facts,
    this.brand,
  }) : super(
         contentType: ContentType.apk,
         processing: Processing.localOnly,
         privacyImpact: PrivacyImpact.stayedOnDevice,
       );

  /// Verdict.
  final ApkVerdict verdict;

  /// Confiance dans le verdict.
  final Confidence confidence;

  /// Description lue ; absente si le fichier est illisible.
  final ApkFacts? facts;

  /// Marque citée par le nom de l'appli ou du fichier.
  final Brand? brand;

  /// Codes des pouvoirs relevés, dans l'ordre d'affichage.
  List<String> get capabilities => [
    for (final code in ApkSignalCodes.capabilities)
      if (signals.any((s) => s.code == code)) code,
  ];

  @override
  RiskLevel get level => verdict.level;
}

/// Examine la description d'un APK (règles `apk-1.2.0`).
///
/// - `OFFICIAL_SAFELINK_APK` : identifiant de SafeLink et signature de
///   FasoSoft ; un identifiant ou un nom de SafeLink sans cette signature
///   est une fausse copie (`HIGH_RISK_APK`).
/// - `HIGH_RISK_APK` : un pouvoir fort (accessibilité, lecture des SMS,
///   administrateur de l'appareil, combinaison typique des voleurs d'argent
///   mobile), une fausse appli de marque (son nom est celui d'une marque
///   dont les applis officielles sont connues, mais pas son identifiant),
///   ou une marque citée avec un pouvoir moyen.
/// - `SUSPICIOUS_APK` : un pouvoir moyen, une marque citée, une signature
///   de débogage ou une version d'Android visée très ancienne.
/// - `CAUTION_APK` : rien de tout cela ; l'appli reste un fichier venu
///   d'ailleurs que le Play Store.
/// - `INVALID_APK` : description absente (fichier illisible).
final class ApkAnalyzer
    implements ContentAnalyzer<ApkFacts?, ApkAnalysisResult> {
  /// Crée l'analyseur ; [brandMatcher] repère les marques citées.
  new({BrandMatcher? brandMatcher})
    : brandMatcher = brandMatcher ?? BrandMatcher();

  /// Version des règles.
  static const rulesVersion = 'apk-1.2.0';

  /// En dessous de cette version d'Android visée (6.0), une appli obtient
  /// ses permissions à l'installation, sans les demander.
  static const minTargetSdk = 23;

  /// Repère les marques citées.
  final BrandMatcher brandMatcher;

  @override
  ContentType get contentType => ContentType.apk;

  @override
  ApkAnalysisResult analyze(ApkFacts? facts, AnalysisContext context) {
    final now = context.now();
    if (facts == null) {
      return ApkAnalysisResult(
        verdict: ApkVerdict.invalidApk,
        confidence: Confidence.high,
        signals: const [],
        limitations: [
          Limitation(
            code: ApkLimitationCodes.unreadable,
            description:
                'Ce fichier n’est pas une appli Android lisible : il est '
                'abîmé, incomplet ou d’un autre type.',
          ),
        ],
        recommendedActions: [_deleteFile()],
        analyzedAt: now,
        rulesVersion: rulesVersion,
      );
    }

    final signals = <RiskSignal>[];
    void add(
      String code,
      Severity severity,
      String reason, {
      Confidence confidence = Confidence.high,
      String? evidence,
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

    final self = SafeLinkApp.identify(
      packageName: facts.packageName,
      label: facts.label,
      certificatesSha256: [?facts.certificateSha256],
    );
    if (self == SafeLinkIdentity.official) return _officialSafeLink(facts, now);
    switch (self) {
      case SafeLinkIdentity.copy:
        add(
          ApkSignalCodes.fakeSafeLink,
          Severity.high,
          'Porte l’identifiant de SafeLink (${facts.packageName}), mais '
          'n’est pas signée par ${SafeLinkApp.publisher} : c’est une fausse '
          'copie de SafeLink, qui peut voler vos codes.',
          evidence: facts.packageName,
        );
      case SafeLinkIdentity.impostor:
        add(
          ApkSignalCodes.fakeSafeLink,
          Severity.high,
          'Se présente comme SafeLink, mais ce n’est pas l’appli de '
          '${SafeLinkApp.publisher} : la vraie a l’identifiant '
          '${SafeLinkApp.packageName}.',
          evidence: facts.packageName,
        );
      case SafeLinkIdentity.unreadableSignature:
        add(
          ApkSignalCodes.fakeSafeLink,
          Severity.medium,
          'Porte l’identifiant de SafeLink, mais sa signature n’a pas pu '
          'être lue : SafeLink ne peut pas vérifier qu’elle vient de '
          '${SafeLinkApp.publisher}.',
          confidence: Confidence.medium,
          evidence: facts.packageName,
        );
      case SafeLinkIdentity.official || SafeLinkIdentity.other:
        break;
    }

    final has = facts.permissions.contains;
    final readsSms =
        has('android.permission.READ_SMS') ||
        has('android.permission.RECEIVE_SMS');
    final overlay = has('android.permission.SYSTEM_ALERT_WINDOW');

    if ((readsSms || facts.notificationListener) &&
        (facts.accessibilityService || overlay)) {
      add(
        ApkSignalCodes.stealerPattern,
        Severity.high,
        'Peut lire vos codes de confirmation et agir sur l’écran à votre '
        'place : c’est ainsi que les fausses applis vident les comptes de '
        'mobile money.',
      );
    }
    if (facts.accessibilityService) {
      add(
        ApkSignalCodes.accessibility,
        Severity.high,
        'Demande l’accessibilité : elle pourrait voir tout l’écran et '
        'toucher à votre place.',
      );
    }
    if (readsSms) {
      add(
        ApkSignalCodes.readsSms,
        Severity.high,
        'Peut lire vos SMS, donc vos codes de confirmation.',
      );
    }
    if (facts.deviceAdmin) {
      add(
        ApkSignalCodes.deviceAdmin,
        Severity.high,
        'Veut devenir administrateur du téléphone : elle pourrait le '
        'bloquer et empêcher sa suppression.',
      );
    }
    if (facts.notificationListener) {
      add(
        ApkSignalCodes.notifications,
        Severity.medium,
        'Peut lire vos notifications, y compris les messages et les codes.',
      );
    }
    if (overlay) {
      add(
        ApkSignalCodes.overlay,
        Severity.medium,
        'Peut afficher de fausses fenêtres par-dessus vos autres applis.',
      );
    }
    if (has('android.permission.CALL_PHONE')) {
      add(
        ApkSignalCodes.calls,
        Severity.medium,
        'Peut passer des appels et composer des codes (*144#…) sans vous.',
      );
    }
    if (has('android.permission.REQUEST_INSTALL_PACKAGES')) {
      add(
        ApkSignalCodes.installsApps,
        Severity.medium,
        'Peut installer d’autres applis sur le téléphone.',
      );
    }
    if (has('android.permission.SEND_SMS')) {
      add(
        ApkSignalCodes.sendsSms,
        Severity.medium,
        'Peut envoyer des SMS, parfois payants, à votre insu.',
      );
    }
    if (has('android.permission.READ_CONTACTS')) {
      add(ApkSignalCodes.contacts, Severity.low, 'Peut lire vos contacts.');
    }
    if (facts.debugCertificate) {
      add(
        ApkSignalCodes.debugSigned,
        Severity.medium,
        'Signée avec une clé d’essai, qu’aucune vraie entreprise n’utilise '
        'pour ses applis.',
      );
    }
    if (facts.targetSdk case final target? when target < minTargetSdk) {
      add(
        ApkSignalCodes.oldTarget,
        Severity.medium,
        'Conçue pour un Android très ancien, ce qui lui donne ses '
        'permissions sans les demander.',
      );
    }

    final (brand, fromLabel) = _brandOf(facts);
    if (brand == null) {
      // Rien à dire sur le nom.
    } else if (brand.isOfficialAndroidApp(facts.packageName)) {
      switch (brand.signatureOf(facts.packageName, {
        ?facts.certificateSha256,
      })) {
        case SignatureCheck.different:
          add(
            ApkSignalCodes.fakeBrandApp,
            Severity.high,
            'Porte l’identifiant de l’appli officielle ${brand.name} '
            '(${facts.packageName}), mais n’est pas signé par '
            '${brand.name} : c’est une copie modifiée, qui peut voler vos '
            'codes.',
            evidence: facts.packageName,
          );
        case SignatureCheck.official:
          add(
            ApkSignalCodes.brandName,
            Severity.low,
            'Signé comme l’appli officielle ${brand.name}. Installez-la '
            'plutôt depuis le Play Store, qui la met à jour.',
            evidence: brand.name,
          );
        case SignatureCheck.unknown:
          add(
            ApkSignalCodes.brandName,
            Severity.medium,
            'Porte l’identifiant de l’appli officielle ${brand.name} '
            '(${facts.packageName}), mais n’importe qui peut le recopier : '
            'SafeLink ne peut pas savoir si ce fichier vient vraiment de '
            '${brand.name}. Le Play Store, lui, le vérifie.',
            confidence: Confidence.medium,
            evidence: brand.name,
          );
      }
    } else if (fromLabel &&
        brand.androidApps.isNotEmpty &&
        brandMatcher.namesOnly(brand, facts.label!)) {
      add(
        ApkSignalCodes.fakeBrandApp,
        Severity.high,
        'Se présente comme l’appli ${brand.name}, mais ce n’en est pas une : '
        'son identifiant (${facts.packageName}) n’est celui d’aucune appli '
        'officielle ${brand.name} du Play Store.',
        evidence: facts.packageName,
      );
    } else {
      add(
        ApkSignalCodes.brandName,
        Severity.medium,
        'Se présente comme une appli ${brand.name}. Les vraies applis '
        '${brand.name} s’installent depuis le Play Store, pas depuis un '
        'fichier reçu.',
        confidence: Confidence.medium,
        evidence: brand.name,
      );
    }
    add(
      ApkSignalCodes.notFromStore,
      Severity.low,
      'Ce fichier ne vient pas du Play Store : personne n’a vérifié l’appli '
      'avant qu’elle vous parvienne.',
    );

    final high = signals.any((s) => s.severity == Severity.high);
    final medium = signals
        .where(
          (s) =>
              s.severity == Severity.medium &&
              s.code != ApkSignalCodes.brandName,
        )
        .length;
    final verdict = high || (brand != null && medium > 0)
        ? ApkVerdict.highRiskApk
        : medium > 0 || brand != null
        ? ApkVerdict.suspiciousApk
        : ApkVerdict.cautionApk;

    return ApkAnalysisResult(
      verdict: verdict,
      confidence: switch (verdict) {
        ApkVerdict.highRiskApk => Confidence.high,
        _ => Confidence.medium,
      },
      signals: signals,
      limitations: [
        Limitation(
          code: ApkLimitationCodes.declaredOnly,
          description:
              'Seuls le nom de l’appli et les pouvoirs qu’elle déclare sont '
              'examinés : son code n’est ni lancé ni analysé.',
        ),
        Limitation(
          code: ApkLimitationCodes.noOfficialSignature,
          description:
              'SafeLink ne compare pas encore la signature de l’appli à '
              'celle de l’appli officielle.',
        ),
      ],
      recommendedActions: [
        if (verdict != ApkVerdict.cautionApk)
          RecommendedAction(
            code: ApkActionCodes.doNotInstall,
            description: 'N’installez pas cette appli.',
          ),
        _deleteFile(),
        RecommendedAction(
          code: ApkActionCodes.useStore,
          description:
              'Cherchez l’appli officielle dans le Play Store, et nulle part '
              'ailleurs.',
        ),
        if (verdict == ApkVerdict.highRiskApk) ...[
          RecommendedAction(
            code: ApkActionCodes.ifInstalled,
            description:
                'Si elle est déjà installée : désinstallez-la, puis changez '
                'vos codes secrets de mobile money et de banque.',
          ),
          RecommendedAction(
            code: ApkActionCodes.warnSender,
            description:
                'Prévenez la personne qui vous l’a envoyée : son téléphone '
                'est peut-être piraté.',
          ),
        ],
      ],
      analyzedAt: now,
      rulesVersion: rulesVersion,
      facts: facts,
      brand: brand,
    );
  }

  /// Marque citée par le nom de l'appli, à défaut par le nom du fichier,
  /// et vrai si elle vient du nom de l'appli (celui qui s'affiche sous
  /// l'icône ; le nom du fichier, lui, est souvent changé en route).
  (Brand?, bool) _brandOf(ApkFacts facts) {
    for (final (text, fromLabel) in [
      (facts.label, true),
      (facts.fileName, false),
    ]) {
      if (text == null || text.trim().isEmpty) continue;
      final brands = brandMatcher.brandsMentionedIn(text).toList()
        ..sort((a, b) => a.id.compareTo(b.id));
      if (brands.isNotEmpty) return (brands.first, fromLabel);
    }
    return (null, false);
  }

  /// La vraie appli SafeLink : signature de FasoSoft reconnue.
  ApkAnalysisResult _officialSafeLink(ApkFacts facts, DateTime now) =>
      ApkAnalysisResult(
        verdict: ApkVerdict.officialSafeLinkApk,
        confidence: Confidence.high,
        signals: [
          RiskSignal(
            code: ApkSignalCodes.safeLinkOfficial,
            severity: Severity.info,
            confidence: Confidence.high,
            reason:
                'Signée par ${SafeLinkApp.publisher}, l’éditeur de SafeLink '
                '(empreinte du certificat reconnue).',
            source: SignalSource.apkInspection,
            detectedAt: now,
            evidence: facts.packageName,
          ),
        ],
        limitations: [
          Limitation(
            code: ApkLimitationCodes.declaredOnly,
            description:
                'Seuls l’identifiant, la signature et les pouvoirs déclarés '
                'sont examinés : le code de l’appli n’est ni lancé ni '
                'analysé.',
          ),
        ],
        recommendedActions: [
          RecommendedAction(
            code: ApkActionCodes.keepSafeLink,
            description:
                'C’est bien SafeLink : vous pouvez l’installer ou la garder. '
                'Ses autorisations servent à la bulle, à « Mes applis » et '
                'aux mises à jour.',
          ),
        ],
        analyzedAt: now,
        rulesVersion: rulesVersion,
        facts: facts,
      );

  static RecommendedAction _deleteFile() => RecommendedAction(
    code: ApkActionCodes.deleteFile,
    description: 'Supprimez le fichier reçu.',
  );
}
