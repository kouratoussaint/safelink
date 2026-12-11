import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:safelink/features/community/community_api.dart';

/// Transport des signalements pour SafeLink Web (ADR 0042) : `package:http`
/// (le `fetch` du navigateur), sans `dart:io` ni cookie. Les redirections
/// ne sont pas suivies, comme sur Android.
final class HttpCommunityTransport implements CommunityTransport {
  /// Crée le transport ; [newClient] est remplaçable dans les tests.
  new({
    this.timeout = const Duration(seconds: 15),
    http.Client Function()? newClient,
  }) : _client = (newClient ?? http.Client.new)();

  /// Délai maximal d'une requête.
  final Duration timeout;

  /// Client partagé : le navigateur réutilise ses connexions.
  final http.Client _client;

  Future<(int, Uint8List?)> _send(
    String method,
    Uri uri,
    Map<String, String> headers,
    Object? body,
    Duration timeout,
    int maxBytes,
  ) async {
    if (uri.scheme != 'https') return (0, null);
    try {
      final request = http.Request(method, uri)
        ..followRedirects = false
        ..headers.addAll(headers);
      if (body != null) {
        request
          ..headers['content-type'] = 'application/json; charset=utf-8'
          ..bodyBytes = utf8.encode(jsonEncode(body));
      }
      final response = await _client.send(request).timeout(timeout);
      final bytes = BytesBuilder(copy: false);
      await for (final chunk in response.stream.timeout(timeout)) {
        bytes.add(chunk);
        if (bytes.length > maxBytes) return (response.statusCode, null);
      }
      return (response.statusCode, bytes.takeBytes());
    } on Object {
      // Délai dépassé, réseau coupé ou requête refusée par le navigateur.
      return (0, null);
    }
  }

  @override
  Future<CommunityReply> send(
    String method,
    Uri uri, {
    Map<String, String> headers = const {},
    Object? body,
  }) async {
    final (status, bytes) = await _send(
      method,
      uri,
      headers,
      body,
      timeout,
      512 * 1024,
    );
    if (bytes == null || bytes.isEmpty) return (status, null);
    try {
      return (status, jsonDecode(utf8.decode(bytes)));
    } on FormatException {
      return (status, null);
    }
  }

  @override
  Future<(int, Uint8List?)> download(
    Uri uri, {
    Map<String, String> headers = const {},
    int maxBytes = 3 * 1024 * 1024,
  }) async {
    final (status, bytes) = await _send(
      'GET',
      uri,
      headers,
      null,
      const Duration(seconds: 30),
      maxBytes,
    );
    return (status, status == 200 ? bytes : null);
  }
}
