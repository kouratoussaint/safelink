import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:safelink/features/ai/ai_advice.dart';

/// Transport de l'avis de l'IA pour SafeLink Web (ADR 0042) :
/// `package:http` (le `fetch` du navigateur), sans cookie ni identifiant.
///
/// Le relais doit accepter l'origine du site (en-têtes CORS, lot W4) ;
/// d'ici là, le navigateur refuse la réponse et l'avis est « indisponible ».
final class HttpAiTransport implements AiTransport {
  /// Crée le transport ; [newClient] est remplaçable dans les tests.
  const new({
    this.timeout = const Duration(seconds: 20),
    this.newClient = http.Client.new,
  });

  /// Délai maximal d'une demande.
  final Duration timeout;

  /// Fabrique de clients HTTP.
  final http.Client Function() newClient;

  @override
  Future<(int, Map<String, Object?>?)> post(
    Uri uri,
    Map<String, Object?> body,
  ) async {
    if (uri.scheme != 'https') return (0, null);
    final client = newClient();
    try {
      final request = http.Request('POST', uri)
        ..followRedirects = false
        ..headers['content-type'] = 'application/json; charset=utf-8'
        ..headers['x-safelink'] = '1'
        ..bodyBytes = utf8.encode(jsonEncode(body));
      final response = await client.send(request).timeout(timeout);
      final bytes = <int>[];
      await for (final chunk in response.stream.timeout(timeout)) {
        bytes.addAll(chunk);
        if (bytes.length > 32 * 1024) return (response.statusCode, null);
      }
      final decoded = jsonDecode(utf8.decode(bytes));
      return (
        response.statusCode,
        decoded is Map<String, Object?> ? decoded : null,
      );
    } finally {
      client.close();
    }
  }
}
