/// Transports des consultations en ligne pour SafeLink Web (ADR 0042).
///
/// Ils passent par `package:http` (le `fetch` du navigateur sur le web), sans
/// `dart:io`. Les serveurs doivent accepter les requêtes d'un autre site
/// (en-têtes CORS) : c'est le cas de Quad9, de Cloudflare, des API de
/// Google et de la plupart des serveurs RDAP (mesuré le 11/12/2026).
///
/// Une redirection n'est **jamais suivie** (sauf entre serveurs RDAP) : le
/// navigateur refuse alors la réponse (`redirect: 'error'`), ce qui donne
/// `UNREACHABLE`. Ainsi, un lien raccourci ne mène jamais le navigateur
/// vers sa destination.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:safelink/features/online/transports.dart';

/// Taille maximale acceptée pour une réponse.
const int _maxResponseBytes = 256 * 1024;

/// Fabrique de clients ; remplaçable dans les tests.
typedef HttpClientFactory = http.Client Function();

http.Client _newClient() => http.Client();

/// Envoie [request] et lit au plus [maxBytes] octets de la réponse.
Future<(http.StreamedResponse, Uint8List)> _send(
  HttpClientFactory newClient,
  http.BaseRequest request,
  Duration timeout,
  int maxBytes,
) async {
  final client = newClient();
  try {
    final response = await client.send(request).timeout(timeout);
    final body = BytesBuilder(copy: false);
    await for (final chunk in response.stream.timeout(timeout)) {
      body.add(chunk);
      if (body.length > maxBytes) {
        throw const OnlineLookupException('TOO_LARGE');
      }
    }
    return (response, body.toBytes());
  } on TimeoutException {
    throw const OnlineLookupException('TIMEOUT');
  } on http.ClientException {
    // Réseau coupé, CORS refusé ou redirection refusée.
    throw const OnlineLookupException('UNREACHABLE');
  } finally {
    client.close();
  }
}

/// DNS sur HTTPS par GET (`?dns=`, RFC 8484 § 4.1) : requête « simple »
/// pour le navigateur, sans demande préalable (pas de `preflight`).
final class FetchDohTransport implements DohTransport {
  /// Crée le transport ; [timeout] borne chaque requête.
  const new({
    this.timeout = const Duration(seconds: 6),
    this.newClient = _newClient,
  });

  /// Délai maximal d'une requête.
  final Duration timeout;

  /// Fabrique de clients HTTP.
  final HttpClientFactory newClient;

  @override
  Future<Uint8List> send(Uri endpoint, Uint8List message) async {
    if (endpoint.scheme != 'https') {
      throw const OnlineLookupException('INSECURE');
    }
    // Identifiant de requête à zéro, comme le recommande la RFC 8484 pour
    // que les réponses puissent être mises en cache.
    final query = Uint8List.fromList(message);
    if (query.length >= 2) query[0] = query[1] = 0;
    final encoded = base64Url.encode(query).replaceAll('=', '');
    final uri = endpoint.replace(
      queryParameters: {...endpoint.queryParameters, 'dns': encoded},
    );
    final request = http.Request('GET', uri)
      ..followRedirects = false
      ..headers['accept'] = 'application/dns-message';
    final (response, body) = await _send(
      newClient,
      request,
      timeout,
      _maxResponseBytes,
    );
    if (response.statusCode != 200) {
      throw OnlineLookupException('HTTP_${response.statusCode}');
    }
    // Remet l'identifiant de la question pour la lecture de la réponse.
    if (body.length >= 2 && message.length >= 2) {
      body[0] = message[0];
      body[1] = message[1];
    }
    return body;
  }
}

/// Lecture JSON sur HTTPS (serveurs RDAP).
final class FetchJsonTransport implements JsonTransport {
  /// Crée le transport ; [timeout] borne chaque requête.
  const new({
    this.timeout = const Duration(seconds: 6),
    this.newClient = _newClient,
  });

  /// Délai maximal d'une requête.
  final Duration timeout;

  /// Fabrique de clients HTTP.
  final HttpClientFactory newClient;

  @override
  Future<Map<String, Object?>?> get(Uri uri) async {
    if (uri.scheme != 'https') {
      throw const OnlineLookupException('INSECURE');
    }
    // Les serveurs RDAP renvoient parfois vers celui du registre : ces
    // redirections restent entre serveurs RDAP, elles sont suivies.
    final request = http.Request('GET', uri)
      ..headers['accept'] = 'application/rdap+json';
    final (response, body) = await _send(
      newClient,
      request,
      timeout,
      _maxResponseBytes,
    );
    if (response.statusCode == 404) return null;
    if (response.statusCode != 200) {
      throw OnlineLookupException('HTTP_${response.statusCode}');
    }
    try {
      final decoded = jsonDecode(utf8.decode(body));
      if (decoded is! Map<String, Object?>) {
        throw const OnlineLookupException('BAD_RESPONSE');
      }
      return decoded;
    } on FormatException {
      throw const OnlineLookupException('BAD_RESPONSE');
    }
  }
}

/// GET sur HTTPS, réponse bornée en taille et en temps, sans suivre les
/// redirections.
final class FetchHttpTransport implements HttpTransport {
  /// Crée le transport.
  const new({
    this.timeout = const Duration(seconds: 8),
    this.maxBytes = _maxResponseBytes,
    this.newClient = _newClient,
  });

  /// Délai maximal d'une requête.
  final Duration timeout;

  /// Taille maximale de la réponse.
  final int maxBytes;

  /// Fabrique de clients HTTP.
  final HttpClientFactory newClient;

  @override
  Future<HttpReply> get(
    Uri uri, {
    Map<String, String> headers = const {},
  }) async {
    if (uri.scheme != 'https') {
      throw const OnlineLookupException('INSECURE');
    }
    final request = http.Request('GET', uri)
      ..followRedirects = false
      ..headers.addAll(headers);
    final (response, body) = await _send(newClient, request, timeout, maxBytes);
    final type = response.headers['content-type'] ?? '';
    return HttpReply(
      response.statusCode,
      type.split(';').first.trim().toLowerCase(),
      body,
      location: response.headers['location'],
    );
  }
}
