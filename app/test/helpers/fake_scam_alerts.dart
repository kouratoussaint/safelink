import 'package:safelink/features/tips/scam_notifications.dart';

/// Vérification Android simulée : garde les appels.
class FakeScamAlerts implements ScamAlertsPlatform {
  /// Programmations : (clé publique, adresse, arnaques vues, tout de suite).
  final scheduled = <(String, Uri, List<String>, bool)>[];

  /// Nombre d'arrêts.
  int cancels = 0;

  /// Arnaques marquées comme vues.
  final seen = <List<String>>[];

  @override
  Future<bool> schedule({
    required String publicKey,
    required Uri url,
    required List<String> seen,
    required bool runNow,
  }) async {
    scheduled.add((publicKey, url, seen, runNow));
    return true;
  }

  @override
  Future<void> cancel() async => cancels++;

  @override
  Future<void> markSeen(List<String> ids) async => seen.add(ids);
}
