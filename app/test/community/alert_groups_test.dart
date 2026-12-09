import 'package:flutter_test/flutter_test.dart';
import 'package:safelink/features/community/alerts_screen.dart';
import 'package:safelink/features/community/community_api.dart';

import '../helpers/fake_community.dart';

void main() {
  final now = DateTime(2026, 12, 9, 15);
  CommunityAlert at(DateTime when, {bool pinned = false}) =>
      CommunityAlert.fromJson({
        ...alertJson(publishedAt: when.toUtc().toIso8601String()),
        'pinned': pinned,
      });

  test('alertes groupées : épinglées, aujourd’hui, hier, semaine, avant', () {
    expect(alertGroupOf(at(DateTime(2026, 12, 9, 8)), now), AlertGroup.today);
    expect(
      alertGroupOf(at(DateTime(2026, 12, 8, 23)), now),
      AlertGroup.yesterday,
    );
    expect(alertGroupOf(at(DateTime(2026, 12, 4)), now), AlertGroup.week);
    expect(alertGroupOf(at(DateTime(2026, 11, 20)), now), AlertGroup.older);
    expect(
      alertGroupOf(at(DateTime(2026, 11, 20), pinned: true), now),
      AlertGroup.pinned,
    );
  });
}
