import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show immutable, kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:safelink/core/settings/preferences.dart';
import 'package:safelink/features/account/rewards.dart';
import 'package:safelink/features/admin/admin_models.dart';
import 'package:safelink/features/community/http_community_transport.dart';
import 'package:safelink/features/community/report_analysis.dart';
import 'package:safelink_engine/safelink_engine.dart' show ScamAlert;

// Signalements et alertes de la communauté (08/12/2026, ADR 0031) : un
// utilisateur signale un élément dangereux, l'administrateur le valide, et
// tous les utilisateurs sont alertés. Serveur : Supabase (base, comptes et
// fonctions `signaler` et `publier`, dossier `supabase/`). L'adresse du
// projet et sa clé publique (« anon ») ne sont pas des secrets : la base est
// protégée par ses règles d'accès.

/// Adresse du projet Supabase de SafeLink ; vide : fonction absente.
const communityUrl = String.fromEnvironment(
  'SAFELINK_SUPABASE_URL',
  defaultValue: _defaultUrl,
);

/// Clé publique (« anon ») du projet.
const communityAnonKey = String.fromEnvironment(
  'SAFELINK_SUPABASE_ANON_KEY',
  defaultValue: _defaultAnonKey,
);

// Projet « SafeLink » (organisation SAFELINK, région Stockholm).
const _defaultUrl = 'https://mvqmznxqgzvolyacjbfs.supabase.co';
const _defaultAnonKey =
    'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Im12'
    'cW16bnhxZ3p2b2x5YWNqYmZzIiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTY3MDk1MzQsImV4'
    'cCI6MjExMjI4NTUzNH0.m5XmYx-kUoXjchDh1fXzdtAq3UschGH-aooKsDQiF6I';

/// Vrai si cette version connaît le serveur des signalements.
bool get communityConfigured =>
    communityUrl.startsWith('https://') && communityAnonKey.isNotEmpty;

/// Ce qui peut être signalé (même codes que le serveur).
enum ReportKind {
  /// Lien.
  link('link'),

  /// Numéro de téléphone.
  phone('phone'),

  /// Message (extrait masqué).
  message('message'),

  /// Document.
  document('document'),

  /// Appli.
  app('app'),

  /// Capture d'écran, chiffres floutés (étape 1b).
  photo('photo');

  new(this.code);

  /// Code du serveur.
  final String code;

  /// Type d'après son code ; message si inconnu.
  static ReportKind of(String code) =>
      values.firstWhere((k) => k.code == code, orElse: () => message);
}

/// Motif d'un signalement.
enum ReportMotive {
  /// Arnaque à l'argent mobile.
  mobileMoney('mobile_money'),

  /// Faux gain, loterie, cadeau.
  gain('gain'),

  /// Faux site ou fausse page de connexion.
  fakeSite('fake_site'),

  /// Fausse appli.
  fakeApp('fake_app'),

  /// Se fait passer pour un organisme ou un proche.
  impersonation('impersonation'),

  /// Autre.
  other('other');

  new(this.code);

  /// Code du serveur.
  final String code;

  /// Motif d'après son code ; « autre » si inconnu.
  static ReportMotive of(String code) =>
      values.firstWhere((m) => m.code == code, orElse: () => other);
}

/// Signalement prêt à partir : l'élément seul, jamais la personne.
@immutable
final class ReportDraft {
  /// Crée le signalement.
  const new({
    required this.kind,
    required this.element,
    required this.level,
    required this.motive,
    this.excerpt,
    this.signals = const [],
    this.comment,
    this.image,
    this.analysis,
  });

  final ReportKind kind;

  /// Lien, numéro, ou extrait masqué.
  final String element;

  /// Extrait masqué du message, s'il y en a un.
  final String? excerpt;

  /// Niveau de l'avis de SafeLink (`danger`, `attention`, `incertain`).
  final String level;

  /// Codes des indices relevés.
  final List<String> signals;

  final ReportMotive motive;

  /// Commentaire facultatif.
  final String? comment;

  /// Capture floutée (PNG), pour un signalement « photo ».
  final Uint8List? image;

  /// Analyse montrée à la personne (résultat, raisons, phrases, liens, avis
  /// de l'IA), jointe au signalement.
  final ReportAnalysis? analysis;

  ReportDraft _copy({
    String? element,
    ReportMotive? motive,
    String? comment,
    Uint8List? image,
    ReportAnalysis? analysis,
    bool clearExcerpt = false,
    String? excerpt,
  }) => ReportDraft(
    kind: kind,
    element: element ?? this.element,
    level: level,
    motive: motive ?? this.motive,
    excerpt: clearExcerpt ? excerpt : (excerpt ?? this.excerpt),
    signals: signals,
    comment: comment ?? this.comment,
    image: image ?? this.image,
    analysis: analysis ?? this.analysis,
  );

  /// Copie avec un autre motif ou commentaire.
  ReportDraft copyWith({ReportMotive? motive, String? comment}) =>
      _copy(motive: motive, comment: comment);

  /// Copie avec le texte [text] corrigé par la personne (signalement
  /// « photo ») : il devient l'élément et l'extrait montrés dans l'alerte.
  /// Vide : la capture seule, sans extrait.
  ReportDraft withText(String text) {
    final clean = text.trim();
    return _copy(
      element: clean.isEmpty ? null : clean,
      clearExcerpt: true,
      excerpt: clean.isEmpty ? null : clean,
    );
  }

  /// Copie avec la capture floutée [bytes].
  ReportDraft withImage(Uint8List bytes) => _copy(image: bytes);

  /// Copie avec l'analyse jointe [analysis].
  ReportDraft withAnalysis(ReportAnalysis? analysis) =>
      analysis == null ? this : _copy(analysis: analysis);

  /// Corps envoyé à la fonction `signaler`.
  Map<String, Object?> toJson({
    required String installation,
    required String appVersion,
  }) => {
    'kind': kind.code,
    // Le serveur refuse un élément de plus de 500 caractères et un extrait
    // de plus de 600 (espaces regroupés) : une « phrase » lue sur une
    // photo d'écran peut être bien plus longue. Coupée à un mot, avec « … ».
    'element': switch (kind) {
      ReportKind.link || ReportKind.phone => element,
      _ => clipReportText(element, maxReportElement),
    },
    'excerpt': ?switch (excerpt) {
      final e? => clipReportText(e, maxReportExcerpt),
      null => null,
    },
    'level': level,
    'signals': signals,
    'motive': motive.code,
    if (comment case final c? when c.trim().isNotEmpty) 'comment': c.trim(),
    'installation': installation,
    'app_version': appVersion,
    if (image case final bytes?) 'image': base64Encode(bytes),
    if (analysis case final a? when !a.isEmpty) 'analyse': a.toJson(),
  };
}

/// Longueurs acceptées par la fonction `signaler` (espaces regroupés).
const maxReportElement = 500;
const maxReportExcerpt = 600;

/// [text] aux espaces regroupés, coupé à [max] caractères au plus, à la fin
/// d'un mot, avec « … ».
String clipReportText(String text, int max) {
  final flat = text.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (flat.length <= max) return flat;
  var cut = flat.substring(0, max - 1);
  final space = cut.lastIndexOf(' ');
  if (space > max ~/ 2) cut = cut.substring(0, space);
  return '${cut.trimRight()}…';
}

/// Issue d'un envoi de signalement.
enum ReportSendResult {
  /// Reçu, en attente de l'administrateur.
  sent,

  /// Trop de signalements aujourd'hui.
  limit,

  /// Pas de connexion, ou serveur indisponible.
  failed,
}

/// Alerte publiée par l'administrateur.
@immutable
final class CommunityAlert {
  /// Crée l'alerte.
  const new({
    required this.id,
    required this.kind,
    required this.element,
    required this.title,
    required this.body,
    required this.level,
    required this.publishedAt,
    this.notifiedAt,
    this.retractedAt,
    this.updatedAt,
    this.manual = false,
    this.excerpt,
    this.signals = const [],
    this.reportsCount = 1,
    this.confirmations = 0,
    this.imagePath,
    this.imageAlt,
    this.pinned = false,
    this.expiresAt,
  });

  /// Lit une ligne de la table `alerts`.
  factory fromJson(Map<String, Object?> json) => CommunityAlert(
    id: json['id']! as String,
    kind: ReportKind.of(json['kind']! as String),
    element: json['element']! as String,
    title: json['title']! as String,
    body: json['body']! as String,
    level: json['level']! as String,
    publishedAt: DateTime.parse(json['published_at']! as String),
    notifiedAt: _date(json['notified_at']),
    retractedAt: _date(json['retracted_at']),
    updatedAt: _date(json['updated_at']),
    manual: json['manual'] == true,
    excerpt: json['excerpt'] as String?,
    signals: [
      for (final s in (json['signals'] as List<Object?>?) ?? const [])
        if (s is String) s,
    ],
    reportsCount: (json['reports_count'] as num?)?.toInt() ?? 1,
    confirmations: (json['confirmations'] as num?)?.toInt() ?? 0,
    imagePath: json['image_path'] as String?,
    imageAlt: json['image_alt'] as String?,
    pinned: json['pinned'] == true,
    expiresAt: _date(json['expires_at']),
  );

  final String id;
  final ReportKind kind;
  final String element;
  final String title;
  final String body;

  /// `danger` ou `attention`.
  final String level;
  final DateTime publishedAt;
  final DateTime? notifiedAt;
  final DateTime? retractedAt;
  final DateTime? updatedAt;

  /// Écrite à la main par un administrateur (sans signalement).
  final bool manual;

  /// Extrait du message d'où vient l'élément (chiffres masqués).
  final String? excerpt;

  /// Indices relevés par SafeLink au moment du signalement.
  final List<String> signals;

  /// Signalements du même élément.
  final int reportsCount;

  /// « Je l'ai reçu aussi ».
  final int confirmations;

  /// Capture publiée avec l'alerte (dossier public `alertes`).
  final String? imagePath;

  /// Description de l'image d'une alerte écrite à la main, lue à voix
  /// haute (lot 5b).
  final String? imageAlt;

  /// Épinglée en tête de la liste.
  final bool pinned;

  /// Date de fin : l'alerte disparaît ensuite.
  final DateTime? expiresAt;

  /// Personnes qui ont signalé ou reçu l'élément.
  int get people => reportsCount + confirmations;

  /// L'extrait de l'alerte présenté comme un message (fiche d'une capture).
  CommunityAlert asMessage() => CommunityAlert(
    id: id,
    kind: ReportKind.message,
    element: excerpt ?? element,
    title: title,
    body: body,
    level: level,
    publishedAt: publishedAt,
    excerpt: excerpt ?? element,
  );

  /// Même alerte, avec [confirmations] mis à jour.
  CommunityAlert withConfirmations(int confirmations) => CommunityAlert(
    id: id,
    kind: kind,
    element: element,
    title: title,
    body: body,
    level: level,
    publishedAt: publishedAt,
    notifiedAt: notifiedAt,
    retractedAt: retractedAt,
    updatedAt: updatedAt,
    manual: manual,
    excerpt: excerpt,
    signals: signals,
    reportsCount: reportsCount,
    confirmations: confirmations,
    imagePath: imagePath,
    imageAlt: imageAlt,
    pinned: pinned,
    expiresAt: expiresAt,
  );
}

/// Signalement reçu, vu par l'administrateur.
@immutable
final class PendingReport {
  /// Crée le signalement.
  const new({
    required this.id,
    required this.createdAt,
    required this.kind,
    required this.element,
    required this.level,
    required this.motive,
    required this.signals,
    this.excerpt,
    this.comment,
    this.appVersion,
    this.status = 'pending',
    this.adminNote,
    this.withAccount = false,
    this.duplicates = 1,
    this.reviewedAt,
    this.imagePath,
    this.rejectReason,
    this.analysis,
  });

  /// Lit une ligne de la table `reports` (ou de `admin_reports`).
  factory fromJson(Map<String, Object?> json) => PendingReport(
    id: json['id']! as String,
    createdAt: DateTime.parse(json['created_at']! as String),
    kind: ReportKind.of(json['kind']! as String),
    element: json['element']! as String,
    excerpt: json['excerpt'] as String?,
    level: json['level']! as String,
    motive: ReportMotive.of(json['motive']! as String),
    signals: [
      for (final s in (json['signals'] as List<Object?>?) ?? const [])
        if (s is String) s,
    ],
    comment: json['comment'] as String?,
    appVersion: json['app_version'] as String?,
    status: json['status'] as String? ?? 'pending',
    adminNote: json['admin_note'] as String?,
    withAccount: json['with_account'] == true,
    duplicates: (json['duplicates'] as num?)?.toInt() ?? 1,
    reviewedAt: _date(json['reviewed_at']),
    imagePath: json['image_path'] as String?,
    rejectReason: json['reject_reason'] as String?,
    analysis: ReportAnalysis.fromJson(json['analysis']),
  );

  /// Analyse vue par la personne, jointe au signalement (depuis le
  /// 15/12/2026) ; `null` pour un ancien signalement.
  final ReportAnalysis? analysis;

  final String id;
  final DateTime createdAt;
  final ReportKind kind;
  final String element;
  final String? excerpt;
  final String level;
  final ReportMotive motive;
  final List<String> signals;
  final String? comment;

  /// « pending », « validated » ou « rejected ».
  final String status;

  /// Note interne de l'administrateur.
  final String? adminNote;

  /// Envoyé avec un compte.
  final bool withAccount;

  /// Nombre de signalements du même élément (lui compris).
  final int duplicates;
  final DateTime? reviewedAt;
  final String? appVersion;

  /// Capture d'un signalement « photo », dans le dossier privé.
  final String? imagePath;

  /// Motif du refus (`not_scam`, `duplicate`…), s'il a été choisi.
  final String? rejectReason;
}

/// Vie d'une alerte dans la console (10/12/2026).
final class AlertLife {
  const new({
    this.perDay = const [],
    this.total = 0,
    this.last,
    this.history = const [],
  });

  factory fromJson(Map<String, Object?> json) => AlertLife(
    perDay: [
      for (final row in (json['per_day'] as List<Object?>?) ?? const [])
        if (row is Map<String, Object?>)
          (
            day:
                DateTime.tryParse(row['day'] as String? ?? '') ??
                DateTime(2026),
            count: (row['count'] as num?)?.toInt() ?? 0,
          ),
    ],
    total: (json['total'] as num?)?.toInt() ?? 0,
    last: _date(json['last']),
    history: [
      for (final row in (json['history'] as List<Object?>?) ?? const [])
        if (row is Map<String, Object?>)
          (
            at: _date(row['at']) ?? DateTime(2026),
            action: row['action'] as String? ?? '',
            by: row['admin_email'] as String?,
          ),
    ],
  );

  /// « Je l'ai reçu aussi » par jour, des 7 derniers jours.
  final List<({DateTime day, int count})> perDay;
  final int total;

  /// Dernier « Je l'ai reçu aussi ».
  final DateTime? last;

  /// Actions de l'équipe sur l'alerte, de la plus récente à la plus ancienne.
  final List<({DateTime at, String action, String? by})> history;
}

/// Contexte d'un élément signalé (panneau « Enquête ») : décisions passées
/// et fiabilité des personnes qui l'ont signalé, en nombres seulement.
final class ReportContext {
  const new({
    this.validated = 0,
    this.rejected = 0,
    this.lastDecision,
    this.anonymous = 0,
    this.people = 0,
    this.peopleReports = 0,
    this.peopleValidated = 0,
  });

  factory fromJson(Map<String, Object?> json) {
    int n(String key) => (json[key] as num?)?.toInt() ?? 0;
    return ReportContext(
      validated: n('validated'),
      rejected: n('rejected'),
      lastDecision: _date(json['last_decision']),
      anonymous: n('anonymous'),
      people: n('people'),
      peopleReports: n('people_reports'),
      peopleValidated: n('people_validated'),
    );
  }

  /// Signalements du même élément déjà publiés, ou refusés.
  final int validated;
  final int rejected;
  final DateTime? lastDecision;

  /// Signalements du même élément envoyés sans compte.
  final int anonymous;

  /// Personnes (avec un compte) qui ont signalé cet élément, et l'ensemble
  /// de leurs signalements, publiés ou non.
  final int people;
  final int peopleReports;
  final int peopleValidated;
}

/// Session d'un compte (administrateur pour l'instant).
@immutable
final class AccountSession {
  /// Crée la session.
  const new({
    required this.accessToken,
    required this.refreshToken,
    required this.expiresAt,
    required this.email,
    required this.isAdmin,
    this.userId = '',
    this.name,
    this.provider = 'email',
    this.isModerator = false,
  });

  /// Lit la réponse de `auth/v1/token` ou `auth/v1/verify`.
  factory fromJson(Map<String, Object?> json, {DateTime? now}) {
    final user = json['user'] as Map<String, Object?>? ?? const {};
    final expiresIn = (json['expires_in'] as num?)?.toInt() ?? 3600;
    return AccountSession(
      accessToken: json['access_token']! as String,
      refreshToken: json['refresh_token']! as String,
      expiresAt: (now ?? DateTime.now()).add(Duration(seconds: expiresIn)),
      email: '',
      isAdmin: false,
    ).withUser(user);
  }

  /// Relit une session enregistrée.
  factory decode(String text) {
    final json = jsonDecode(text) as Map<String, Object?>;
    return AccountSession(
      accessToken: json['access']! as String,
      refreshToken: json['refresh']! as String,
      expiresAt: DateTime.parse(json['expires']! as String),
      email: json['email']! as String,
      isAdmin: json['admin'] == true,
      isModerator: json['moderator'] == true,
      userId: json['id'] as String? ?? '',
      name: json['name'] as String?,
      provider: json['provider'] as String? ?? 'email',
    );
  }

  final String accessToken;
  final String refreshToken;
  final DateTime expiresAt;
  final String email;
  final bool isAdmin;

  /// Rôle « modérateur » (étape 3) : signalements et alertes, sans les
  /// comptes ni le journal.
  final bool isModerator;

  /// Administrateur ou modérateur : la console s'ouvre.
  bool get isStaff => isAdmin || isModerator;

  /// Identifiant du compte (Supabase).
  final String userId;

  /// Nom choisi, ou celui du compte Google.
  final String? name;

  /// « email » ou « google ».
  final String provider;

  /// Nom à afficher : le nom, sinon le début de l'adresse.
  String get displayName {
    final chosen = name?.trim() ?? '';
    if (chosen.isNotEmpty) return chosen;
    final at = email.indexOf('@');
    return at > 0 ? email.substring(0, at) : email;
  }

  /// Même session, avec les informations du compte [user] (réponse de
  /// `auth/v1/user`).
  AccountSession withUser(Map<String, Object?> user) {
    final meta = user['app_metadata'] as Map<String, Object?>? ?? const {};
    final data = user['user_metadata'] as Map<String, Object?>? ?? const {};
    final chosen = switch (data) {
      {'name': final String n} when n.trim().isNotEmpty => n,
      {'full_name': final String n} when n.trim().isNotEmpty => n,
      _ => null,
    };
    return AccountSession(
      accessToken: accessToken,
      refreshToken: refreshToken,
      expiresAt: expiresAt,
      email: user['email'] as String? ?? email,
      isAdmin: user.containsKey('app_metadata')
          ? meta['role'] == 'admin'
          : isAdmin,
      isModerator: user.containsKey('app_metadata')
          ? meta['role'] == 'moderateur'
          : isModerator,
      userId: user['id'] as String? ?? userId,
      name: chosen ?? name,
      provider: meta['provider'] as String? ?? provider,
    );
  }

  /// Vrai si le jeton expire dans moins d'une minute.
  bool expiredAt(DateTime now) =>
      !now.isBefore(expiresAt.subtract(const Duration(minutes: 1)));

  /// Texte enregistré (stockage chiffré du téléphone).
  String encode() => jsonEncode({
    'access': accessToken,
    'refresh': refreshToken,
    'expires': expiresAt.toIso8601String(),
    'email': email,
    'admin': isAdmin,
    'moderator': isModerator,
    'id': userId,
    'name': name,
    'provider': provider,
  });
}

/// Code reçu par e-mail : confirmation d'un compte ou nouveau mot de passe.
enum EmailCodeKind {
  signup('email'),
  recovery('recovery'),

  /// Nouvelle adresse e-mail (code envoyé à la nouvelle adresse).
  emailChange('email_change');

  new(this.wire);

  final String wire;
}

/// Un signalement de l'utilisateur, avec son état.
final class MyReport {
  const new({
    required this.id,
    required this.createdAt,
    required this.kind,
    required this.element,
    required this.status,
    this.excerpt,
    this.motive = ReportMotive.other,
    this.comment,
    this.archivedAt,
    this.editedAt,
    this.hasImage = false,
    this.alertReports,
    this.alertConfirmations = 0,
    this.rejectReason,
    this.analysis,
    this.level,
  });

  factory fromJson(Map<String, Object?> json) {
    final alert = switch (json['alerts']) {
      [final Map<String, Object?> a, ...] when a['retracted_at'] == null => a,
      final Map<String, Object?> a when a['retracted_at'] == null => a,
      _ => null,
    };
    return MyReport(
      id: json['id']! as String,
      createdAt: DateTime.parse(json['created_at']! as String),
      kind: ReportKind.of(json['kind'] as String? ?? 'link'),
      element: json['element'] as String? ?? '',
      status: json['status'] as String? ?? 'pending',
      excerpt: json['excerpt'] as String?,
      motive: ReportMotive.values.firstWhere(
        (m) => m.code == json['motive'],
        orElse: () => ReportMotive.other,
      ),
      comment: json['comment'] as String?,
      archivedAt: switch (json['archived_at']) {
        final String at => DateTime.parse(at),
        _ => null,
      },
      editedAt: switch (json['edited_at']) {
        final String at => DateTime.parse(at),
        _ => null,
      },
      hasImage: json['image_path'] is String,
      alertReports: (alert?['reports_count'] as num?)?.toInt(),
      alertConfirmations: (alert?['confirmations'] as num?)?.toInt() ?? 0,
      rejectReason: json['reject_reason'] as String?,
      analysis: ReportAnalysis.fromJson(json['analysis']),
      level: json['level'] as String?,
    );
  }

  /// Motif du refus choisi par l'équipe ; la phrase montrée en dépend.
  final String? rejectReason;

  /// Analyse que SafeLink a montrée, jointe au signalement.
  final ReportAnalysis? analysis;

  /// Niveau de l'avis de SafeLink (`danger`, `attention`, `incertain`).
  final String? level;

  final String id;
  final DateTime createdAt;
  final ReportKind kind;
  final String element;

  /// « pending », « validated » ou « rejected ».
  final String status;
  final String? excerpt;
  final ReportMotive motive;
  final String? comment;

  /// Rangé dans « Archivés ».
  final DateTime? archivedAt;

  /// Modifié par son auteur (et renvoyé en examen).
  final DateTime? editedAt;

  /// Une capture (floutée) accompagne le signalement.
  final bool hasImage;

  /// Alerte publiée à partir du signalement : nombre de signalements
  /// regroupés et de « Je l'ai reçu aussi » ; `null` sans alerte en ligne.
  final int? alertReports;
  final int alertConfirmations;

  bool get pending => status == 'pending';
  bool get validated => status == 'validated';
  bool get rejected => status == 'rejected';
  bool get archived => archivedAt != null;

  /// Modifiable par son auteur : en attente ou refusé (il repasse en
  /// examen).
  bool get editable => pending || rejected;
}

/// Erreur d'un appel au serveur.
final class CommunityException implements Exception {
  /// Crée l'erreur.
  const new(this.status, [this.code]);

  /// Code HTTP (0 : pas de réponse).
  final int status;

  /// Code d'erreur du serveur, s'il y en a un.
  final String? code;

  @override
  String toString() => 'CommunityException($status, $code)';
}

/// Réponse HTTP lue.
typedef CommunityReply = (int status, Object? body);

/// Requêtes HTTPS vers le serveur ; remplacé dans les tests.
abstract interface class CommunityTransport {
  /// Envoie la requête [method] à [uri], avec [headers] et le corps JSON
  /// [body].
  Future<CommunityReply> send(
    String method,
    Uri uri, {
    Map<String, String> headers = const {},
    Object? body,
  });

  /// Télécharge [uri] (une capture) : statut et octets, `null` en cas
  /// d'échec ou au-delà de [maxBytes].
  Future<(int, Uint8List?)> download(
    Uri uri, {
    Map<String, String> headers = const {},
    int maxBytes = 3 * 1024 * 1024,
  });
}

/// Transport réel, sans cookie. Les connexions au serveur sont gardées
/// ouvertes un moment et réutilisées : la console envoie beaucoup de
/// requêtes, et ouvrir une connexion sécurisée à chaque fois (plusieurs
/// allers-retours jusqu'au serveur) rendait le chargement lent.
final class IoCommunityTransport implements CommunityTransport {
  const new({this.timeout = const Duration(seconds: 15)});

  final Duration timeout;

  /// Client partagé par toutes les requêtes.
  static final HttpClient _client = HttpClient()
    ..connectionTimeout = const Duration(seconds: 15)
    ..idleTimeout = const Duration(seconds: 30)
    ..maxConnectionsPerHost = 6
    ..userAgent = 'SafeLink';

  Future<HttpClientResponse> _open(
    String method,
    Uri uri,
    Map<String, String> headers,
    Object? body,
    void Function(HttpClientRequest) keep,
  ) async {
    final request = await _client.openUrl(method, uri).timeout(timeout);
    keep(request);
    request.followRedirects = false;
    headers.forEach(request.headers.set);
    if (body != null) {
      request.headers.set(
        HttpHeaders.contentTypeHeader,
        'application/json; charset=utf-8',
      );
      request.add(utf8.encode(jsonEncode(body)));
    }
    return await request.close().timeout(timeout);
  }

  @override
  Future<CommunityReply> send(
    String method,
    Uri uri, {
    Map<String, String> headers = const {},
    Object? body,
  }) async {
    if (uri.scheme != 'https') return (0, null);
    HttpClientRequest? request;
    try {
      final response = await _open(
        method,
        uri,
        headers,
        body,
        (r) => request = r,
      );
      final bytes = <int>[];
      await for (final chunk in response.timeout(timeout)) {
        bytes.addAll(chunk);
        if (bytes.length > 512 * 1024) {
          request?.abort();
          return (response.statusCode, null);
        }
      }
      if (bytes.isEmpty) return (response.statusCode, null);
      try {
        return (response.statusCode, jsonDecode(utf8.decode(bytes)));
      } on FormatException {
        return (response.statusCode, null);
      }
    } on Object {
      // Délai dépassé ou réseau coupé : la connexion est abandonnée, pour
      // ne pas être réutilisée à moitié lue.
      request?.abort();
      return (0, null);
    }
  }

  @override
  Future<(int, Uint8List?)> download(
    Uri uri, {
    Map<String, String> headers = const {},
    int maxBytes = 3 * 1024 * 1024,
  }) async {
    if (uri.scheme != 'https') return (0, null);
    HttpClientRequest? request;
    try {
      final response = await _open(
        'GET',
        uri,
        headers,
        null,
        (r) => request = r,
      );
      final bytes = BytesBuilder(copy: false);
      await for (final chunk in response.timeout(const Duration(seconds: 30))) {
        bytes.add(chunk);
        if (bytes.length > maxBytes) {
          request?.abort();
          return (response.statusCode, null);
        }
      }
      return (
        response.statusCode,
        response.statusCode == 200 ? bytes.takeBytes() : null,
      );
    } on Object {
      request?.abort();
      return (0, null);
    }
  }
}

/// Transport des signalements ; remplacé dans les tests.
final Provider<CommunityTransport> communityTransportProvider = Provider(
  (ref) => kIsWeb ? HttpCommunityTransport() : const IoCommunityTransport(),
);

/// Appels au serveur des signalements.
final class CommunityApi {
  /// Crée l'accès ; [baseUrl] et [anonKey] : projet Supabase.
  const new(this.transport, {required this.baseUrl, required this.anonKey});

  final CommunityTransport transport;
  final String baseUrl;
  final String anonKey;

  Map<String, String> _headers([String? token]) => {
    'apikey': anonKey,
    'authorization': 'Bearer ${token ?? anonKey}',
  };

  Uri _uri(String path, [Map<String, String>? query]) =>
      Uri.parse('$baseUrl$path').replace(queryParameters: query);

  /// Envoie un signalement.
  Future<ReportSendResult> report(
    ReportDraft draft, {
    required String installation,
    required String appVersion,
    AccountSession? session,
  }) async {
    final (status, _) = await transport.send(
      'POST',
      _uri('/functions/v1/signaler'),
      // Avec un compte : le signalement apparaît dans « Mes signalements ».
      headers: _headers(session?.accessToken),
      body: draft.toJson(installation: installation, appVersion: appVersion),
    );
    return switch (status) {
      201 || 200 => ReportSendResult.sent,
      429 => ReportSendResult.limit,
      _ => ReportSendResult.failed,
    };
  }

  /// Envoie un retour « Ce résultat est faux ? » (étape 4b) : [body] ne
  /// porte que le type, le verdict, les noms de sites, les codes des indices
  /// et un commentaire facultatif.
  Future<ReportSendResult> feedback(
    Map<String, Object?> body, {
    required String installation,
    AccountSession? session,
  }) async {
    final (status, _) = await transport.send(
      'POST',
      _uri('/functions/v1/retour'),
      headers: _headers(session?.accessToken),
      body: {...body, 'installation': installation},
    );
    return switch (status) {
      201 || 200 => ReportSendResult.sent,
      429 => ReportSendResult.limit,
      _ => ReportSendResult.failed,
    };
  }

  /// Retours « résultat faux » pour l'équipe : à traiter ([handled] faux)
  /// ou traités.
  Future<List<AdminFeedback>> adminFeedback(
    AccountSession session, {
    bool handled = false,
    int limit = 100,
  }) async {
    final (code, body) = await transport.send(
      'GET',
      _uri('/rest/v1/feedback', {
        'select': '*',
        'status': 'eq.${handled ? 'traite' : 'nouveau'}',
        'order': 'created_at.desc',
        'limit': '$limit',
      }),
      headers: _headers(session.accessToken),
    );
    if (code != 200 || body is! List) throw CommunityException(code);
    return [
      for (final row in body)
        if (row is Map<String, Object?>) AdminFeedback.fromJson(row),
    ];
  }

  /// Photos de profil à modérer, les plus récentes d'abord.
  Future<List<AdminAvatar>> adminAvatars(
    AccountSession session, {
    int limit = 60,
  }) async {
    final (code, body) = await transport.send(
      'POST',
      _uri('/rest/v1/rpc/admin_avatars'),
      headers: _headers(session.accessToken),
      body: {'max_rows': limit},
    );
    if (code != 200 || body is! List) throw CommunityException(code);
    return [
      for (final row in body)
        if (row is Map<String, Object?>) AdminAvatar.fromJson(row),
    ];
  }

  /// Capture publiée avec une alerte ; `null` si elle ne se charge pas.
  Future<Uint8List?> alertImage(String path) async {
    final (status, bytes) = await transport.download(
      _uri('/storage/v1/object/public/alertes/${Uri.encodeComponent(path)}'),
      headers: _headers(),
    );
    return status == 200 ? bytes : null;
  }

  /// Image d'un contenu de la console (dossier public [bucket] :
  /// `contenus`, ou `alertes` pour une alerte écrite à la main).
  Future<Uint8List?> contentImage(
    String path, {
    String bucket = 'contenus',
  }) async {
    final (status, bytes) = await transport.download(
      _uri('/storage/v1/object/public/$bucket/${Uri.encodeComponent(path)}'),
      headers: _headers(),
    );
    return status == 200 ? bytes : null;
  }

  /// Dépose une image de contenu ([bytes] : PNG préparé sur le téléphone)
  /// et rend le nom que le serveur lui a donné.
  Future<String> uploadContentImage(
    AccountSession session,
    Uint8List bytes, {
    String bucket = 'contenus',
  }) async {
    final reply = await adminAction(session, {
      'action': 'image_envoyer',
      'image': base64Encode(bytes),
      'dossier': bucket,
    });
    return switch (reply) {
      {'image_path': final String path} => path,
      _ => throw const CommunityException(500),
    };
  }

  /// Capture d'un signalement « photo », pour l'administrateur.
  Future<Uint8List?> reportImage(AccountSession session, String path) async {
    final (status, bytes) = await transport.download(
      _uri(
        '/storage/v1/object/authenticated/signalements/'
        '${Uri.encodeComponent(path)}',
      ),
      headers: _headers(session.accessToken),
    );
    return status == 200 ? bytes : null;
  }

  /// Arnaques du moment publiées depuis la console (toutes, publiées ou
  /// non, pour l'équipe avec [token]).
  Future<List<RemoteScam>> scamAlerts({String? token}) async {
    final (status, body) = await transport.send(
      'GET',
      _uri('/rest/v1/scam_alerts', {
        'select': '*',
        'order': 'since.desc',
        'limit': '100',
      }),
      headers: _headers(token),
    );
    if (status != 200 || body is! List) throw CommunityException(status);
    return [
      for (final row in body)
        if (row is Map<String, Object?>) ?RemoteScam.tryParse(row),
    ];
  }

  /// Annonces en cours (toutes pour l'équipe avec [token]).
  Future<List<Announcement>> announcements({String? token}) async {
    final (status, body) = await transport.send(
      'GET',
      _uri('/rest/v1/announcements', {
        'select': '*',
        'order': 'created_at.desc',
        'limit': '50',
      }),
      headers: _headers(token),
    );
    if (status != 200 || body is! List) throw CommunityException(status);
    return [
      for (final row in body)
        if (row is Map<String, Object?>) Announcement.fromJson(row),
    ];
  }

  /// Lignes d'un contenu de la console (étape 4c : `official_brands`,
  /// `tip_sheets`, `quiz_questions`) : publiées, ou toutes pour l'équipe
  /// avec [token].
  Future<List<Map<String, Object?>>> contentRows(
    String table, {
    String? token,
  }) async {
    final (status, body) = await transport.send(
      'GET',
      _uri('/rest/v1/$table', {
        'select': '*',
        'order': 'created_at.asc',
        'limit': '200',
      }),
      headers: _headers(token),
    );
    if (status != 200 || body is! List) throw CommunityException(status);
    return [
      for (final row in body)
        if (row is Map<String, Object?>) row,
    ];
  }

  /// Réglages à distance.
  Future<RemoteSettings> settings() async {
    final (status, body) = await transport.send(
      'GET',
      _uri('/rest/v1/app_settings', {'select': 'key,value'}),
      headers: _headers(),
    );
    if (status != 200 || body is! List) throw CommunityException(status);
    return RemoteSettings.fromRows(body);
  }

  /// « Je l'ai reçu aussi » : rend le nombre de confirmations de l'alerte.
  Future<int> confirmAlert(
    String alertId, {
    required String installation,
    AccountSession? session,
  }) async {
    final (status, reply) = await transport.send(
      'POST',
      _uri('/functions/v1/confirmer'),
      headers: _headers(session?.accessToken),
      body: {'id': alertId, 'installation': installation},
    );
    _check(status, reply);
    return switch (reply) {
      {'confirmations': final num n} => n.toInt(),
      _ => throw CommunityException(status),
    };
  }

  /// Alertes publiées, des plus récentes aux plus anciennes.
  Future<List<CommunityAlert>> alerts({int limit = 50, String? token}) async {
    final (status, body) = await transport.send(
      'GET',
      _uri('/rest/v1/alerts', {
        'select': '*',
        'order': 'pinned.desc,published_at.desc',
        'limit': '$limit',
      }),
      headers: _headers(token),
    );
    if (status != 200 || body is! List) throw CommunityException(status);
    return [
      for (final row in body)
        if (row is Map<String, Object?>) CommunityAlert.fromJson(row),
    ];
  }

  /// Connexion par e-mail et mot de passe.
  Future<AccountSession> signIn(String email, String password) =>
      _token({'email': email.trim(), 'password': password}, 'password');

  /// Renouvelle la session.
  Future<AccountSession> refresh(AccountSession session) =>
      _token({'refresh_token': session.refreshToken}, 'refresh_token');

  Future<AccountSession> _token(Map<String, String> body, String grant) async {
    final (status, reply) = await transport.send(
      'POST',
      _uri('/auth/v1/token', {'grant_type': grant}),
      headers: _headers(),
      body: body,
    );
    if (status != 200 || reply is! Map<String, Object?>) {
      throw CommunityException(status, switch (reply) {
        {'error_code': final String code} => code,
        {'error': final String code} => code,
        _ => null,
      });
    }
    return AccountSession.fromJson(reply);
  }

  /// Déconnexion (le jeton est révoqué sur le serveur).
  Future<void> signOut(AccountSession session) async {
    await transport.send(
      'POST',
      _uri('/auth/v1/logout'),
      headers: _headers(session.accessToken),
    );
  }

  /// Crée un compte ; [name] est facultatif. Rend la session si le compte
  /// est ouvert tout de suite, `null` si un code de confirmation a été
  /// envoyé par e-mail.
  Future<AccountSession?> signUp(
    String email,
    String password, {
    String? name,
  }) async {
    final (status, reply) = await transport.send(
      'POST',
      _uri('/auth/v1/signup'),
      headers: _headers(),
      body: {
        'email': email.trim(),
        'password': password,
        if (name != null && name.trim().isNotEmpty)
          'data': {'name': name.trim()},
      },
    );
    _check(status, reply);
    return reply is Map<String, Object?> && reply['access_token'] is String
        ? AccountSession.fromJson(reply)
        : null;
  }

  /// Vérifie le [code] reçu par e-mail.
  Future<AccountSession> verifyCode(
    String email,
    String code,
    EmailCodeKind kind,
  ) async {
    final (status, reply) = await transport.send(
      'POST',
      _uri('/auth/v1/verify'),
      headers: _headers(),
      body: {'type': kind.wire, 'email': email.trim(), 'token': code.trim()},
    );
    _check(status, reply);
    return AccountSession.fromJson(reply! as Map<String, Object?>);
  }

  /// Renvoie le code de confirmation d'un compte.
  Future<void> resendCode(String email) async {
    final (status, reply) = await transport.send(
      'POST',
      _uri('/auth/v1/resend'),
      headers: _headers(),
      body: {'type': 'signup', 'email': email.trim()},
    );
    _check(status, reply);
  }

  /// Envoie un code pour choisir un nouveau mot de passe.
  Future<void> recover(String email) async {
    final (status, reply) = await transport.send(
      'POST',
      _uri('/auth/v1/recover'),
      headers: _headers(),
      body: {'email': email.trim()},
    );
    _check(status, reply);
  }

  /// Connexion avec le jeton d'identité d'un compte Google.
  Future<AccountSession> signInWithGoogle(String idToken) =>
      _token({'provider': 'google', 'id_token': idToken}, 'id_token');

  /// Connexion avec le jeton d'identité d'un compte Apple ; [nonce] est la
  /// valeur d'origine dont l'empreinte SHA-256 a été donnée à Apple.
  Future<AccountSession> signInWithApple(String idToken, String nonce) =>
      _token({
        'provider': 'apple',
        'id_token': idToken,
        'nonce': nonce,
      }, 'id_token');

  /// Fournisseurs de connexion activés sur le serveur (`auth/v1/settings`) :
  /// par exemple `{'email', 'google'}`. Ensemble vide si la réponse manque.
  Future<Set<String>> authProviders() async {
    final (status, reply) = await transport.send(
      'GET',
      _uri('/auth/v1/settings'),
      headers: _headers(),
    );
    if (status != 200 || reply is! Map<String, Object?>) return const {};
    final external = reply['external'];
    if (external is! Map<String, Object?>) return const {};
    return {
      for (final MapEntry(:key, :value) in external.entries)
        if (value == true) key,
    };
  }

  /// Informations à jour du compte (nom, rôle).
  Future<AccountSession> currentUser(AccountSession session) async {
    final (status, reply) = await transport.send(
      'GET',
      _uri('/auth/v1/user'),
      headers: _headers(session.accessToken),
    );
    _check(status, reply);
    return session.withUser(reply! as Map<String, Object?>);
  }

  /// Demande à changer d'adresse e-mail : un code est envoyé à
  /// [email] ; l'ancienne adresse reste active tant qu'il n'est pas saisi.
  Future<void> requestEmailChange(AccountSession session, String email) async {
    final (status, reply) = await transport.send(
      'PUT',
      _uri('/auth/v1/user'),
      headers: _headers(session.accessToken),
      body: {'email': email.trim()},
    );
    _check(status, reply);
  }

  /// Bio et ville du profil (visibles de l'équipe seulement).
  Future<void> setProfile(
    AccountSession session, {
    required String bio,
    required String city,
  }) => _account(session, {'action': 'profil', 'bio': bio, 'city': city});

  /// Change le nom ou le mot de passe du compte.
  Future<AccountSession> updateAccount(
    AccountSession session, {
    String? name,
    String? password,
  }) async {
    final (status, reply) = await transport.send(
      'PUT',
      _uri('/auth/v1/user'),
      headers: _headers(session.accessToken),
      body: {
        'password': ?password,
        if (name != null) 'data': {'name': name.trim()},
      },
    );
    _check(status, reply);
    return session.withUser(reply! as Map<String, Object?>);
  }

  /// Supprime le compte (ses signalements restent, sans lien avec lui).
  Future<void> deleteAccount(AccountSession session) async {
    final (status, reply) = await transport.send(
      'POST',
      _uri('/functions/v1/compte'),
      headers: _headers(session.accessToken),
      body: {'action': 'supprimer'},
    );
    _check(status, reply);
  }

  /// Compteurs du compte (points, badges, photo de profil).
  Future<RewardStats> rewards(AccountSession session) async {
    final (status, body) = await transport.send(
      'POST',
      _uri('/rest/v1/rpc/my_rewards'),
      headers: _headers(session.accessToken),
      body: const <String, Object?>{},
    );
    _check(status, body);
    return body is Map<String, Object?>
        ? RewardStats.fromJson(body)
        : const RewardStats();
  }

  /// Compteurs d'un compte donné, pour sa fiche dans la console (équipe).
  Future<RewardStats> adminRewards(
    AccountSession session,
    String userId,
  ) async {
    final (status, body) = await transport.send(
      'POST',
      _uri('/rest/v1/rpc/admin_rewards'),
      headers: _headers(session.accessToken),
      body: {'target': userId},
    );
    _check(status, body);
    return body is Map<String, Object?>
        ? RewardStats.fromJson(body)
        : const RewardStats();
  }

  /// Nouvelle photo de profil ([bytes] : PNG carré) ; rend son chemin et
  /// sa date.
  Future<(String, String?)> setAvatar(
    AccountSession session,
    Uint8List bytes,
  ) async {
    final (status, reply) = await transport.send(
      'POST',
      _uri('/functions/v1/compte'),
      headers: _headers(session.accessToken),
      body: {'action': 'photo', 'image': base64Encode(bytes)},
    );
    _check(status, reply);
    return switch (reply) {
      {'avatar_path': final String path} => (
        path,
        reply['avatar_updated_at'] as String?,
      ),
      _ => throw CommunityException(status),
    };
  }

  /// Modifie un de ses signalements (motif, commentaire et, pour une
  /// capture, le texte de l'alerte) : il repasse en examen.
  Future<void> editMyReport(
    AccountSession session,
    String id, {
    required ReportMotive motive,
    required String comment,
    String? text,
  }) => _account(session, {
    'action': 'modifier_signalement',
    'id': id,
    'motive': motive.code,
    'comment': comment,
    if (text case final t?) 'texte': clipReportText(t, maxReportElement),
  });

  /// Range un de ses signalements dans « Archivés », ou l'en ressort.
  Future<void> archiveMyReport(
    AccountSession session,
    String id, {
    required bool archived,
  }) => _account(session, {
    'action': 'archiver_signalement',
    'id': id,
    'archived': archived,
  });

  /// Supprime un de ses signalements (une alerte déjà publiée reste).
  Future<void> deleteMyReport(AccountSession session, String id) =>
      _account(session, {'action': 'supprimer_signalement', 'id': id});

  Future<void> _account(
    AccountSession session,
    Map<String, Object?> body,
  ) async {
    final (status, reply) = await transport.send(
      'POST',
      _uri('/functions/v1/compte'),
      headers: _headers(session.accessToken),
      body: body,
    );
    _check(status, reply);
  }

  /// Retire la photo de profil.
  Future<void> removeAvatar(AccountSession session) async {
    final (status, reply) = await transport.send(
      'POST',
      _uri('/functions/v1/compte'),
      headers: _headers(session.accessToken),
      body: {'action': 'retirer_photo'},
    );
    _check(status, reply);
  }

  /// Photo de profil du compte connecté.
  Future<Uint8List?> avatarImage(AccountSession session, String path) async {
    final (status, bytes) = await transport.download(
      _uri(
        '/storage/v1/object/authenticated/avatars/${Uri.encodeComponent(path)}',
      ),
      headers: _headers(session.accessToken),
      maxBytes: 1024 * 1024,
    );
    return status == 200 ? bytes : null;
  }

  /// Signalements envoyés avec ce compte.
  Future<List<MyReport>> myReports(AccountSession session) async {
    final (status, body) = await transport.send(
      'GET',
      _uri('/rest/v1/reports', {
        'select':
            'id,created_at,kind,element,excerpt,motive,comment,status,'
            'archived_at,edited_at,image_path,reject_reason,level,analysis,'
            'alerts(reports_count,confirmations,retracted_at)',
        'user_id': 'eq.${session.userId}',
        'order': 'created_at.desc',
        'limit': '100',
      }),
      headers: _headers(session.accessToken),
    );
    if (status != 200 || body is! List) throw CommunityException(status);
    return [
      for (final row in body)
        if (row is Map<String, Object?>) MyReport.fromJson(row),
    ];
  }

  static void _check(int status, Object? reply) {
    if (status >= 200 && status < 300) return;
    throw CommunityException(status, switch (reply) {
      {'error_code': final String code} => code,
      {'code': final String code} => code,
      {'error': final String code} => code,
      _ => null,
    });
  }

  /// Signalements en attente (administrateur).
  Future<List<PendingReport>> pendingReports(AccountSession session) async {
    final (status, body) = await transport.send(
      'GET',
      _uri('/rest/v1/reports', {
        'select': '*',
        'status': 'eq.pending',
        'order': 'created_at.desc',
        'limit': '100',
      }),
      headers: _headers(session.accessToken),
    );
    if (status != 200 || body is! List) throw CommunityException(status);
    return [
      for (final row in body)
        if (row is Map<String, Object?>) PendingReport.fromJson(row),
    ];
  }

  /// Valide un signalement : alerte publiée, et envoyée à tous si
  /// [notify]. Rend vrai si la notification est partie.
  Future<bool> validate(
    AccountSession session,
    String reportId, {
    required String title,
    required String body,
    required bool notify,
  }) async {
    final (status, reply) = await _publish(session, {
      'action': 'valider',
      'id': reportId,
      'title': title,
      'body': body,
      'notifier': notify,
    });
    if (status != 201) throw CommunityException(status);
    return reply is Map && reply['notified'] == true;
  }

  /// Refuse un signalement.
  Future<void> reject(AccountSession session, String reportId) async {
    final (status, _) = await _publish(session, {
      'action': 'refuser',
      'id': reportId,
    });
    if (status != 200) throw CommunityException(status);
  }

  /// Retire une alerte publiée.
  Future<void> retract(AccountSession session, String alertId) async {
    final (status, _) = await _publish(session, {
      'action': 'retirer',
      'id': alertId,
    });
    if (status != 200) throw CommunityException(status);
  }

  /// Réglage des courriels de l'équipe (administrateurs).
  Future<AdminMailSettings> adminMailSettings(AccountSession session) async {
    final (status, body) = await transport.send(
      'POST',
      _uri('/rest/v1/rpc/admin_mail_settings'),
      headers: _headers(session.accessToken),
      body: const <String, Object?>{},
    );
    if (status != 200 || body is! Map<String, Object?>) {
      throw CommunityException(status);
    }
    return AdminMailSettings.fromJson(body);
  }

  /// Enregistre le réglage des courriels de l'équipe (administrateurs).
  Future<void> adminMailSave(
    AccountSession session,
    AdminMailSettings settings,
  ) async {
    final (status, _) = await transport.send(
      'POST',
      _uri('/rest/v1/rpc/admin_mail_save'),
      headers: _headers(session.accessToken),
      body: settings.toSave(),
    );
    if (status != 200) throw CommunityException(status);
  }

  /// Appelle une fonction SQL de la console (administrateurs) :
  /// `admin_number_save`, `admin_number_remove`, `admin_numbers_order`.
  Future<void> adminRpc(
    AccountSession session,
    String name,
    Map<String, Object?> body,
  ) async {
    final (status, _) = await transport.send(
      'POST',
      _uri('/rest/v1/rpc/$name'),
      headers: _headers(session.accessToken),
      body: body,
    );
    if (status != 200 && status != 204) throw CommunityException(status);
  }

  /// Contexte d'un élément signalé, pour l'équipe (panneau « Enquête »).
  Future<ReportContext> adminReportContext(
    AccountSession session,
    ReportKind kind,
    String element,
  ) async {
    final (status, body) = await transport.send(
      'POST',
      _uri('/rest/v1/rpc/admin_report_context'),
      headers: _headers(session.accessToken),
      body: {'p_kind': kind.code, 'p_element': element},
    );
    if (status != 200 || body is! Map<String, Object?>) {
      throw CommunityException(status);
    }
    return ReportContext.fromJson(body);
  }

  /// Vie d'une alerte (console) : « Je l'ai reçu aussi » des 7 derniers
  /// jours et historique de l'équipe.
  Future<AlertLife> adminAlertLife(AccountSession session, String id) async {
    final (status, body) = await transport.send(
      'POST',
      _uri('/rest/v1/rpc/admin_alert_life'),
      headers: _headers(session.accessToken),
      body: {'p_alert': id},
    );
    if (status != 200 || body is! Map<String, Object?>) {
      throw CommunityException(status);
    }
    return AlertLife.fromJson(body);
  }

  /// Évènements notifiés sur le téléphone du membre connecté.
  Future<Set<String>> myTeamPush(AccountSession session) async {
    final (status, body) = await transport.send(
      'POST',
      _uri('/rest/v1/rpc/my_team_push'),
      headers: _headers(session.accessToken),
      body: const <String, Object?>{},
    );
    if (status != 200 || body is! List) throw CommunityException(status);
    return {
      for (final e in body)
        if (e is String) e,
    };
  }

  /// Enregistre les évènements notifiés sur le téléphone du membre.
  Future<void> myTeamPushSave(AccountSession session, Set<String> events) =>
      adminRpc(session, 'my_team_push_save', {'p_events': events.toList()});

  /// Statistiques du tableau de bord sur les [days] derniers jours.
  Future<AdminStats> adminStats(AccountSession session, {int days = 30}) async {
    final (status, body) = await transport.send(
      'POST',
      _uri('/rest/v1/rpc/admin_stats'),
      headers: _headers(session.accessToken),
      body: {'days': days},
    );
    if (status != 200 || body is! Map<String, Object?>) {
      throw CommunityException(status);
    }
    return AdminStats.fromJson(body);
  }

  /// Signalements filtrés (statut, type, recherche), les plus récents
  /// d'abord.
  Future<List<PendingReport>> adminReports(
    AccountSession session, {
    String? status,
    String? kind,
    String? search,
    int limit = 50,
    int offset = 0,
  }) async {
    final (code, body) = await transport.send(
      'POST',
      _uri('/rest/v1/rpc/admin_reports'),
      headers: _headers(session.accessToken),
      body: {
        'status_filter': status,
        'kind_filter': kind,
        'search': (search?.trim().isEmpty ?? true) ? null : search!.trim(),
        'max_rows': limit,
        'skip': offset,
      },
    );
    if (code != 200 || body is! List) throw CommunityException(code);
    return [
      for (final row in body)
        if (row is Map<String, Object?>) PendingReport.fromJson(row),
    ];
  }

  /// Comptes, les plus récents d'abord.
  Future<List<AdminUser>> adminUsers(
    AccountSession session, {
    String? search,
    int limit = 100,
  }) async {
    final (code, body) = await transport.send(
      'POST',
      _uri('/rest/v1/rpc/admin_users'),
      headers: _headers(session.accessToken),
      body: {
        'search': (search?.trim().isEmpty ?? true) ? null : search!.trim(),
        'max_rows': limit,
        'skip': 0,
      },
    );
    if (code != 200 || body is! List) throw CommunityException(code);
    return [
      for (final row in body)
        if (row is Map<String, Object?>) AdminUser.fromJson(row),
    ];
  }

  /// Journal des actions des administrateurs.
  Future<List<AdminLogEntry>> adminLog(
    AccountSession session, {
    int limit = 100,
    int offset = 0,
  }) async {
    final (code, body) = await transport.send(
      'GET',
      _uri('/rest/v1/admin_log', {
        'select': '*',
        'order': 'at.desc',
        'limit': '$limit',
        if (offset > 0) 'offset': '$offset',
      }),
      headers: _headers(session.accessToken),
    );
    if (code != 200 || body is! List) throw CommunityException(code);
    return [
      for (final row in body)
        if (row is Map<String, Object?>) AdminLogEntry.fromJson(row),
    ];
  }

  /// Action de la console (fonction `admin`) : rend la réponse du serveur.
  Future<Map<String, Object?>> adminAction(
    AccountSession session,
    Map<String, Object?> action,
  ) async {
    final (status, reply) = await transport.send(
      'POST',
      _uri('/functions/v1/admin'),
      headers: _headers(session.accessToken),
      body: action,
    );
    _check(status, reply);
    return reply is Map<String, Object?> ? reply : const {};
  }

  Future<CommunityReply> _publish(
    AccountSession session,
    Map<String, Object?> body,
  ) => transport.send(
    'POST',
    _uri('/functions/v1/publier'),
    headers: _headers(session.accessToken),
    body: body,
  );
}

/// Accès au serveur des signalements.
final Provider<CommunityApi> communityApiProvider = Provider(
  (ref) => CommunityApi(
    ref.watch(communityTransportProvider),
    baseUrl: communityUrl,
    anonKey: communityAnonKey,
  ),
);

/// Vrai si les signalements sont disponibles dans cette version ;
/// remplacé dans les tests.
final Provider<bool> communityEnabledProvider = Provider(
  (ref) => communityConfigured,
);

/// Identifiant aléatoire de l'installation, créé une fois et gardé sur le
/// téléphone. Il ne quitte le téléphone que pour limiter les signalements,
/// et le serveur n'en garde qu'une empreinte salée.
final Provider<String> installationIdProvider = Provider((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  const key = 'community_installation';
  final known = prefs.getString(key);
  if (known != null && RegExp(r'^[0-9a-f]{32}$').hasMatch(known)) {
    return known;
  }
  final random = Random.secure();
  final id = [
    for (var i = 0; i < 16; i++)
      random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ].join();
  unawaited(prefs.setString(key, id));
  return id;
});

DateTime? _date(Object? value) =>
    value is String ? DateTime.tryParse(value) : null;

/// Image d'un contenu de la console (lot 5b) : nom dans le dossier
/// `contenus` et description lue à voix haute.
typedef ContentImageRef = ({String path, String? alt});

/// Image d'une ligne de contenu ; `null` sans image.
ContentImageRef? contentImageOf(Map<String, Object?> json) =>
    switch (json['image_path']) {
      final String path when path.isNotEmpty => (
        path: path,
        alt: json['image_alt'] as String?,
      ),
      _ => null,
    };

/// Arnaque du moment publiée depuis la console (étape 4a, choix E1).
@immutable
final class RemoteScam {
  const new({
    required this.alert,
    this.published = true,
    this.image,
    this.publishAt,
    this.updatedAt,
  });

  /// Lit une ligne de `scam_alerts` ; `null` si elle est invalide.
  static RemoteScam? tryParse(Map<String, Object?> json) {
    final id = json['id'];
    final title = json['title'];
    final summary = json['summary'];
    final since = DateTime.tryParse(json['since'] as String? ?? '');
    if (id is! String || title is! String || summary is! String) return null;
    if (since == null) return null;
    return RemoteScam(
      alert: ScamAlert(
        id: id,
        title: title,
        summary: summary,
        signs: [
          for (final s in (json['signs'] as List<Object?>?) ?? const [])
            if (s is String) s,
        ],
        since: since,
        source: json['source'] as String?,
      ),
      published: json['published'] != false,
      image: contentImageOf(json),
      publishAt: _date(json['publish_at']),
      updatedAt: _date(json['updated_at']) ?? _date(json['created_at']),
    );
  }

  final ScamAlert alert;

  /// Dernière modification (fiche de la console).
  final DateTime? updatedAt;

  /// Faux : brouillon (ou retirée).
  final bool published;

  /// Publication programmée (console du 10/12/2026).
  final DateTime? publishAt;

  /// Visible par les utilisateurs à [now].
  bool visibleAt(DateTime now) =>
      published && !(publishAt?.isAfter(now) ?? false);

  /// Image choisie dans la console.
  final ContentImageRef? image;
}

/// Annonce de l'équipe SafeLink (étape 4a).
@immutable
final class Announcement {
  const new({
    required this.id,
    required this.title,
    required this.body,
    this.important = false,
    this.endsAt,
    this.published = true,
    this.image,
    this.startsAt,
    this.createdAt,
    this.updatedAt,
  });

  factory fromJson(Map<String, Object?> json) => Announcement(
    id: json['id'] as String? ?? '',
    title: json['title'] as String? ?? '',
    body: json['body'] as String? ?? '',
    important: json['level'] == 'important',
    endsAt: _date(json['ends_at']),
    published: json['published'] != false,
    image: contentImageOf(json),
    startsAt: _date(json['starts_at']),
    createdAt: _date(json['created_at']),
    updatedAt: _date(json['updated_at']),
  );

  final String id;
  final String title;
  final String body;
  final bool important;

  /// Création et dernière modification (fiches).
  final DateTime? createdAt;
  final DateTime? updatedAt;

  /// Date montrée aux utilisateurs : le début, sinon la création.
  DateTime? get shownAt => startsAt ?? createdAt;
  final DateTime? endsAt;
  final bool published;

  /// Début (programmé si dans le futur).
  final DateTime? startsAt;

  /// Visible par les utilisateurs à [now].
  bool visibleAt(DateTime now) =>
      published &&
      !(startsAt?.isAfter(now) ?? false) &&
      !(endsAt?.isBefore(now) ?? false);

  /// Image choisie dans la console.
  final ContentImageRef? image;
}

/// Réglages à distance (étape 4a) : maintenance, version minimale,
/// fonctions activables. Par défaut, tout fonctionne.
@immutable
final class RemoteSettings {
  const new({
    this.maintenance = false,
    this.maintenanceMessage = '',
    this.minBuild = 0,
    this.minVersionMessage = '',
    this.features = const {},
  });

  /// Lit les lignes de `app_settings`.
  factory fromRows(List<Object?> rows) {
    Map<String, Object?> of(String key) {
      for (final row in rows) {
        if (row
            case {'key': final String k, 'value': final Map<String, Object?> v}
            when k == key) {
          return v;
        }
      }
      return const {};
    }

    final maintenance = of('maintenance');
    final version = of('min_version');
    return RemoteSettings(
      maintenance: maintenance['active'] == true,
      maintenanceMessage: maintenance['message'] as String? ?? '',
      minBuild: (version['build'] as num?)?.toInt() ?? 0,
      minVersionMessage: version['message'] as String? ?? '',
      features: {
        for (final MapEntry(:key, :value) in of('features').entries)
          if (value is bool) key: value,
      },
    );
  }

  /// Relit [toJson].
  factory fromJson(Map<String, Object?> json) => RemoteSettings(
    maintenance: json['maintenance'] == true,
    maintenanceMessage: json['maintenance_message'] as String? ?? '',
    minBuild: (json['min_build'] as num?)?.toInt() ?? 0,
    minVersionMessage: json['min_version_message'] as String? ?? '',
    features: {
      for (final MapEntry(:key, :value)
          in ((json['features'] as Map<String, Object?>?) ?? const {}).entries)
        if (value is bool) key: value,
    },
  );

  final bool maintenance;
  final String maintenanceMessage;

  /// Numéro de version (Android) en dessous duquel la mise à jour est
  /// demandée ; 0 : aucune.
  final int minBuild;
  final String minVersionMessage;

  /// Fonctions activables : `signalements`, `audit_ia`, `photos`.
  final Map<String, bool> features;

  /// Vrai si la fonction [key] est active (oui par défaut).
  bool allows(String key) => features[key] ?? true;

  Map<String, Object?> toJson() => {
    'maintenance': maintenance,
    'maintenance_message': maintenanceMessage,
    'min_build': minBuild,
    'min_version_message': minVersionMessage,
    'features': features,
  };
}
