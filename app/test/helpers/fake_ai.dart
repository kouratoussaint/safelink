import 'package:safelink/features/ai/ai_advice.dart';

/// Relais de l'IA simulé : garde les demandes reçues et rend [reply]
/// (code HTTP et document), ou lève [error].
final class FakeAiTransport implements AiTransport {
  new({this.reply = (503, null), this.error});

  /// Réponse rendue.
  (int, Map<String, Object?>?) reply;

  /// Erreur levée à la place d'une réponse.
  Exception? error;

  /// Demandes reçues.
  final List<Map<String, Object?>> requests = [];

  @override
  Future<(int, Map<String, Object?>?)> post(
    Uri uri,
    Map<String, Object?> body,
  ) async {
    requests.add(body);
    if (error case final e?) throw e;
    return reply;
  }
}
