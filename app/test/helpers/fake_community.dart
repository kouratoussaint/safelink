import 'dart:typed_data';

import 'package:safelink/features/account/apple_auth.dart';
import 'package:safelink/features/account/google_auth.dart';
import 'package:safelink/features/community/community_api.dart';

/// Serveur des signalements simulé : il note chaque requête et répond
/// d'après [routes] (méthode et chemin → réponse).
class FakeCommunityTransport implements CommunityTransport {
  new([Map<String, CommunityReply>? routes, Map<String, Uint8List>? files])
    : routes = routes ?? {},
      files = files ?? {};

  final Map<String, CommunityReply> routes;

  /// Fichiers téléchargeables, par chemin (`/storage/v1/object/…`).
  final Map<String, Uint8List> files;

  /// Requêtes reçues : méthode, adresse, en-têtes, corps.
  final requests = <(String, Uri, Map<String, String>, Object?)>[];

  @override
  Future<CommunityReply> send(
    String method,
    Uri uri, {
    Map<String, String> headers = const {},
    Object? body,
  }) async {
    requests.add((method, uri, headers, body));
    return routes['$method ${uri.path}'] ?? (0, null);
  }

  @override
  Future<(int, Uint8List?)> download(
    Uri uri, {
    Map<String, String> headers = const {},
    int maxBytes = 3 * 1024 * 1024,
  }) async {
    requests.add(('GET', uri, headers, null));
    final file = files[uri.path];
    return file == null ? (404, null) : (200, file);
  }

  /// Corps des requêtes envoyées à [path].
  List<Map<String, Object?>> bodies(String path) => [
    for (final (_, uri, _, body) in requests)
      if (uri.path == path && body is Map<String, Object?>) body,
  ];
}

/// Alerte publiée, en JSON.
Map<String, Object?> alertJson({
  String id = '11111111-1111-1111-1111-111111111111',
  String title = 'Faux bonus Orange',
  String element = 'https://orange-bonus.top/retrait',
  String kind = 'link',
  String? notifiedAt,
  String? retractedAt,
  String? excerpt,
  List<String> signals = const [],
  int reportsCount = 1,
  int confirmations = 0,
  String publishedAt = '2026-12-08T10:00:00Z',
  String? imagePath,
}) => {
  'id': id,
  'kind': kind,
  'element': element,
  'title': title,
  'body': 'Un faux site promet un bonus : ne payez rien.',
  'level': 'danger',
  'published_at': publishedAt,
  'notified_at': notifiedAt,
  'retracted_at': retractedAt,
  'excerpt': excerpt,
  'signals': signals,
  'reports_count': reportsCount,
  'confirmations': confirmations,
  'image_path': imagePath,
};

/// Signalement en attente, en JSON.
Map<String, Object?> reportJson({
  String id = '22222222-2222-2222-2222-222222222222',
}) => {
  'id': id,
  'created_at': '2026-12-08T09:00:00Z',
  'kind': 'phone',
  'element': '+22670123456',
  'excerpt': 'Envoyez 5 000 F au •• •• •• 56',
  'level': 'danger',
  'motive': 'mobile_money',
  'signals': ['MSG_PAYMENT_REQUEST'],
  'comment': 'Reçu ce matin',
  'analysis': analysisJson(),
};

/// Analyse jointe à un signalement (« Signalement complet », 15/12/2026).
Map<String, Object?> analysisJson() => {
  'v': 1,
  'at': '2026-12-08T08:58:00Z',
  'version': 'abc1234',
  'level': 'danger',
  'summary': 'Plusieurs signes d’arnaque dans ce message.',
  'reasons': [
    {
      'title': 'On vous demande d’envoyer de l’argent',
      'detail': 'Envoyez 5 000 F',
      'severity': 'high',
    },
  ],
  'phrases': [
    {
      'text': 'Envoyez 5 000 F au •• •• •• 56',
      'meaning': 'Demande d’argent',
      'severity': 'high',
    },
  ],
  'links': <Object?>[],
  'ai': {
    'level': 'danger',
    'summary': 'Arnaque au faux gain très probable.',
    'points': ['Frais à payer avant de recevoir un gain'],
    'advice': ['N’envoyez rien'],
  },
};

/// Compte, en JSON (réponse de `auth/v1/user`).
Map<String, Object?> userJson({
  bool admin = true,
  String email = 'admin@fasosoft.com',
  String? name,
  String provider = 'email',
  String? role,
}) => {
  'id': '33333333-3333-3333-3333-333333333333',
  'email': email,
  'app_metadata': {
    'role': ?(role ?? (admin ? 'admin' : null)),
    'provider': provider,
  },
  'user_metadata': {'name': ?name},
};

/// Réponse de connexion d'un compte.
Map<String, Object?> sessionJson({
  bool admin = true,
  String email = 'admin@fasosoft.com',
  String? name,
  String provider = 'email',
  String? role,
}) => {
  'access_token': 'jeton-acces',
  'refresh_token': 'jeton-renouvellement',
  'expires_in': 3600,
  'user': userJson(
    admin: admin,
    email: email,
    name: name,
    provider: provider,
    role: role,
  ),
};

/// Connexion Google simulée.
class FakeGoogleAuth implements GoogleAuth {
  new({this.token = 'jeton-google'});

  /// Jeton rendu ; `null` : la personne annule.
  final String? token;

  @override
  bool get available => true;

  @override
  Future<String?> idToken() async => token;

  @override
  Future<void> signOut() async {}
}

/// « Se connecter avec Apple » simulé (iPhone).
class FakeAppleAuth implements AppleAuth {
  new({this.cancel = false, this.name});

  /// Vrai : la personne annule.
  final bool cancel;

  /// Nom donné par Apple (première connexion seulement).
  final String? name;

  @override
  bool get supported => true;

  @override
  Future<AppleCredential?> credential() async => cancel
      ? null
      : AppleCredential(idToken: 'jeton-apple', nonce: 'nonce-1', name: name);
}

/// Statistiques de la console, en JSON (réponse de `admin_stats`).
Map<String, Object?> statsJson({int pending = 1}) => {
  'days': 30,
  'reports': {
    'total': 12,
    'pending': pending,
    'validated': 6,
    'rejected': 2,
    'today': 3,
    'period': 12,
    'with_account': 4,
    'oldest_pending': '2026-12-06T08:00:00Z',
    'review_hours': 5.5,
  },
  'alerts': {
    'total': 7,
    'active': 6,
    'retracted': 1,
    'notified': 5,
    'period': 7,
  },
  'accounts': {
    'total': 40,
    'admins': 2,
    'google': 15,
    'confirmed': 38,
    'period': 12,
    'week': 5,
    'active': 22,
    'blocked': 1,
  },
  'by_kind': {'link': 7, 'phone': 5},
  'by_motive': {'mobile_money': 8, 'fake_site': 4},
  'by_level': {'danger': 10, 'attention': 2},
  'per_day': [
    for (var d = 1; d <= 3; d++)
      {
        'day': '2026-12-0$d',
        'received': d * 2,
        'validated': d,
        'rejected': 1,
        'accounts': d,
      },
  ],
  'top': [
    {
      'kind': 'phone',
      'element': '+22670123456',
      'n': 4,
      'pending': 1,
      'last_at': '2026-12-08T09:00:00Z',
    },
  ],
  'previous': {
    'received': 8,
    'validated': 6,
    'rejected': 1,
    'alerts': 7,
    'confirmations': 0,
    'accounts': 10,
  },
  'current': {'validated': 3, 'rejected': 1, 'confirmations': 9},
  'by_operator': {'orange': 7, 'moov': 3, 'autre': 2},
  'by_weekday': {'1': 4, '5': 8},
  'by_hour': {'9': 6, '20': 6},
  'top_alerts': [
    {
      'title': 'Faux bonus Orange',
      'kind': 'link',
      'people': 12,
      'confirmations': 9,
    },
  ],
  'by_reviewer': [
    {'email': 'admin@fasosoft.com', 'n': 8, 'validated': 6},
  ],
};

/// Compte vu par la console (réponse de `admin_users`).
Map<String, Object?> adminUserJson({
  String id = '44444444-4444-4444-4444-444444444444',
  String email = 'awa@exemple.bf',
  bool admin = false,
  String? bannedUntil,
}) => {
  'id': id,
  'email': email,
  'name': 'Awa',
  'provider': 'google',
  'is_admin': admin,
  'confirmed': true,
  'created_at': '2026-12-01T10:00:00Z',
  'last_sign_in_at': '2026-12-08T10:00:00Z',
  'banned_until': bannedUntil,
  'reports': 3,
};
