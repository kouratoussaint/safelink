import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:safelink/features/online/transports.dart';

/// Liens raccourcis dans SafeLink Web (ADR 0042, lot W4) : le navigateur ne
/// laisse pas la page lire une redirection sans la suivre. Le relais de
/// FasoSoft pose la question au raccourcisseur à la place du téléphone et
/// rend le statut et l'adresse de redirection, sans la suivre ; la
/// destination n'est jamais contactée. `ShortLinkResolver` garde toute sa
/// logique (raccourcisseurs enchaînés, liens d'application, page
/// d'avertissement de Bitly).
final class RelayRedirectTransport implements HttpTransport {
  /// Crée le transport ; [relayUrl] est l'adresse de l'avis de l'IA
  /// (`…/v1/avis`, même relais), vide si cette version n'a pas de relais.
  const new({
    required this.relayUrl,
    this.timeout = const Duration(seconds: 9),
    this.newClient = http.Client.new,
  });

  /// Adresse du relais (`…/v1/avis`).
  final String relayUrl;

  /// Délai maximal d'une demande.
  final Duration timeout;

  /// Fabrique de clients HTTP.
  final http.Client Function() newClient;

  /// Adresse des redirections, sur le même relais que l'avis de l'IA.
  static Uri? endpointFor(String relayUrl) {
    if (relayUrl.isEmpty) return null;
    final Uri relay;
    try {
      relay = Uri.parse(relayUrl);
    } on FormatException {
      return null;
    }
    if (relay.scheme != 'https' || relay.host.isEmpty) return null;
    return Uri(
      scheme: 'https',
      host: relay.host,
      port: relay.hasPort ? relay.port : null,
      path: '/v1/redirection',
    );
  }

  @override
  Future<HttpReply> get(
    Uri uri, {
    Map<String, String> headers = const {},
  }) async {
    final endpoint = endpointFor(relayUrl);
    if (endpoint == null) throw const OnlineLookupException('UNAVAILABLE');
    if (uri.scheme != 'https') throw const OnlineLookupException('INSECURE');
    final client = newClient();
    try {
      final request = http.Request('POST', endpoint)
        ..followRedirects = false
        ..headers['content-type'] = 'application/json; charset=utf-8'
        ..headers['x-safelink'] = '1'
        ..bodyBytes = utf8.encode(jsonEncode({'v': 1, 'url': uri.toString()}));
      final response = await client
          .send(request)
          .timeout(
            timeout,
            onTimeout: () => throw const OnlineLookupException('TIMEOUT'),
          );
      final bytes = <int>[];
      await for (final chunk in response.stream.timeout(timeout)) {
        bytes.addAll(chunk);
        if (bytes.length > 8 * 1024) {
          throw const OnlineLookupException('TOO_LARGE');
        }
      }
      if (response.statusCode != 200) {
        throw const OnlineLookupException('UNREACHABLE');
      }
      final decoded = jsonDecode(utf8.decode(bytes));
      if (decoded is! Map<String, Object?> ||
          decoded['v'] != 1 ||
          decoded['statut'] is! int) {
        throw const OnlineLookupException('FORMAT');
      }
      final location = decoded['location'];
      return HttpReply(
        decoded['statut']! as int,
        '',
        Uint8List(0),
        location: location is String ? location : null,
      );
    } on OnlineLookupException {
      rethrow;
    } on Object {
      throw const OnlineLookupException('UNREACHABLE');
    } finally {
      client.close();
    }
  }
}
