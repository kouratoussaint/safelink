import 'package:flutter_test/flutter_test.dart';
import 'package:safelink/features/account/rewards.dart';

void main() {
  test('barème : +10 confirmé, +5 premier, +2 « reçu aussi »', () {
    const stats = RewardStats(validated: 3, scout: 1, confirmations: 4);
    expect(stats.points, 30 + 5 + 8);
    // Aucune pénalité : ni les refus ni l'attente ne retirent de points.
    expect(const RewardStats(pending: 9).points, 0);
  });

  test('niveaux aux seuils validés par le porteur', () {
    RewardLevel at(int validated) => RewardStats(validated: validated).level;
    expect(at(0), RewardLevel.vigilant);
    expect(at(4), RewardLevel.vigilant);
    expect(at(5), RewardLevel.sentinel);
    expect(at(15), RewardLevel.guardian);
    expect(at(40), RewardLevel.protector);
    expect(at(100), RewardLevel.shield);
    expect(RewardLevel.values.map((l) => l.threshold), [0, 50, 150, 400, 1000]);
  });

  test('progression vers le niveau suivant', () {
    const stats = RewardStats(validated: 10); // 100 points, Sentinelle.
    expect(stats.nextLevel, RewardLevel.guardian);
    expect(stats.progress, closeTo(0.5, 0.001));
    expect(const RewardStats(validated: 120).nextLevel, isNull);
    expect(const RewardStats(validated: 120).progress, 1);
  });

  test('badges', () {
    expect(const RewardStats().badges, isEmpty);
    expect(
      const RewardStats(
        validated: 5,
        scout: 1,
        confirmations: 5,
        photos: 1,
        kinds: 3,
      ).badges,
      {
        RewardBadge.firstStep,
        RewardBadge.scout,
        RewardBadge.sharpEye,
        RewardBadge.solidarity,
        RewardBadge.reporter,
        RewardBadge.versatile,
      },
    );
    expect(
      const RewardStats(validated: 20).badges,
      contains(RewardBadge.pillar),
    );
  });

  test('nouveautés : points gagnés, niveau, badges ; rien sinon', () {
    const before = RewardStats(validated: 4);
    const now = RewardStats(validated: 5, scout: 1);
    final news = RewardNews.between(before, now)!;
    expect(news.gained, 15);
    expect(news.validated, 1);
    expect(news.scout, 1);
    expect(news.level, RewardLevel.sentinel);
    expect(news.badges, {RewardBadge.scout, RewardBadge.sharpEye});
    expect(RewardNews.between(now, now), isNull);
    // Une alerte retirée peut faire baisser le total : pas de « Bravo ».
    expect(RewardNews.between(now, before), isNull);
  });

  test('instantané : relu tel quel', () {
    const stats = RewardStats(validated: 2, scout: 1, confirmations: 3);
    final again = RewardStats.fromSnapshot(stats.toSnapshot());
    expect(again.points, stats.points);
  });
}
