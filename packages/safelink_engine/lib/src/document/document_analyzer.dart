import 'package:safelink_engine/src/common/analysis.dart';
import 'package:safelink_engine/src/common/content_type.dart';
import 'package:safelink_engine/src/common/notes.dart';
import 'package:safelink_engine/src/common/signal.dart';
import 'package:safelink_engine/src/common/verdicts.dart';
import 'package:safelink_engine/src/document/document_reader.dart';

/// Codes stables des indices relevés sur le fichier d'un document.
abstract final class DocumentSignalCodes {
  /// Programme déguisé en document : le nom dit « .pdf », le contenu est
  /// une appli ou un programme.
  static const programDisguised = 'DOC_PROGRAM_DISGUISED';

  /// Double extension (« facture.pdf.exe ») ou caractère qui retourne le
  /// nom.
  static const doubleExtension = 'DOC_DOUBLE_EXTENSION';

  /// Programme reçu (APK, EXE, script), sous son vrai nom.
  static const program = 'DOC_PROGRAM';

  /// Archive qui contient un programme.
  static const archiveProgram = 'DOC_ARCHIVE_PROGRAM';

  /// Lancement d'un programme depuis un PDF.
  static const pdfLaunch = 'DOC_PDF_LAUNCH';

  /// Action automatique d'un PDF à l'ouverture.
  static const pdfAutoAction = 'DOC_PDF_AUTO_ACTION';

  /// Modèle ou objet chargé depuis Internet à l'ouverture.
  static const remoteTemplate = 'DOC_REMOTE_TEMPLATE';

  /// Champ DDE qui peut lancer une commande.
  static const ddeField = 'DOC_DDE_FIELD';

  /// Page web qui demande un mot de passe ou un code.
  static const htmlPassword = 'DOC_HTML_PASSWORD';

  /// Macros dans un document Office.
  static const macros = 'DOC_MACROS';

  /// JavaScript dans un PDF.
  static const pdfJavaScript = 'DOC_PDF_JAVASCRIPT';

  /// Objet incorporé dans un texte enrichi.
  static const rtfObject = 'DOC_RTF_OBJECT';

  /// Page web qui envoie un formulaire ailleurs, ou qui redirige.
  static const htmlActive = 'DOC_HTML_ACTIVE';

  /// Le nom annonce un autre type de document que le contenu.
  static const extensionMismatch = 'DOC_EXTENSION_MISMATCH';

  /// Fichier caché dans le document.
  static const embeddedFile = 'DOC_EMBEDDED_FILE';

  /// Formulaire qui envoie ce qu'on tape.
  static const submitForm = 'DOC_SUBMIT_FORM';

  /// Tous les codes, du plus grave au plus léger.
  static const List<String> all = [
    programDisguised,
    doubleExtension,
    program,
    archiveProgram,
    pdfLaunch,
    pdfAutoAction,
    remoteTemplate,
    ddeField,
    htmlPassword,
    macros,
    pdfJavaScript,
    rtfObject,
    htmlActive,
    extensionMismatch,
    embeddedFile,
    submitForm,
  ];
}

/// Codes stables des limites propres aux documents.
abstract final class DocumentLimitationCodes {
  /// Contenu chiffré : texte non lu.
  static const encrypted = 'DOCUMENT_ENCRYPTED';

  /// Aucun texte lu (PDF scanné, document vide).
  static const noText = 'DOCUMENT_NO_TEXT';

  /// Texte coupé (document très long).
  static const truncated = 'DOCUMENT_TRUNCATED';

  /// Type de fichier non pris en charge.
  static const unsupported = 'DOCUMENT_UNSUPPORTED';

  /// Ancien format Office : lecture approximative.
  static const oldFormat = 'DOCUMENT_OLD_FORMAT';

  /// Le document n'est ni ouvert ni affiché : seuls son texte, ses liens et
  /// ses éléments actifs connus sont examinés.
  static const notOpened = 'DOCUMENT_NOT_OPENED';
}

/// Verdict sur le fichier d'un document (son texte est jugé à part, comme
/// un message).
enum DocumentVerdict {
  /// « Fichier dangereux » : programme déguisé, élément qui lance un
  /// programme ou une commande, page qui demande un mot de passe.
  dangerousDocument('DANGEROUS_DOCUMENT', RiskLevel.danger),

  /// « Fichier suspect » : macros, JavaScript, objet incorporé, nom qui ne
  /// correspond pas au contenu, programme reçu.
  suspiciousDocument('SUSPICIOUS_DOCUMENT', RiskLevel.attention),

  /// « Aucun élément dangereux repéré dans le fichier ».
  noObviousFileSignals('NO_OBVIOUS_FILE_SIGNALS', RiskLevel.nothingObvious),

  /// « Fichier non pris en charge » : image, type inconnu ou abîmé.
  unsupportedDocument('UNSUPPORTED_DOCUMENT', RiskLevel.notAnalyzable);

  new(this.code, this.level);

  /// Code stable.
  final String code;

  /// Niveau correspondant.
  final RiskLevel level;
}

/// Résultat de l'examen du fichier d'un document.
final class DocumentAnalysisResult extends AnalysisResult {
  /// Crée un résultat ; utilisé par [DocumentAnalyzer].
  new({
    required this.verdict,
    required this.facts,
    required super.signals,
    required super.limitations,
    required super.recommendedActions,
    required super.analyzedAt,
    required super.rulesVersion,
  }) : super(
         contentType: ContentType.document,
         processing: Processing.localOnly,
         privacyImpact: PrivacyImpact.stayedOnDevice,
       );

  /// Verdict sur le fichier.
  final DocumentVerdict verdict;

  /// Ce qui a été lu.
  final DocumentFacts facts;

  /// Texte à juger comme un message : le texte lu, suivi des adresses
  /// cachées derrière des mots qui n'y figurent pas déjà.
  String get textToCheck {
    final hidden = [
      for (final link in facts.links)
        if (!facts.text.contains(link)) link,
    ];
    return [if (facts.text.isNotEmpty) facts.text, ...hidden].join('\n');
  }

  @override
  RiskLevel get level => verdict.level;
}

/// Examine le fichier d'un document (règles `document-1.0.0`) : son vrai
/// type, son nom, ses éléments actifs. Le texte et les liens sont jugés à
/// part (`CombinedAnalyzer`).
final class DocumentAnalyzer
    implements ContentAnalyzer<DocumentFacts, DocumentAnalysisResult> {
  /// Crée l'analyseur.
  const new();

  /// Version des règles.
  static const rulesVersion = 'document-1.0.0';

  @override
  ContentType get contentType => ContentType.document;

  static final _rightToLeft = RegExp('[\u202E\u202D\u200F\u061C]');

  @override
  DocumentAnalysisResult analyze(DocumentFacts facts, AnalysisContext context) {
    final now = context.now();
    final signals = <RiskSignal>[];
    void add(
      String code,
      Severity severity,
      String reason, {
      Confidence confidence = Confidence.high,
      String? evidence,
    }) {
      if (signals.any((s) => s.code == code)) return;
      signals.add(
        RiskSignal(
          code: code,
          severity: severity,
          confidence: confidence,
          reason: reason,
          source: SignalSource.documentInspection,
          detectedAt: now,
          evidence: evidence,
        ),
      );
    }

    final kind = facts.kind;
    final name = facts.fileName;
    final extension = facts.extension;
    final named = extension == null
        ? null
        : DocumentKind.ofExtension(extension);

    // Nom trompeur.
    if (name != null) {
      final parts = name.toLowerCase().split('.');
      final previous = parts.length >= 3
          ? DocumentKind.ofExtension(parts[parts.length - 2])
          : null;
      if (_rightToLeft.hasMatch(name)) {
        add(
          DocumentSignalCodes.doubleExtension,
          Severity.high,
          'Le nom du fichier contient un caractère invisible qui retourne sa '
          'fin : la vraie extension est cachée. Procédé de fichiers piégés.',
        );
      } else if (named != null &&
          named.isProgram &&
          previous != null &&
          !previous.isProgram) {
        add(
          DocumentSignalCodes.doubleExtension,
          Severity.high,
          'Le nom a deux extensions (« .${parts[parts.length - 2]}'
          '.$extension ») : il se fait passer pour un document, mais c’est '
          'un programme.',
          evidence: _shortName(name),
        );
      }
    }

    if (kind.isProgram) {
      if (named != null && !named.isProgram) {
        add(
          DocumentSignalCodes.programDisguised,
          Severity.high,
          'Ce fichier n’est pas un document : c’est en réalité '
          '${_programName(kind)}, caché sous un nom en « .$extension ». Ne '
          'l’ouvrez pas et ne l’installez pas.',
        );
      } else {
        add(
          DocumentSignalCodes.program,
          Severity.medium,
          'Ce fichier est ${_programName(kind)}, pas un document : '
          'l’ouvrir le lance. N’ouvrez que les programmes venus d’une source '
          'officielle.',
        );
      }
    } else if (named != null &&
        named != kind &&
        !named.isProgram &&
        !kind.extensions.contains(extension) &&
        kind != DocumentKind.unknown &&
        !(kind == DocumentKind.text && named == DocumentKind.html)) {
      add(
        DocumentSignalCodes.extensionMismatch,
        kind == DocumentKind.html ? Severity.high : Severity.medium,
        kind == DocumentKind.html
            ? 'Le nom annonce un fichier « .$extension », mais c’est une page '
                  'web : elle peut imiter une page de connexion pour voler vos '
                  'codes.'
            : 'Le nom annonce un fichier « .$extension », mais le contenu est '
                  'd’un autre type (${kind.code}). Un nom trompeur cache '
                  'souvent un piège.',
        confidence: Confidence.medium,
      );
    }

    final f = facts.features;
    if (f.contains(DocumentFeature.archiveWithProgram)) {
      add(
        DocumentSignalCodes.archiveProgram,
        Severity.high,
        'L’archive contient un programme '
        '(${facts.archivePrograms.take(2).map(_shortName).join(', ')}) : '
        'ne l’ouvrez pas, c’est un moyen courant de faire installer un '
        'logiciel espion.',
      );
    }
    if (f.contains(DocumentFeature.pdfLaunch)) {
      add(
        DocumentSignalCodes.pdfLaunch,
        Severity.high,
        'Le PDF contient un ordre qui lance un programme ou un fichier. Un '
        'vrai document n’en a pas besoin.',
      );
    }
    if (f.contains(DocumentFeature.pdfAutomaticAction)) {
      add(
        DocumentSignalCodes.pdfAutoAction,
        Severity.high,
        'Le PDF lance du code tout seul dès qu’on l’ouvre. Les factures et '
        'courriers ordinaires n’en contiennent pas.',
      );
    }
    if (f.contains(DocumentFeature.remoteTemplate)) {
      add(
        DocumentSignalCodes.remoteTemplate,
        Severity.high,
        'Le document va chercher un modèle ou un objet sur Internet dès '
        'qu’on l’ouvre : procédé connu pour installer un logiciel espion.',
      );
    }
    if (f.contains(DocumentFeature.ddeField)) {
      add(
        DocumentSignalCodes.ddeField,
        Severity.high,
        'Le document contient un champ qui peut lancer une commande sur '
        'l’ordinateur (DDE). Procédé de documents piégés.',
      );
    }
    if (f.contains(DocumentFeature.htmlPasswordForm)) {
      add(
        DocumentSignalCodes.htmlPassword,
        Severity.high,
        'Ce fichier est une page qui demande un mot de passe ou un code. Un '
        'document joint ne demande jamais de se connecter : c’est une fausse '
        'page de connexion.',
      );
    }
    if (f.contains(DocumentFeature.macros)) {
      add(
        DocumentSignalCodes.macros,
        Severity.medium,
        'Le document contient des macros, de petits programmes. Si on vous '
        'demande « d’activer le contenu » pour le lire, c’est un piège.',
      );
    }
    if (f.contains(DocumentFeature.pdfJavaScript)) {
      add(
        DocumentSignalCodes.pdfJavaScript,
        Severity.medium,
        'Le PDF contient du JavaScript, rare dans un document ordinaire.',
        confidence: Confidence.medium,
      );
    }
    if (f.contains(DocumentFeature.rtfObject)) {
      add(
        DocumentSignalCodes.rtfObject,
        Severity.medium,
        'Le document contient un objet incorporé, procédé utilisé par des '
        'documents piégés.',
        confidence: Confidence.medium,
      );
    }
    if (f.contains(DocumentFeature.htmlExternalForm) ||
        f.contains(DocumentFeature.htmlRedirect)) {
      add(
        DocumentSignalCodes.htmlActive,
        Severity.medium,
        'Cette page envoie ce qu’on y tape vers une autre adresse, ou vous '
        'redirige toute seule vers un site.',
        confidence: Confidence.medium,
      );
    }
    if (f.contains(DocumentFeature.embeddedFile)) {
      add(
        DocumentSignalCodes.embeddedFile,
        Severity.low,
        'Un fichier est caché dans le document. N’ouvrez pas les pièces '
        'jointes qu’il propose.',
        confidence: Confidence.medium,
      );
    }
    if (f.contains(DocumentFeature.submitForm)) {
      add(
        DocumentSignalCodes.submitForm,
        Severity.low,
        'Le document contient un formulaire qui envoie ce qu’on y tape. N’y '
        'mettez ni code ni mot de passe.',
        confidence: Confidence.medium,
      );
    }

    signals.sort(
      (a, b) => DocumentSignalCodes.all
          .indexOf(a.code)
          .compareTo(DocumentSignalCodes.all.indexOf(b.code)),
    );
    final unsupported =
        kind == DocumentKind.image || kind == DocumentKind.unknown;
    final verdict = signals.any((s) => s.severity == Severity.high)
        ? DocumentVerdict.dangerousDocument
        : signals.any((s) => s.severity == Severity.medium)
        ? DocumentVerdict.suspiciousDocument
        : unsupported
        ? DocumentVerdict.unsupportedDocument
        : DocumentVerdict.noObviousFileSignals;

    return DocumentAnalysisResult(
      verdict: verdict,
      facts: facts,
      signals: signals,
      limitations: [
        if (unsupported)
          Limitation(
            code: DocumentLimitationCodes.unsupported,
            description: kind == DocumentKind.image
                ? 'Ce fichier est une image : vérifiez-la plutôt avec '
                      '« Vérifier une photo », qui lit son texte.'
                : 'SafeLink ne reconnaît pas ce type de fichier : il n’a pas '
                      'pu en lire le contenu.',
          ),
        if (facts.encrypted)
          Limitation(
            code: DocumentLimitationCodes.encrypted,
            description:
                'Le document est protégé par un mot de passe : son texte '
                'n’a pas pu être lu.',
          ),
        if (!unsupported &&
            !kind.isProgram &&
            !facts.encrypted &&
            facts.text.trim().isEmpty &&
            kind != DocumentKind.archive)
          Limitation(
            code: DocumentLimitationCodes.noText,
            description: kind == DocumentKind.pdf
                ? 'Aucun texte lu : ce PDF est peut-être une image scannée. '
                      'Faites une capture de la page et vérifiez-la comme une '
                      'photo.'
                : 'Aucun texte lu dans ce document.',
          ),
        if (facts.textTruncated)
          Limitation(
            code: DocumentLimitationCodes.truncated,
            description: 'Le document est très long : seul son début a été lu.',
          ),
        if (kind == DocumentKind.oldOffice)
          Limitation(
            code: DocumentLimitationCodes.oldFormat,
            description:
                'Ancien format Office : la lecture du texte est '
                'approximative.',
          ),
        Limitation(
          code: DocumentLimitationCodes.notOpened,
          description:
              'SafeLink n’ouvre pas le document : il lit son texte, ses liens '
              'et les éléments actifs qu’il connaît. Un piège nouveau peut lui '
              'échapper.',
        ),
      ],
      recommendedActions: _actions(verdict, kind),
      analyzedAt: now,
      rulesVersion: rulesVersion,
    );
  }

  static List<RecommendedAction> _actions(
    DocumentVerdict verdict,
    DocumentKind kind,
  ) => [
    if (verdict == DocumentVerdict.dangerousDocument ||
        verdict == DocumentVerdict.suspiciousDocument) ...[
      RecommendedAction(
        code: 'DOC_DO_NOT_OPEN',
        description:
            'N’ouvrez pas ce fichier, n’activez pas les macros ou le '
            '« contenu », n’installez rien de ce qu’il propose.',
      ),
      RecommendedAction(
        code: 'DOC_DELETE_FILE',
        description: 'Supprimez le fichier et le message qui l’apportait.',
      ),
    ],
    if (kind == DocumentKind.androidApp)
      RecommendedAction(
        code: 'APK_USE_STORE',
        description:
            'Pour une appli, passez par le Play Store ; « Vérifier un fichier '
            'APK » en dit plus sur ce fichier.',
      ),
    RecommendedAction(
      code: 'VERIFY_OFFICIAL_CHANNEL',
      description:
          'En cas de doute, demandez à l’expéditeur par un autre moyen '
          '(appel au numéro que vous connaissez) s’il vous a bien envoyé ce '
          'fichier.',
    ),
  ];

  static String _programName(DocumentKind kind) => switch (kind) {
    DocumentKind.androidApp => 'une appli Android (APK)',
    DocumentKind.windowsProgram => 'un programme',
    _ => 'un script qui lance des commandes',
  };

  static String _shortName(String name) =>
      name.length > 60 ? '…${name.substring(name.length - 59)}' : name;
}
