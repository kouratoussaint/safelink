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

/// Alerte la plus reçue (signalements + « Je l'ai reçu aussi »).
final class TopAlert {
  const new({
    required this.title,
    required this.kind,
    required this.people,
    required this.confirmations,
  });

  factory fromJson(Map<String, Object?> json) => TopAlert(
    title: json['title'] as String? ?? '',
    kind: json['kind'] as String? ?? 'message',
    people: _int(json['people']),
    confirmations: _int(json['confirmations']),
  );

  final String title;
  final String kind;
  final int people;
  final int confirmations;
}

/// Examens d'un membre de l'équipe sur la période.
final class ReviewerCount {
  const new({
    required this.email,
    required this.count,
    required this.validated,
  });

  factory fromJson(Map<String, Object?> json) => ReviewerCount(
    email: json['email'] as String? ?? '?',
    count: _int(json['n']),
    validated: _int(json['validated']),
  );

  final String email;
  final int count;
  final int validated;
}

/// Évolution d'un chiffre par rapport à la période précédente, en
/// pourcentage arrondi ; `null` sans point de comparaison.
int? trendPercent(int now, int before) {
  if (before == 0) return now == 0 ? 0 : null;
  return ((now - before) * 100 / before).round();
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
    this.previous = const {},
    this.current = const {},
    this.byOperator = const {},
    this.byWeekday = const {},
    this.byHour = const {},
    this.topAlerts = const [],
    this.byReviewer = const [],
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
      previous: _counts(json['previous']),
      current: _counts(json['current']),
      byOperator: _counts(json['by_operator']),
      byWeekday: {
        for (final MapEntry(:key, :value) in _counts(
          json['by_weekday'],
        ).entries)
          ?int.tryParse(key): value,
      },
      byHour: {
        for (final MapEntry(:key, :value) in _counts(json['by_hour']).entries)
          ?int.tryParse(key): value,
      },
      topAlerts: [
        for (final row in (json['top_alerts'] as List<Object?>?) ?? const [])
          if (row is Map<String, Object?>) TopAlert.fromJson(row),
      ],
      byReviewer: [
        for (final row in (json['by_reviewer'] as List<Object?>?) ?? const [])
          if (row is Map<String, Object?>) ReviewerCount.fromJson(row),
      ],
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

  /// Période précédente de même durée : received, validated, rejected,
  /// alerts, confirmations, accounts.
  final Map<String, int> previous;

  /// Période en cours : validated, rejected, confirmations.
  final Map<String, int> current;

  /// Opérateur ou service visé (orange, moov, wave, coris, telecel, lonab,
  /// meta, autre).
  final Map<String, int> byOperator;

  /// Jour de la semaine (1 = lundi … 7 = dimanche).
  final Map<int, int> byWeekday;

  /// Heure de réception (0 à 23, heure de Ouagadougou = UTC).
  final Map<int, int> byHour;

  /// Alertes les plus reçues.
  final List<TopAlert> topAlerts;

  /// Examens par membre de l'équipe (administrateurs seulement).
  final List<ReviewerCount> byReviewer;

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
    this.role,
    this.validated = 0,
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
    role:
        json['role'] as String? ?? (json['is_admin'] == true ? 'admin' : null),
    validated: _int(json['validated']),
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

  /// « admin », « moderateur » ou `null`.
  final String? role;

  /// Signalements validés.
  final int validated;

  /// Modérateur.
  bool get isModerator => role == 'moderateur';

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

/// Retour « Ce résultat est faux ? » reçu dans la console (étape 4b).
final class AdminFeedback {
  const new({
    required this.id,
    required this.createdAt,
    required this.kind,
    required this.level,
    required this.direction,
    this.sites = const [],
    this.codes = const [],
    this.rules = const [],
    this.comment,
    this.appVersion,
    this.handled = false,
    this.adminNote,
    this.withAccount = false,
  });

  factory fromJson(Map<String, Object?> json) => AdminFeedback(
    id: json['id'] as String? ?? '',
    createdAt: _date(json['created_at']) ?? DateTime(2026),
    kind: json['kind'] as String? ?? 'lien',
    level: json['level'] as String? ?? '',
    direction: json['direction'] as String? ?? 'autre',
    sites: [...?(json['sites'] as List?)?.whereType<String>()],
    codes: [...?(json['codes'] as List?)?.whereType<String>()],
    rules: [...?(json['rules'] as List?)?.whereType<String>()],
    comment: json['comment'] as String?,
    appVersion: json['app_version'] as String?,
    handled: json['status'] == 'traite',
    adminNote: json['admin_note'] as String?,
    withAccount: json['user_id'] != null,
  );

  final String id;
  final DateTime createdAt;

  /// « lien », « message » ou « apk ».
  final String kind;

  /// Verdict de SafeLink (nom du niveau de risque).
  final String level;

  /// « faux_positif », « faux_negatif » ou « autre ».
  final String direction;
  final List<String> sites;
  final List<String> codes;
  final List<String> rules;
  final String? comment;
  final String? appVersion;
  final bool handled;
  final String? adminNote;
  final bool withAccount;
}

/// Photo de profil à modérer (étape 4b).
final class AdminAvatar {
  const new({
    required this.userId,
    required this.path,
    required this.updatedAt,
    this.email,
    this.name,
  });

  factory fromJson(Map<String, Object?> json) => AdminAvatar(
    userId: json['user_id'] as String? ?? '',
    path: json['avatar_path'] as String? ?? '',
    updatedAt: _date(json['updated_at']) ?? DateTime(2026),
    email: json['email'] as String?,
    name: json['name'] as String?,
  );

  final String userId;
  final String path;
  final DateTime updatedAt;
  final String? email;
  final String? name;
}

/// Évènements qui déclenchent un e-mail à l'équipe (courriels, 09/12/2026),
/// dans l'ordre de la console ; mêmes noms que `MAIL_EVENTS` côté serveur.
const mailEvents = [
  'signalement',
  'signalement_renvoye',
  'retour',
  'compte_cree',
  'compte_supprime',
  'alerte_tres_recue',
  'action_moderateur',
];

/// Réglage des courriels de l'équipe (`admin_mail_settings`) : les
/// évènements envoyés à l'administrateur et ceux envoyés aux modérateurs.
final class AdminMailSettings {
  const new({
    required this.events,
    this.moderatorEvents = const {},
    this.moderators = 0,
    this.lastSent,
    this.lastError,
  });

  factory fromJson(Map<String, Object?> json) => AdminMailSettings(
    events: _events(json['events']),
    moderatorEvents: _events(json['moderator_events']),
    moderators: _int(json['moderators']),
    lastSent: _date(json['last_sent']),
    lastError: json['last_error'] as String?,
  );

  static Set<String> _events(Object? value) => {
    if (value case final List<Object?> list)
      for (final e in list)
        if (e is String && mailEvents.contains(e)) e,
  };

  /// Évènements envoyés à l'administrateur.
  final Set<String> events;

  /// Évènements envoyés aux modérateurs.
  final Set<String> moderatorEvents;
  final int moderators;
  final DateTime? lastSent;
  final String? lastError;

  /// Évènements de [team] (modérateurs) ou de l'administrateur.
  Set<String> eventsFor({required bool team}) =>
      team ? moderatorEvents : events;

  /// Même réglage, [event] allumé ou éteint pour [team] ou l'administrateur.
  AdminMailSettings toggle(
    String event, {
    required bool team,
    required bool on,
  }) {
    Set<String> apply(Set<String> set) =>
        on ? {...set, event} : ({...set}..remove(event));
    return AdminMailSettings(
      events: team ? events : apply(events),
      moderatorEvents: team ? apply(moderatorEvents) : moderatorEvents,
      moderators: moderators,
      lastSent: lastSent,
      lastError: lastError,
    );
  }

  /// Paramètres de `admin_mail_save`, dans l'ordre de la console.
  Map<String, Object?> toSave() => {
    'p_events': [
      for (final e in mailEvents)
        if (events.contains(e)) e,
    ],
    'p_moderator_events': [
      for (final e in mailEvents)
        if (moderatorEvents.contains(e)) e,
    ],
  };
}
