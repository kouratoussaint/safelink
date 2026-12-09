import 'package:flutter/foundation.dart' show immutable;
import 'package:safelink/l10n/generated/app_localizations.dart';

// Points, niveaux et badges (étape 2, choix C du porteur du 08/12/2026) :
// +10 par signalement validé, +5 au premier à avoir signalé l'élément
// (« éclaireur »), +2 par « Je l'ai reçu aussi » sur une alerte publiée ;
// aucune pénalité, pas de classement. Le serveur rend des compteurs
// (`my_rewards`), l'appli en tire points, niveau et badges.

/// Points du barème.
abstract final class RewardPoints {
  static const validated = 10;
  static const scout = 5;
  static const confirmation = 2;
}

/// Compteurs du compte connecté.
@immutable
final class RewardStats {
  const new({
    this.validated = 0,
    this.scout = 0,
    this.confirmations = 0,
    this.pending = 0,
    this.kinds = 0,
    this.photos = 0,
    this.months = 0,
    this.reach = 0,
    this.avatarPath,
    this.avatarUpdatedAt,
    this.bio,
    this.city,
  });

  /// Lit la réponse de `my_rewards`.
  factory fromJson(Map<String, Object?> json) {
    int n(String key) => (json[key] as num?)?.toInt() ?? 0;
    return RewardStats(
      validated: n('validated'),
      scout: n('scout'),
      confirmations: n('confirmations'),
      pending: n('pending'),
      kinds: n('kinds'),
      photos: n('photos'),
      months: n('months'),
      reach: n('reach'),
      avatarPath: json['avatar_path'] as String?,
      avatarUpdatedAt: json['avatar_updated_at'] as String?,
      bio: json['bio'] as String?,
      city: json['city'] as String?,
    );
  }

  /// Compteurs d'un instantané gardé.
  factory fromSnapshot(Map<String, Object?> json) => RewardStats.fromJson(json);

  /// Signalements validés.
  final int validated;

  /// Signalements validés dont l'élément n'avait été signalé par personne
  /// avant.
  final int scout;

  /// « Je l'ai reçu aussi » sur des alertes publiées.
  final int confirmations;

  /// Signalements en attente d'examen.
  final int pending;

  /// Types différents parmi les signalements validés.
  final int kinds;

  /// Captures validées.
  final int photos;

  /// Mois différents avec au moins un signalement validé.
  final int months;

  /// Le plus de « Je l'ai reçu aussi » sur une alerte issue d'un
  /// signalement du compte.
  final int reach;

  /// Bio et ville du profil (visibles de l'équipe seulement).
  final String? bio;
  final String? city;

  /// Photo de profil (dossier privé `avatars`), et sa date.
  final String? avatarPath;
  final String? avatarUpdatedAt;

  /// Total des points.
  int get points =>
      validated * RewardPoints.validated +
      scout * RewardPoints.scout +
      confirmations * RewardPoints.confirmation;

  /// Niveau atteint.
  RewardLevel get level =>
      RewardLevel.values.lastWhere((l) => points >= l.threshold);

  /// Niveau suivant, ou `null` au plus haut.
  RewardLevel? get nextLevel {
    final i = RewardLevel.values.indexOf(level);
    return i + 1 < RewardLevel.values.length ? RewardLevel.values[i + 1] : null;
  }

  /// Avancée vers le niveau suivant, de 0 à 1 (1 au plus haut).
  double get progress {
    final next = nextLevel;
    if (next == null) return 1;
    return (points - level.threshold) / (next.threshold - level.threshold);
  }

  /// Badges obtenus.
  Set<RewardBadge> get badges => {
    for (final badge in RewardBadge.values)
      if (badge.earned(this)) badge,
  };

  /// Compteurs à garder pour reconnaître ce qui est nouveau (« Bravo »).
  Map<String, int> toSnapshot() => {
    'validated': validated,
    'scout': scout,
    'confirmations': confirmations,
  };
}

/// Niveaux (seuils de points).
enum RewardLevel {
  vigilant(0),
  sentinel(50),
  guardian(150),
  protector(400),
  shield(1000);

  new(this.threshold);

  /// Points à partir desquels le niveau est atteint.
  final int threshold;

  /// Nom affiché.
  String label(AppLocalizations l10n) => switch (this) {
    vigilant => l10n.levelVigilant,
    sentinel => l10n.levelSentinel,
    guardian => l10n.levelGuardian,
    protector => l10n.levelProtector,
    shield => l10n.levelShield,
  };
}

/// Badges, chacun avec sa condition ; les sept derniers depuis le
/// 09/12/2026 (maquette validée par le porteur).
enum RewardBadge {
  /// Premier signalement validé.
  firstStep,

  /// Premier à signaler une arnaque.
  scout,

  /// Cinq signalements validés.
  sharpEye,

  /// Cinq « Je l'ai reçu aussi ».
  solidarity,

  /// Une capture validée.
  reporter,

  /// Signalements validés de trois types.
  versatile,

  /// Vingt signalements validés.
  pillar,

  /// Dix signalements validés.
  sleuth,

  /// Cinquante signalements validés.
  legend,

  /// Signalements validés trois mois différents.
  regular,

  /// Vingt « Je l'ai reçu aussi ».
  bigHeart,

  /// Une alerte issue de vos signalements reçue aussi par dix personnes.
  whistleblower,

  /// Cinq captures validées.
  photographer,

  /// Le quiz (à venir).
  quizApprentice;

  /// Où l'on en est, et le but : `(2, 5)`.
  (int, int) progress(RewardStats stats) => switch (this) {
    firstStep => (stats.validated, 1),
    scout => (stats.scout, 1),
    sharpEye => (stats.validated, 5),
    solidarity => (stats.confirmations, 5),
    reporter => (stats.photos, 1),
    versatile => (stats.kinds, 3),
    pillar => (stats.validated, 20),
    sleuth => (stats.validated, 10),
    legend => (stats.validated, 50),
    regular => (stats.months, 3),
    bigHeart => (stats.confirmations, 20),
    whistleblower => (stats.reach, 10),
    photographer => (stats.photos, 5),
    quizApprentice => (0, 1),
  };

  /// Pas encore possible (le quiz viendra).
  bool get upcoming => this == quizApprentice;

  /// Vrai si [stats] remplit la condition.
  bool earned(RewardStats stats) {
    if (upcoming) return false;
    final (now, goal) = progress(stats);
    return now >= goal;
  }

  /// Nom du badge.
  String label(AppLocalizations l10n) => switch (this) {
    firstStep => l10n.badgeFirstStep,
    scout => l10n.badgeScout,
    sharpEye => l10n.badgeSharpEye,
    solidarity => l10n.badgeSolidarity,
    reporter => l10n.badgeReporter,
    versatile => l10n.badgeVersatile,
    pillar => l10n.badgePillar,
    sleuth => l10n.badgeSleuth,
    legend => l10n.badgeLegend,
    regular => l10n.badgeRegular,
    bigHeart => l10n.badgeBigHeart,
    whistleblower => l10n.badgeWhistleblower,
    photographer => l10n.badgePhotographer,
    quizApprentice => l10n.badgeQuizApprentice,
  };

  /// Comment l'obtenir.
  String hint(AppLocalizations l10n) => switch (this) {
    firstStep => l10n.badgeFirstStepHint,
    scout => l10n.badgeScoutHint,
    sharpEye => l10n.badgeSharpEyeHint,
    solidarity => l10n.badgeSolidarityHint,
    reporter => l10n.badgeReporterHint,
    versatile => l10n.badgeVersatileHint,
    pillar => l10n.badgePillarHint,
    sleuth => l10n.badgeSleuthHint,
    legend => l10n.badgeLegendHint,
    regular => l10n.badgeRegularHint,
    bigHeart => l10n.badgeBigHeartHint,
    whistleblower => l10n.badgeWhistleblowerHint,
    photographer => l10n.badgePhotographerHint,
    quizApprentice => l10n.badgeQuizApprenticeHint,
  };
}

/// Ce qui a changé depuis l'instantané précédent : points gagnés,
/// nouveau niveau, nouveaux badges.
@immutable
final class RewardNews {
  const new({
    required this.gained,
    required this.validated,
    required this.scout,
    required this.confirmations,
    required this.badges,
    this.level,
  });

  /// Nouveautés entre [before] et [now] ; `null` si rien n'a progressé.
  static RewardNews? between(RewardStats before, RewardStats now) {
    final gained = now.points - before.points;
    if (gained <= 0) return null;
    return RewardNews(
      gained: gained,
      validated: now.validated - before.validated,
      scout: now.scout - before.scout,
      confirmations: now.confirmations - before.confirmations,
      badges: now.badges.difference(before.badges),
      level: now.level != before.level ? now.level : null,
    );
  }

  final int gained;
  final int validated;
  final int scout;
  final int confirmations;
  final Set<RewardBadge> badges;

  /// Nouveau niveau atteint, s'il y en a un.
  final RewardLevel? level;
}
