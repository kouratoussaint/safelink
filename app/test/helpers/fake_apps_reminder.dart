import 'package:safelink/features/apps/apps_reminder.dart';

/// Rappel mensuel simulé : compte les programmations et les arrêts.
class FakeAppsReminder implements AppsReminderPlatform {
  /// Programmations demandées.
  int scheduled = 0;

  /// Arrêts demandés.
  int cancelled = 0;

  @override
  Future<bool> schedule() async {
    scheduled++;
    return true;
  }

  @override
  Future<void> cancel() async {
    cancelled++;
  }
}
