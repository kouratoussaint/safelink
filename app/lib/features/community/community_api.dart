import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart' show immutable;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:safelink/core/settings/preferences.dart';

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
  app('app');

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

  /// Copie avec un autre motif ou commentaire.
  ReportDraft copyWith({ReportMotive? motive, String? comment}) => ReportDraft(
    kind: kind,
    element: element,
    level: level,
    motive: motive ?? this.motive,
    excerpt: excerpt,
    signals: signals,
    comment: comment ?? this.comment,
  );

  /// Corps envoyé à la fonction `signaler`.
  Map<String, Object?> toJson({
    required String installation,
    required String appVersion,
  }) => {
    'kind': kind.code,
    'element': element,
    'excerpt': ?excerpt,
    'level': level,
    'signals': signals,
    'motive': motive.code,
    if (comment case final c? when c.trim().isNotEmpty) 'comment': c.trim(),
    'installation': installation,
    'app_version': appVersion,
  };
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
  });

  /// Lit une ligne de la table `reports`.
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
  );

  final String id;
  final DateTime createdAt;
  final ReportKind kind;
  final String element;
  final String? excerpt;
  final String level;
  final ReportMotive motive;
  final List<String> signals;
  final String? comment;
  final String? appVersion;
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
  });

  /// Lit la réponse de `auth/v1/token`.
  factory fromJson(Map<String, Object?> json, {DateTime? now}) {
    final user = json['user'] as Map<String, Object?>? ?? const {};
    final meta = user['app_metadata'] as Map<String, Object?>? ?? const {};
    final expiresIn = (json['expires_in'] as num?)?.toInt() ?? 3600;
    return AccountSession(
      accessToken: json['access_token']! as String,
      refreshToken: json['refresh_token']! as String,
      expiresAt: (now ?? DateTime.now()).add(Duration(seconds: expiresIn)),
      email: user['email'] as String? ?? '',
      isAdmin: meta['role'] == 'admin',
    );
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
    );
  }

  final String accessToken;
  final String refreshToken;
  final DateTime expiresAt;
  final String email;
  final bool isAdmin;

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
  });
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
}

/// Transport réel : une connexion par requête, sans cookie.
final class IoCommunityTransport implements CommunityTransport {
  const new({this.timeout = const Duration(seconds: 15)});

  final Duration timeout;

  @override
  Future<CommunityReply> send(
    String method,
    Uri uri, {
    Map<String, String> headers = const {},
    Object? body,
  }) async {
    if (uri.scheme != 'https') return (0, null);
    final client = HttpClient()
      ..connectionTimeout = timeout
      ..userAgent = 'SafeLink';
    try {
      final request = await client.openUrl(method, uri).timeout(timeout);
      request.followRedirects = false;
      headers.forEach(request.headers.set);
      if (body != null) {
        request.headers.set(
          HttpHeaders.contentTypeHeader,
          'application/json; charset=utf-8',
        );
        request.add(utf8.encode(jsonEncode(body)));
      }
      final response = await request.close().timeout(timeout);
      final bytes = <int>[];
      await for (final chunk in response.timeout(timeout)) {
        bytes.addAll(chunk);
        if (bytes.length > 512 * 1024) return (response.statusCode, null);
      }
      if (bytes.isEmpty) return (response.statusCode, null);
      try {
        return (response.statusCode, jsonDecode(utf8.decode(bytes)));
      } on FormatException {
        return (response.statusCode, null);
      }
    } on Object {
      return (0, null);
    } finally {
      client.close(force: true);
    }
  }
}

/// Transport des signalements ; remplacé dans les tests.
final Provider<CommunityTransport> communityTransportProvider = Provider(
  (ref) => const IoCommunityTransport(),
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
  }) async {
    final (status, _) = await transport.send(
      'POST',
      _uri('/functions/v1/signaler'),
      headers: _headers(),
      body: draft.toJson(installation: installation, appVersion: appVersion),
    );
    return switch (status) {
      201 || 200 => ReportSendResult.sent,
      429 => ReportSendResult.limit,
      _ => ReportSendResult.failed,
    };
  }

  /// Alertes publiées, des plus récentes aux plus anciennes.
  Future<List<CommunityAlert>> alerts({int limit = 50, String? token}) async {
    final (status, body) = await transport.send(
      'GET',
      _uri('/rest/v1/alerts', {
        'select': '*',
        'order': 'published_at.desc',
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
