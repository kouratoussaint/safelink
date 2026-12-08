import 'package:safelink/features/account/google_auth.dart';
import 'package:safelink/features/community/community_api.dart';

/// Serveur des signalements simulé : il note chaque requête et répond
/// d'après [routes] (méthode et chemin → réponse).
class FakeCommunityTransport implements CommunityTransport {
  new([Map<String, CommunityReply>? routes]) : routes = routes ?? {};

  final Map<String, CommunityReply> routes;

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
}) => {
  'id': id,
  'kind': kind,
  'element': element,
  'title': title,
  'body': 'Un faux site promet un bonus : ne payez rien.',
  'level': 'danger',
  'published_at': '2026-12-08T10:00:00Z',
  'notified_at': notifiedAt,
  'retracted_at': retractedAt,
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
};

/// Compte, en JSON (réponse de `auth/v1/user`).
Map<String, Object?> userJson({
  bool admin = true,
  String email = 'admin@fasosoft.com',
  String? name,
  String provider = 'email',
}) => {
  'id': '33333333-3333-3333-3333-333333333333',
  'email': email,
  'app_metadata': {'role': ?(admin ? 'admin' : null), 'provider': provider},
  'user_metadata': {'name': ?name},
};

/// Réponse de connexion d'un compte.
Map<String, Object?> sessionJson({
  bool admin = true,
  String email = 'admin@fasosoft.com',
  String? name,
  String provider = 'email',
}) => {
  'access_token': 'jeton-acces',
  'refresh_token': 'jeton-renouvellement',
  'expires_in': 3600,
  'user': userJson(admin: admin, email: email, name: name, provider: provider),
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
