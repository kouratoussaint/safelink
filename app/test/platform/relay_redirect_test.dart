import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:safelink/features/online/relay_redirect_transport.dart';
import 'package:safelink/features/online/short_links.dart';
import 'package:safelink/features/online/transports.dart';
import 'package:safelink_engine/safelink_engine.dart';

// SafeLink Web, lot W4 : la destination d'un lien raccourci est demandée
// au relais de FasoSoft, qui lit la redirection sans la suivre.

const _relay = 'https://safelink-ia.fasosoft.workers.dev/v1/avis';

ParsedUrl _url(String text) => UrlParser().parse(text) as ParsedUrl;

void main() {
  test('adresse des redirections : même relais que l’avis de l’IA', () {
    expect(
      RelayRedirectTransport.endpointFor('$_relay?x=1#y').toString(),
      'https://safelink-ia.fasosoft.workers.dev/v1/redirection',
    );
    expect(RelayRedirectTransport.endpointFor(''), isNull);
    expect(
      RelayRedirectTransport.endpointFor('http://exemple.bf/v1/avis'),
      isNull,
    );
  });

  test('raccourcisseurs enchaînés résolus par le relais', () async {
    final asked = <Map<String, Object?>>[];
    final client = MockClient((request) async {
      expect(request.method, 'POST');
      expect(request.url.path, '/v1/redirection');
      expect(request.headers['x-safelink'], '1');
      final body = jsonDecode(request.body) as Map<String, Object?>;
      asked.add(body);
      final location = switch (body['url']) {
        'https://bit.ly/3abc' => 'https://tinyurl.com/suite',
        'https://tinyurl.com/suite' => 'https://orange-verif.top/login',
        _ => null,
      };
      return http.Response(
        jsonEncode({
          'v': 1,
          'statut': location == null ? 200 : 301,
          'location': location,
        }),
        200,
      );
    });
    final resolver = ShortLinkResolver(
      http: RelayRedirectTransport(relayUrl: _relay, newClient: () => client),
    );
    final destination = await resolver.resolve(_url('http://bit.ly/3abc'));
    expect(destination?.href, 'https://orange-verif.top/login');
    // Seuls les raccourcisseurs sont demandés, jamais la destination.
    expect(asked.map((b) => b['url']), [
      'https://bit.ly/3abc',
      'https://tinyurl.com/suite',
    ]);
  });

  test(
    'relais absent, en panne ou réponse inattendue : pas de destination',
    () async {
      for (final reply in [
        http.Response('{"erreur":"INJOIGNABLE"}', 502),
        http.Response('pas du json', 200),
        http.Response('{"v":2}', 200),
      ]) {
        final resolver = ShortLinkResolver(
          http: RelayRedirectTransport(
            relayUrl: _relay,
            newClient: () => MockClient((_) async => reply),
          ),
        );
        expect(await resolver.resolve(_url('https://bit.ly/x')), isNull);
      }
      expect(
        () =>
            const RelayRedirectTransport(relayUrl: '')
                .get(Uri.parse('https://bit.ly/x')),
        throwsA(isA<OnlineLookupException>()),
      );
    },
  );
}
