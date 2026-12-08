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
    this.avatarPath,
    this.avatarUpdatedAt,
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
      avatarPath: json['avatar_path'] as String?,
      avatarUpdatedAt: json['avatar_updated_at'] as String?,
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

/// Badges, chacun avec sa condition.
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
  pillar;

  /// Vrai si [stats] remplit la condition.
  bool earned(RewardStats stats) => switch (this) {
    firstStep => stats.validated >= 1,
    scout => stats.scout >= 1,
    sharpEye => stats.validated >= 5,
    solidarity => stats.confirmations >= 5,
    reporter => stats.photos >= 1,
    versatile => stats.kinds >= 3,
    pillar => stats.validated >= 20,
  };

  /// Nom du badge.
  String label(AppLocalizations l10n) => switch (this) {
    firstStep => l10n.badgeFirstStep,
    scout => l10n.badgeScout,
    sharpEye => l10n.badgeSharpEye,
    solidarity => l10n.badgeSolidarity,
    reporter => l10n.badgeReporter,
    versatile => l10n.badgeVersatile,
    pillar => l10n.badgePillar,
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
