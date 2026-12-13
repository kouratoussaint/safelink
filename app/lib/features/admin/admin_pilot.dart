part of 'admin_console.dart';

// Console, lots B « Piloter » et C « Équipe et sécurité » (maquettes
// « Console — 10/12 » validées par le porteur le 10/12/2026) : accueil
// « À faire », vie d'une alerte, notifications de l'équipe sur le
// téléphone, alerte « un seul administrateur », filtres des comptes.

// --- Accueil « À faire » ----------------------------------------------------

/// Ce qui attend l'équipe, en une liste ; « Tout est à jour » sinon.
class _TodoCard extends ConsumerWidget {
  const new({required this.session, required this.onOpen});

  final AccountSession session;
  final ValueChanged<ConsoleSection> onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final t = LumiereTokens.of(context);
    final statsValue = ref.watch(adminStatsProvider);
    // Chiffres indisponibles : la carte « Résumé » propose de réessayer.
    if (statsValue.hasError && !statsValue.hasValue) {
      return const SizedBox.shrink();
    }
    final stats = statsValue.value;
    final pending = stats?.reports['pending'] ?? 0;
    final oldest = stats?.oldestPending;
    final feedback = ref.watch(adminFeedbackProvider).value ?? const [];
    final now = DateTime.now();
    final avatars = [
      for (final a
          in ref.watch(adminAvatarsProvider).value ?? const <AdminAvatar>[])
        if (now.difference(a.updatedAt) < const Duration(hours: 48)) a,
    ];
    final expiring = [
      for (final a
          in ref.watch(adminAlertsProvider).value ?? const <CommunityAlert>[])
        if (a.retractedAt == null &&
            a.expiresAt != null &&
            a.expiresAt!.isAfter(now) &&
            a.expiresAt!.difference(now) < const Duration(hours: 48))
          a,
    ];
    final items = [
      if (pending > 0)
        (
          SafeIcons.inbox,
          IconFamily.amber,
          l10n.consoleTodoReports(pending),
          oldest == null ? null : l10n.consoleOldestPending(_day(oldest)),
          ConsoleSection.reports,
        ),
      if (feedback.isNotEmpty)
        (
          SafeIcons.feedback,
          IconFamily.info,
          l10n.consoleTodoFeedback(feedback.length),
          null,
          ConsoleSection.moderation,
        ),
      if (avatars.isNotEmpty)
        (
          SafeIcons.account,
          IconFamily.violet,
          l10n.consoleTodoPhotos(avatars.length),
          l10n.consoleTodoPhotosHint,
          ConsoleSection.moderation,
        ),
      if (expiring.isNotEmpty)
        (
          SafeIcons.timer,
          IconFamily.neutral,
          l10n.consoleTodoExpiring(expiring.length),
          '« ${expiring.first.title} »',
          ConsoleSection.alerts,
        ),
    ];
    if (stats == null) {
      return const LumiereTile(child: LinearProgressIndicator(minHeight: 2));
    }
    final total = pending + feedback.length + avatars.length + expiring.length;
    final hello = Text(
      l10n.consoleHello(session.displayName),
      style: LumiereType.body(context, color: t.muted),
    );
    if (items.isEmpty) {
      return LumiereTile(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        child: Column(
          children: [
            hello,
            const SizedBox(height: 12),
            const IconBadge(
              SafeIcons.checkCircle,
              family: IconFamily.success,
              size: 56,
            ),
            const SizedBox(height: 10),
            Text(l10n.consoleTodoNone, style: LumiereType.section(context)),
            const SizedBox(height: 4),
            Text(
              l10n.consoleTodoNoneHint,
              textAlign: TextAlign.center,
              style: LumiereType.small(context),
            ),
          ],
        ),
      );
    }
    return LumiereTile(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          hello,
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    l10n.consoleTodo,
                    style: LumiereType.section(context),
                  ),
                ),
              ),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: t.dangerSoft,
                  borderRadius: BorderRadius.circular(LumiereSpace.radiusPill),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  child: Text(
                    '$total',
                    style: LumiereType.meta(
                      context,
                      color: t.danger,
                    ).copyWith(fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ],
          ),
          for (final (i, (icon, family, title, hint, section))
              in items.indexed) ...[
            if (i > 0) Divider(height: 1, color: t.separator),
            InkWell(
              onTap: () => onOpen(section),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Row(
                  children: [
                    IconBadge(icon, family: family, size: 40),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(title, style: LumiereType.card(context)),
                          if (hint != null)
                            Text(hint, style: LumiereType.meta(context)),
                        ],
                      ),
                    ),
                    Icon(SafeIcons.chevronRight, color: t.muted),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// --- Vie d'une alerte ---------------------------------------------------

/// Fiche d'une alerte dans la console : état, « Je l'ai reçu aussi » des 7
/// derniers jours, historique, et une suggestion de retrait quand plus
/// personne ne la reçoit.
class AdminAlertLifeScreen extends ConsumerWidget {
  const new({required this.alert, super.key});

  final CommunityAlert alert;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final t = LumiereTokens.of(context);
    final life = ref.watch(adminAlertLifeProvider(alert.id));
    final now = DateTime.now();
    final retracted = alert.retractedAt != null;
    final expires = alert.expiresAt;
    final menu = _AlertActions(alert: alert);
    FicheAction action(String code, String label, IconData icon) => FicheAction(
      label: label,
      icon: icon,
      destructive: code == 'retract',
      run: (context) => menu._choose(context, ref, code),
    );
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                  LumiereSpace.screen,
                  8,
                  LumiereSpace.screen,
                  32,
                ),
                children: [
                  Row(
                    children: [
                      RoundIconButton(
                        icon: SafeIcons.arrowBack,
                        tooltip: MaterialLocalizations.of(context)
                            .backButtonTooltip,
                        onPressed: () => Navigator.of(context).maybePop(),
                      ),
                      const Spacer(),
                      _AlertActions(alert: alert),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    l10n.consoleTabAlerts,
                    style: LumiereType.body(context, color: t.muted),
                  ),
                  Semantics(
                    header: true,
                    child: Text(
                      alert.title,
                      style: LumiereType.consoleScreen(context)
                          .copyWith(fontSize: 26),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      SeverityBadge(
                        _severityOf(alert.level),
                        _levelLabel(alert.level, l10n),
                        filled: true,
                      ),
                      TagChip(
                        retracted
                            ? l10n.adminRetracted
                            : l10n.consoleAlertsActive,
                      ),
                      if (alert.pinned) TagChip(l10n.alertsGroupPinned),
                      if (expires != null)
                        TagChip(
                          l10n.alertUntil(_day(expires)),
                          icon: SafeIcons.event,
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  FichePreview(child: _AlertPreview(alert: alert)),
                  const SizedBox(height: 16),
                  ...switch (life) {
                    AsyncData(:final value) => [
                      // Plus personne ne la reçoit depuis 3 jours : la retirer.
                      if (!retracted &&
                          now.difference(alert.publishedAt).inDays >= 3 &&
                          (value.last == null ||
                              now.difference(value.last!).inDays >= 3))
                        DecoratedBox(
                          decoration: BoxDecoration(
                            color: t.attentionSoft,
                            borderRadius: BorderRadius.circular(
                              LumiereSpace.radiusControl,
                            ),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(SafeIcons.lightbulb, color: t.attention),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        l10n.alertLifeQuiet,
                                        style: LumiereType.body(
                                          context,
                                        ).copyWith(fontWeight: FontWeight.w800),
                                      ),
                                      Text(
                                        l10n.alertLifeQuietHint,
                                        style: LumiereType.small(context),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      const SizedBox(height: 12),
                      LumiereTile(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    l10n.alertLifeReceived,
                                    style: LumiereType.card(context),
                                  ),
                                ),
                                Text(
                                  '${value.total}',
                                  style: LumiereType.number(context),
                                ),
                              ],
                            ),
                            Text(
                              l10n.alertLifeLastDays,
                              style: LumiereType.meta(context),
                            ),
                            const SizedBox(height: 12),
                            SeriesBars(
                              values: [for (final d in value.perDay) d.count],
                              labels: [
                                for (final d in value.perDay) _dayMonth(d.day),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      GroupedBlock(
                        label: l10n.alertLifeHistory,
                        children: [
                          if (value.history.isEmpty)
                            Padding(
                              padding: const EdgeInsets.all(16),
                              child: Text(
                                l10n.alertLifeHistoryNone,
                                style: LumiereType.small(context),
                              ),
                            ),
                          for (final h in value.history)
                            _RankRow(
                              leading: _ConsoleAvatar(
                                name: h.by ?? '?',
                                email: h.by,
                                size: 36,
                              ),
                              title: [
                                h.by ?? '?',
                                _historyLabel(h.action, l10n),
                              ].join(' '),
                              subtitle: _dayTime(h.at),
                            ),
                        ],
                      ),
                    ],
                    AsyncError() => [
                      LumiereTile(child: Text(l10n.consoleLoadError)),
                    ],
                    _ => [const LinearProgressIndicator(minHeight: 2)],
                  },
                  const SizedBox(height: 16),
                  OutlinedButton.icon(
                    icon: const Icon(SafeIcons.visibility),
                    label: Text(l10n.alertLifeSeeAsUser),
                    onPressed: () =>
                        Navigator.of(context, rootNavigator: true).push(
                          MaterialPageRoute<void>(
                            builder: (_) => AlertDetailScreen(
                              alertId: alert.id,
                              alert: alert,
                            ),
                          ),
                        ),
                  ),
                ],
              ),
            ),
            FicheActionBar(
              secondary: retracted
                  ? action(
                      'republish',
                      l10n.consoleRepublish,
                      SafeIcons.visibility,
                    )
                  : action(
                      'retract',
                      l10n.adminRetract,
                      SafeIcons.visibilityOff,
                    ),
              primary: action('edit', l10n.consoleEdit, SafeIcons.edit),
            ),
          ],
        ),
      ),
    );
  }
}

/// Aperçu d'une alerte comme dans sa fiche de l'appli : niveau, titre,
/// texte, élément signalé et image.
class _AlertPreview extends StatelessWidget {
  const new({required this.alert});

  final CommunityAlert alert;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: AlertLevelChip(level: alert.level),
        ),
        const SizedBox(height: 8),
        Text(
          alert.title,
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 6),
        Text(alert.body, style: theme.textTheme.bodyLarge),
        const SizedBox(height: 12),
        AlertElementView(alert: alert, compact: false),
        if (alert.kind != ReportKind.photo && alert.imagePath != null) ...[
          const SizedBox(height: 10),
          ContentImage(
            path: alert.imagePath!,
            alt: alert.imageAlt,
            bucket: 'alertes',
          ),
        ],
      ],
    );
  }
}

// --- Notifications de l'équipe sur le téléphone ---------------------------

/// Évènements de l'équipe, dans l'ordre des réglages.
const _teamEvents = [
  'signalement',
  'signalement_renvoye',
  'retour',
  'alerte_tres_recue',
  'compte_cree',
  'compte_supprime',
  'action_moderateur',
];

/// Évènements que reçoivent aussi les modérateurs.
const _moderatorEvents = {
  'signalement',
  'signalement_renvoye',
  'retour',
  'alerte_tres_recue',
};

/// « Sur mon téléphone » : chaque membre de l'équipe choisit ses
/// notifications (console › Notifications).
class _TeamPushCard extends ConsumerStatefulWidget {
  const new({required this.admin});

  final bool admin;

  @override
  ConsumerState<_TeamPushCard> createState() => _TeamPushCardState();
}

class _TeamPushCardState extends ConsumerState<_TeamPushCard> {
  /// Choix en cours, affiché tout de suite (comme les courriels).
  Set<String>? _events;

  Future<void> _toggle(String event, bool on) async {
    final l10n = AppLocalizations.of(context);
    final toaster = Toaster.of(context);
    final before = _events ?? ref.read(myTeamPushProvider).value ?? {};
    final after = {...before};
    on ? after.add(event) : after.remove(event);
    setState(() => _events = after);
    try {
      final session = await ref.read(accountProvider.notifier).fresh();
      if (session == null) throw const CommunityException(401);
      await ref.read(communityApiProvider).myTeamPushSave(session, after);
    } on Object {
      if (!mounted) return;
      setState(() => _events = before);
      toaster.showSnackBar(SnackBar(content: Text(l10n.adminActionFailed)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final saved = ref.watch(myTeamPushProvider);
    final events = _events ?? saved.value;
    final visible = [
      for (final e in _teamEvents)
        if (widget.admin || _moderatorEvents.contains(e)) e,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ContentHeader(
          icon: SafeIcons.smartphone,
          title: l10n.teamPushTitle,
          hint: l10n.teamPushHint,
        ),
        if (events == null && saved is AsyncError)
          LumiereTile(child: Text(l10n.consoleLoadError))
        else if (events == null)
          const LinearProgressIndicator(minHeight: 2)
        else
          GroupedBlock(
            children: [
              for (final event in visible)
                SwitchListTile(
                  title: Text(teamEventLabel(event, l10n)),
                  value: events.contains(event),
                  onChanged: withTap((on) => _toggle(event, on).ignore()),
                ),
            ],
          ),
      ],
    );
  }
}

/// Partie « Notifications » : le téléphone pour chacun, puis les e-mails
/// (administrateurs).
class _NotificationsTab extends StatelessWidget {
  const new({required this.admin});

  final bool admin;

  @override
  Widget build(BuildContext context) {
    if (!admin) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: const [_TeamPushCard(admin: false)],
      );
    }
    return const AdminMailTab(header: _TeamPushCard(admin: true));
  }
}

// --- Équipe : un seul administrateur ----------------------------------------

/// Alerte quand l'équipe n'a qu'un administrateur.
class _SingleAdminBanner extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = LumiereTokens.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: t.attentionSoft,
        borderRadius: BorderRadius.circular(LumiereSpace.radiusControl),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(SafeIcons.warning, color: t.attention),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.consoleSingleAdmin,
                    style: LumiereType.body(context)
                        .copyWith(fontWeight: FontWeight.w800),
                  ),
                  Text(
                    l10n.consoleSingleAdminHint,
                    style: LumiereType.small(context),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// --- Comptes : filtres -----------------------------------------------------

/// Filtres de la liste des comptes.
enum UserFilter { all, team, google, unconfirmed, blocked }

/// Vrai si [user] passe le filtre [filter] à [now].
bool userMatches(AdminUser user, UserFilter filter, DateTime now) =>
    switch (filter) {
      UserFilter.all => true,
      UserFilter.team => user.isAdmin || user.isModerator,
      UserFilter.google => user.provider == 'google',
      UserFilter.unconfirmed => !user.confirmed,
      UserFilter.blocked => user.blockedAt(now),
    };

/// Comptes triés par dernière visite (les plus récentes d'abord) ou par
/// date de création.
List<AdminUser> sortUsers(List<AdminUser> users, {required bool lastSeen}) =>
    [...users]..sort(
      (a, b) => lastSeen
          ? (b.lastSignInAt ?? DateTime(2000)).compareTo(
              a.lastSignInAt ?? DateTime(2000),
            )
          : b.createdAt.compareTo(a.createdAt),
    );

/// Nom d'un évènement de l'équipe (notifications, courriels).
String teamEventLabel(String event, AppLocalizations l10n) => switch (event) {
  'signalement' => l10n.mailEventReport,
  'signalement_renvoye' => l10n.mailEventResent,
  'retour' => l10n.mailEventFeedback,
  'compte_cree' => l10n.mailEventAccount,
  'compte_supprime' => l10n.mailEventDeleted,
  'alerte_tres_recue' => l10n.mailEventAlert,
  _ => l10n.mailEventModerator,
};

/// « 07/12 ».
String _dayMonth(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';

/// Action du journal en mots, pour l'historique d'une alerte.
String _historyLabel(String action, AppLocalizations l10n) => _logLabel(
  AdminLogEntry(at: DateTime(2026), action: action, detail: const {}),
  l10n,
);
