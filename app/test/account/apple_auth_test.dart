import 'package:flutter_test/flutter_test.dart';
import 'package:safelink/features/account/apple_auth.dart';
import 'package:safelink/features/community/community_api.dart';

import '../helpers/fake_community.dart';

void main() {
  test('nonce : 32 octets aléatoires, sans remplissage', () {
    final a = randomNonce();
    final b = randomNonce();
    expect(a, isNot(b));
    expect(a.length, 43);
    expect(a, matches(RegExp(r'^[A-Za-z0-9_-]+$')));
  });

  test('fournisseurs activés lus sur le serveur', () async {
    final api = CommunityApi(
      FakeCommunityTransport({
        'GET /auth/v1/settings': (
          200,
          {
            'external': {'apple': true, 'google': true, 'github': false},
          },
        ),
      }),
      baseUrl: 'https://exemple.supabase.co',
      anonKey: 'anon',
    );
    expect(await api.authProviders(), {'apple', 'google'});
  });

  test('réponse inattendue : aucun fournisseur', () async {
    final api = CommunityApi(
      FakeCommunityTransport({'GET /auth/v1/settings': (500, null)}),
      baseUrl: 'https://exemple.supabase.co',
      anonKey: 'anon',
    );
    expect(await api.authProviders(), isEmpty);
  });
}
