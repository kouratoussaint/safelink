import 'package:flutter/foundation.dart' show immutable;
import 'package:safelink/features/analysis/analysis_service.dart';
import 'package:safelink_engine/safelink_engine.dart';

/// D'où vient le texte reçu.
enum ShareOrigin {
  /// « Partager → Vérifier avec SafeLink ».
  share,

  /// « Vérifier avec SafeLink » dans le menu de sélection de texte.
  selection,

  /// Texte copié, vérifié depuis la tuile du volet ou la bulle (panneau
  /// rapide).
  clipboard,

  /// Texte lu dans un QR code par le scanner (ADR 0003).
  qr,

  /// Texte lu dans une capture d'écran (issue #74).
  capture;

  static ShareOrigin parse(Object? raw) => switch (raw) {
    'selection' => selection,
    'clipboard' => clipboard,
    _ => share,
  };
}

/// Contenu reçu d'une autre application : partagé, sélectionné ou copié.
///
/// Le texte n'est jamais affiché dans les journaux : il peut contenir des
/// données privées.
@immutable
sealed class SharedContent {
  const new();

  /// Lit la description envoyée par l'activité Android (`MainActivity` ou
  /// `QuickCheckActivity`), ou `null` si [raw] n'est pas un partage.
  static SharedContent? fromPlatform(Object? raw) {
    if (raw is! Map) return null;
    if (raw['source'] == 'quick') return SharedRequest.fromPlatform(raw);
    if (raw['source'] == 'apps-reminder') return const SharedOpenApps();
    final origin = ShareOrigin.parse(raw['source']);
    if (raw['unreadable'] == true) return SharedNothing(origin: origin);
    if (raw['sensitive'] == true) {
      return SharedNothing(origin: origin, sensitive: true);
    }
    // Un fichier APK passe avant le texte qui l'accompagne : c'est lui
    // qu'on demande de vérifier (issue #72).
    final apk = raw['apk'];
    if (apk is String && apk.isNotEmpty) return SharedApk(apk);
    // Une image seule (capture d'écran) : son texte est lu (issue #74).
    final image = raw['image'];
    if (image is String && image.isNotEmpty) return SharedImage(image);
    // Un document (PDF, Word…) : lu sans être ouvert.
    final document = raw['document'];
    if (document is String && document.isNotEmpty) {
      return SharedDocument(document);
    }
    final text = raw['text'];
    final files = raw['files'] == true;
    final hasText = text is String && text.trim().isNotEmpty;
    if (hasText) {
      return SharedText(
        text,
        truncated: raw['truncated'] == true,
        filesIgnored: files,
        origin: origin,
      );
    }
    if (files) {
      final type = raw['type'];
      return SharedFiles(
        type is String
            ? SharedFileKind.fromMimeType(type)
            : SharedFileKind.other,
      );
    }
    return SharedNothing(origin: origin);
  }
}

/// Texte partagé : un lien, un message, ou les deux.
final class SharedText extends SharedContent {
  /// Crée un texte partagé.
  const new(
    this.text, {
    this.truncated = false,
    this.filesIgnored = false,
    this.origin = ShareOrigin.share,
  });

  /// Texte reçu, borné par l'activité Android.
  final String text;

  /// Le texte reçu était plus long et a été coupé.
  final bool truncated;

  /// Un fichier accompagnait le texte : il n'a pas été ouvert.
  final bool filesIgnored;

  /// D'où vient le texte.
  final ShareOrigin origin;

  @override
  bool operator ==(Object other) =>
      other is SharedText &&
      other.text == text &&
      other.truncated == truncated &&
      other.filesIgnored == filesIgnored &&
      other.origin == origin;

  @override
  int get hashCode => Object.hash(text, truncated, filesIgnored, origin);

  @override
  String toString() => 'SharedText(${text.length})';
}

/// Vérification choisie dans le panneau rapide, à refaire en entier dans
/// l'application (« Tout voir dans SafeLink ») : rien à choisir.
final class SharedRequest extends SharedContent {
  /// Crée la vérification transmise.
  const new(this.request);

  /// Lit la vérification transmise par `MainActivity` (`source` =
  /// `quick`), ou `null` si elle est incomplète.
  static SharedRequest? fromPlatform(Map<Object?, Object?> raw) {
    final kind = switch (raw['kind']) {
      'link' => AnalysisKind.link,
      'message' => AnalysisKind.message,
      _ => null,
    };
    final text = raw['text'];
    final historyId = raw['historyId'];
    if (kind == null || text is! String || text.trim().isEmpty) return null;
    return SharedRequest(
      AnalysisRequest(
        kind,
        text,
        historyId: historyId is String && historyId.isNotEmpty
            ? historyId
            : null,
      ),
    );
  }

  /// Analyse à refaire.
  final AnalysisRequest request;

  @override
  bool operator ==(Object other) =>
      other is SharedRequest &&
      other.request.kind == request.kind &&
      other.request.text == request.text &&
      other.request.historyId == request.historyId;

  @override
  int get hashCode =>
      Object.hash(request.kind, request.text, request.historyId);

  @override
  String toString() => 'SharedRequest(${request.kind.name})';
}

/// Nature d'un fichier partagé, pour le dire avec un pictogramme.
enum SharedFileKind {
  /// Photo ou image.
  image,

  /// Vidéo.
  video,

  /// Tout autre fichier.
  other;

  /// Nature déduite du type MIME annoncé.
  static SharedFileKind fromMimeType(String type) {
    final lower = type.toLowerCase();
    if (lower.startsWith('image/')) return image;
    if (lower.startsWith('video/')) return video;
    return other;
  }
}

/// Fichiers partagés sans texte : jamais ouverts dans cette version.
final class SharedFiles extends SharedContent {
  /// Crée un partage de fichiers.
  const new(this.kind);

  /// Nature des fichiers.
  final SharedFileKind kind;

  @override
  bool operator ==(Object other) => other is SharedFiles && other.kind == kind;

  @override
  int get hashCode => kind.hashCode;

  @override
  String toString() => 'SharedFiles(${kind.name})';
}

/// Fichier APK partagé : examiné sans être installé (issue #72).
final class SharedApk extends SharedContent {
  /// Crée un partage d'APK.
  const new(this.uri);

  /// Adresse `content://` du fichier, lisible par SafeLink tant que
  /// l'activité qui l'a reçue est ouverte.
  final String uri;

  @override
  bool operator ==(Object other) => other is SharedApk && other.uri == uri;

  @override
  int get hashCode => uri.hashCode;

  // Jamais l'adresse dans les journaux.
  @override
  String toString() => 'SharedApk(…)';
}

/// Image partagée (capture d'écran) : son texte est lu sur le téléphone
/// (issue #74).
final class SharedImage extends SharedContent {
  /// Crée un partage d'image.
  const new(this.uri);

  /// Adresse `content://` de l'image.
  final String uri;

  @override
  bool operator ==(Object other) => other is SharedImage && other.uri == uri;

  @override
  int get hashCode => uri.hashCode;

  // Jamais l'adresse dans les journaux.
  @override
  String toString() => 'SharedImage(…)';
}

/// Document partagé (PDF, Word, Excel, page web…) : lu sans être ouvert.
final class SharedDocument extends SharedContent {
  /// Crée un partage de document.
  const new(this.uri);

  /// Adresse `content://` du document.
  final String uri;

  @override
  bool operator ==(Object other) => other is SharedDocument && other.uri == uri;

  @override
  int get hashCode => uri.hashCode;

  // Jamais l'adresse dans les journaux.
  @override
  String toString() => 'SharedDocument(…)';
}

/// Rappel mensuel touché : ouvrir « Mes applis ».
final class SharedOpenApps extends SharedContent {
  /// Crée la demande.
  const new();

  @override
  bool operator ==(Object other) => other is SharedOpenApps;

  @override
  int get hashCode => (SharedOpenApps).hashCode;

  @override
  String toString() => 'SharedOpenApps()';
}

/// Partage vide ou illisible, rien de copié, ou texte copié marqué secret.
final class SharedNothing extends SharedContent {
  /// Crée un partage vide.
  const new({this.origin = ShareOrigin.share, this.sensitive = false});

  /// D'où venait la demande.
  final ShareOrigin origin;

  /// Le texte copié est marqué secret par Android (mot de passe, code) :
  /// il n'a pas été lu.
  final bool sensitive;

  @override
  bool operator ==(Object other) =>
      other is SharedNothing &&
      other.origin == origin &&
      other.sensitive == sensitive;

  @override
  int get hashCode => Object.hash(origin, sensitive);

  @override
  String toString() => 'SharedNothing(${origin.name}, sensitive: $sensitive)';
}

/// Lien repéré dans un texte partagé, prêt à être proposé.
@immutable
final class SharedLink {
  /// Crée un lien proposé.
  const new({required this.url, required this.displayed, required this.domain});

  /// Lien à analyser (forme déguisée rétablie).
  final String url;

  /// Lien affichable, données sensibles masquées et longueur bornée.
  final String displayed;

  /// Domaine mis en évidence (domaine enregistré, sinon hôte).
  final String domain;

  @override
  bool operator ==(Object other) => other is SharedLink && other.url == url;

  @override
  int get hashCode => url.hashCode;

  @override
  String toString() => 'SharedLink(…)';
}

/// Ce que SafeLink fait d'un partage.
@immutable
sealed class SharePlan {
  const new();
}

/// Rien à choisir : l'analyse démarre tout de suite.
final class AnalyzeShared extends SharePlan {
  /// Crée le plan.
  const new(this.request);

  /// Analyse à lancer.
  final AnalysisRequest request;
}

/// Plusieurs possibilités : l'utilisateur choisit sur l'écran de partage.
final class ChooseShared extends SharePlan {
  /// Crée le plan.
  const new({
    required this.content,
    required this.messageText,
    required this.links,
    required this.long,
  });

  /// Partage reçu.
  final SharedText content;

  /// Texte analysé par « Tout le message », borné à la taille d'un message
  /// analysable.
  final String messageText;

  /// Liens du texte, dans l'ordre, sans doublon.
  final List<SharedLink> links;

  /// Texte trop long : « Tout le message » n'en vérifie que le début.
  final bool long;
}

/// Fichier APK : examiné sur son propre écran.
final class CheckApk extends SharePlan {
  /// Crée le plan.
  const new(this.uri);

  /// Adresse `content://` du fichier.
  final String uri;
}

/// Image : son texte est lu sur son propre écran.
final class ReadCapture extends SharePlan {
  /// Crée le plan.
  const new(this.uri);

  /// Adresse `content://` de l'image.
  final String uri;
}

/// Document : lu sans être ouvert, sur son propre écran.
final class CheckDocument extends SharePlan {
  /// Crée le plan.
  const new(this.uri);

  /// Adresse `content://` du document.
  final String uri;
}

/// Ouvrir « Mes applis » (rappel mensuel).
final class OpenApps extends SharePlan {
  /// Crée le plan.
  const new();
}

/// Rien d'analysable : l'écran de partage l'explique.
final class RefuseShared extends SharePlan {
  /// Crée le plan.
  const new(this.content);

  /// Partage reçu ([SharedFiles] ou [SharedNothing]).
  final SharedContent content;
}

/// Décide quoi faire d'un partage.
///
/// - Une vérification transmise par le panneau rapide : refaite telle
///   quelle.
/// - Un lien seul (le cas d'un navigateur ou de YouTube) : analysé tout de
///   suite comme un lien.
/// - Un texte sans lien : analysé tout de suite comme un message.
/// - Un texte avec des liens, trop long, ou accompagné d'un fichier : écran
///   de choix (« Tout le message » ou « Le lien seulement »).
/// - Un fichier APK : examiné sans être installé.
/// - Une image seule : son texte est lu, montré, puis vérifié.
/// - Autres fichiers seuls, partage vide ou illisible : refus expliqué.
SharePlan planShare(
  SharedContent content, {
  UrlParser? parser,
  int maxMessageLength = MessageAnalyzer.defaultMaxLength,
}) {
  if (content case SharedRequest(:final request)) {
    return AnalyzeShared(request);
  }
  if (content is SharedOpenApps) return const OpenApps();
  if (content case SharedApk(:final uri)) return CheckApk(uri);
  if (content case SharedImage(:final uri)) return ReadCapture(uri);
  if (content case SharedDocument(:final uri)) return CheckDocument(uri);
  if (content is! SharedText) return RefuseShared(content);
  final text = content.text;
  final urlParser = parser ?? UrlParser();
  final extraction = MessageExtractor(parser: urlParser)
      .extract(MessagePreprocessor.prepare(text));
  final links = <SharedLink>[];
  final seen = <String>{};
  for (final link in extraction.links) {
    if (!seen.add(link.url)) continue;
    links.add(_describe(link.url, urlParser));
  }
  final runes = text.runes;
  final long = content.truncated || runes.length > maxMessageLength;
  final messageText = runes.length > maxMessageLength
      ? String.fromCharCodes(runes.take(maxMessageLength))
      : text;
  final direct = !long && !content.filesIgnored;
  if (direct && links.isEmpty) {
    return AnalyzeShared(AnalysisRequest(AnalysisKind.message, text));
  }
  if (direct) {
    if (_onlyLink(text, extraction) case final url?) {
      return AnalyzeShared(AnalysisRequest(AnalysisKind.link, url));
    }
  }
  return ChooseShared(
    content: content,
    messageText: messageText,
    links: List.unmodifiable(links),
    long: long,
  );
}

/// Un seul mot de la forme `schéma:suite` (mailto:, tel:, intent://…).
final _otherScheme = RegExp(r'^[a-zA-Z][a-zA-Z0-9+.-]*:\S+$');

/// Espaces, ponctuation et symboles seulement : rien d'autre que le lien.
final _onlyPunctuation = RegExp(r'^[\s\p{P}\p{S}]*$', unicode: true);

/// Adresse du seul lien de [text] s'il n'y a rien d'autre autour (espaces,
/// ponctuation) ; sinon `null`.
String? _onlyLink(String text, MessageExtraction extraction) {
  if (extraction.links.length != 1) return null;
  final only = extraction.links.single;
  final rest =
      text.substring(0, only.span.start) + text.substring(only.span.end);
  return _onlyPunctuation.hasMatch(rest) ? only.url : null;
}

/// Ce que l'accueil analyse pour le texte de son champ unique : un lien
/// seul (avec ou sans `https://`, ponctuation autour permise) est analysé
/// comme lien ; tout le reste comme message, liens compris.
AnalysisRequest requestForInput(String text, {UrlParser? parser}) {
  final extraction = MessageExtractor(parser: parser ?? UrlParser())
      .extract(MessagePreprocessor.prepare(text));
  if (_onlyLink(text, extraction) case final url?) {
    return AnalysisRequest(AnalysisKind.link, url);
  }
  // Une seule « adresse » d'un autre type (mailto:, tel:, intent:…), que
  // l'extraction des liens ignore : l'analyse des liens explique pourquoi
  // elle n'est pas analysable.
  final trimmed = text.trim();
  if (extraction.links.isEmpty && _otherScheme.hasMatch(trimmed)) {
    return AnalysisRequest(AnalysisKind.link, trimmed);
  }
  return AnalysisRequest(AnalysisKind.message, text);
}

SharedLink _describe(String url, UrlParser parser) {
  final parsed = parser.parse(url);
  if (parsed is ParsedUrl) {
    return SharedLink(
      url: url,
      displayed: UrlMasking.truncate(UrlMasking.maskedHref(parsed), 120),
      domain: parsed.registrableDomain ?? parsed.host,
    );
  }
  return SharedLink(
    url: url,
    displayed: UrlMasking.truncate(url, 120),
    domain: '',
  );
}
