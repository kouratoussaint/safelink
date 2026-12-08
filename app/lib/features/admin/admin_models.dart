// Données de la console d'administration (ADR 0033), lues des fonctions SQL
// `admin_stats`, `admin_reports`, `admin_users` et de la table `admin_log`.

int _int(Object? value) => (value as num?)?.toInt() ?? 0;

DateTime? _date(Object? value) =>
    value is String ? DateTime.tryParse(value) : null;

Map<String, int> _counts(Object? value) => {
  if (value is Map<String, Object?>)
    for (final MapEntry(:key, :value) in value.entries)
      if (value is num) key: value.toInt(),
};

/// Une journée du tableau de bord.
final class DayCount {
  const new({
    required this.day,
    required this.received,
    required this.validated,
    required this.rejected,
    required this.accounts,
  });

  factory fromJson(Map<String, Object?> json) => DayCount(
    day: DateTime.parse(json['day']! as String),
    received: _int(json['received']),
    validated: _int(json['validated']),
    rejected: _int(json['rejected']),
    accounts: _int(json['accounts']),
  );

  final DateTime day;
  final int received;
  final int validated;
  final int rejected;
  final int accounts;
}

/// Élément le plus signalé de la période.
final class TopElement {
  const new({
    required this.kind,
    required this.element,
    required this.count,
    required this.pending,
    required this.lastAt,
  });

  factory fromJson(Map<String, Object?> json) => TopElement(
    kind: json['kind'] as String? ?? 'message',
    element: json['element'] as String? ?? '',
    count: _int(json['n']),
    pending: _int(json['pending']),
    lastAt: _date(json['last_at']),
  );

  final String kind;
  final String element;
  final int count;
  final int pending;
  final DateTime? lastAt;
}

/// Statistiques du tableau de bord : signalements, alertes, comptes.
final class AdminStats {
  const new({
    required this.days,
    required this.reports,
    required this.alerts,
    required this.accounts,
    required this.byKind,
    required this.byMotive,
    required this.byLevel,
    required this.perDay,
    required this.top,
    this.oldestPending,
    this.reviewHours,
  });

  factory fromJson(Map<String, Object?> json) {
    final reports = json['reports'] as Map<String, Object?>? ?? const {};
    return AdminStats(
      days: _int(json['days']),
      reports: _counts(reports),
      alerts: _counts(json['alerts']),
      accounts: _counts(json['accounts']),
      byKind: _counts(json['by_kind']),
      byMotive: _counts(json['by_motive']),
      byLevel: _counts(json['by_level']),
      perDay: [
        for (final row in (json['per_day'] as List<Object?>?) ?? const [])
          if (row is Map<String, Object?>) DayCount.fromJson(row),
      ],
      top: [
        for (final row in (json['top'] as List<Object?>?) ?? const [])
          if (row is Map<String, Object?>) TopElement.fromJson(row),
      ],
      oldestPending: _date(reports['oldest_pending']),
      reviewHours: (reports['review_hours'] as num?)?.toDouble(),
    );
  }

  /// Période, en jours.
  final int days;

  /// total, pending, validated, rejected, today, period, with_account.
  final Map<String, int> reports;

  /// total, active, retracted, notified, period.
  final Map<String, int> alerts;

  /// total, admins, google, confirmed, period, week, active, blocked.
  final Map<String, int> accounts;
  final Map<String, int> byKind;
  final Map<String, int> byMotive;
  final Map<String, int> byLevel;
  final List<DayCount> perDay;
  final List<TopElement> top;

  /// Plus ancien signalement en attente.
  final DateTime? oldestPending;

  /// Délai moyen d'examen, en heures.
  final double? reviewHours;

  /// Part des signalements examinés qui ont été validés (0 à 1).
  double? get validationRate {
    final validated = reports['validated'] ?? 0;
    final reviewed = validated + (reports['rejected'] ?? 0);
    return reviewed == 0 ? null : validated / reviewed;
  }
}

/// Un compte, vu par l'administrateur.
final class AdminUser {
  const new({
    required this.id,
    required this.email,
    required this.provider,
    required this.isAdmin,
    required this.confirmed,
    required this.createdAt,
    required this.reports,
    this.name,
    this.lastSignInAt,
    this.bannedUntil,
  });

  factory fromJson(Map<String, Object?> json) => AdminUser(
    id: json['id']! as String,
    email: json['email'] as String? ?? '',
    name: json['name'] as String?,
    provider: json['provider'] as String? ?? 'email',
    isAdmin: json['is_admin'] == true,
    confirmed: json['confirmed'] == true,
    createdAt: _date(json['created_at']) ?? DateTime(2026),
    lastSignInAt: _date(json['last_sign_in_at']),
    bannedUntil: _date(json['banned_until']),
    reports: _int(json['reports']),
  );

  final String id;
  final String email;
  final String? name;
  final String provider;
  final bool isAdmin;
  final bool confirmed;
  final DateTime createdAt;
  final DateTime? lastSignInAt;
  final DateTime? bannedUntil;
  final int reports;

  /// Vrai si le compte est bloqué à [now].
  bool blockedAt(DateTime now) => bannedUntil?.isAfter(now) ?? false;
}

/// Une ligne du journal des actions des administrateurs.
final class AdminLogEntry {
  const new({
    required this.at,
    required this.action,
    required this.detail,
    this.adminEmail,
    this.targetType,
    this.targetId,
  });

  factory fromJson(Map<String, Object?> json) => AdminLogEntry(
    at: _date(json['at']) ?? DateTime(2026),
    action: json['action'] as String? ?? '',
    adminEmail: json['admin_email'] as String?,
    targetType: json['target_type'] as String?,
    targetId: json['target_id'] as String?,
    detail: json['detail'] as Map<String, Object?>? ?? const {},
  );

  final DateTime at;
  final String action;
  final String? adminEmail;
  final String? targetType;
  final String? targetId;
  final Map<String, Object?> detail;
}
