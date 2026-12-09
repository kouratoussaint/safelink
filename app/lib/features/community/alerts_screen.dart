import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/app/routes.dart';
import 'package:safelink/core/icons/safe_icons.dart';
import 'package:safelink/core/theme/lumiere_tokens.dart';
import 'package:safelink/core/theme/safelink_colors.dart';
import 'package:safelink/core/widgets/lumiere.dart';
import 'package:safelink/core/widgets/surfaces.dart';
import 'package:safelink/features/community/alert_views.dart';
import 'package:safelink/features/community/community_api.dart';
import 'package:safelink/features/community/report_sheet.dart';
import 'package:safelink/features/results/verdict_presentation.dart';
import 'package:safelink/l10n/generated/app_localizations.dart';
import 'package:safelink_engine/safelink_engine.dart';

/// Alertes publiées (les plus récentes d'abord).
final FutureProvider<List<CommunityAlert>> communityAlertsProvider =
    FutureProvider.autoDispose(
      (ref) => ref.watch(communityApiProvider).alerts(),
      retry: (_, _) => null,
    );

/// Élément d'une alerte, affiché sans être cliquable : lien neutralisé
/// (« faux-site[.]top »), numéro groupé.
String alertElement(CommunityAlert alert) => switch (alert.kind) {
  ReportKind.link =>
    alert.element.replaceFirst(RegExp('^https?://'), '').replaceAll('.', '[.]'),
  ReportKind.phone => groupDigits(alert.element),
  _ => alert.element,
};

/// Date courte : « 08/12/2026 ».
String alertDate(DateTime date) {
  final d = date.toLocal();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(d.day)}/${two(d.month)}/${d.year}';
}

/// Groupe de la liste des alertes.
enum AlertGroup { pinned, today, yesterday, week, older }

/// Groupe d'une alerte publiée, vu à [now].
AlertGroup alertGroupOf(CommunityAlert alert, DateTime now) {
  if (alert.pinned) return AlertGroup.pinned;
  final local = now.toLocal();
  final today = DateTime(local.year, local.month, local.day);
  final at = alert.publishedAt.toLocal();
  final day = DateTime(at.year, at.month, at.day);
  final days = today.difference(day).inDays;
  if (days <= 0) return AlertGroup.today;
  if (days == 1) return AlertGroup.yesterday;
  if (days < 7) return AlertGroup.week;
  return AlertGroup.older;
}

/// Ce que montre la liste : toutes, messages ou captures.
enum AlertsFilter { all, messages, photos }

/// « Alertes de la communauté » (DA « Lumière », piste C) : en-tête avec
/// mise en garde, recherche, filtres avec compteurs, alertes groupées par
/// jour, invitation à signaler.
class CommunityAlertsScreen extends ConsumerStatefulWidget {
  const new({super.key, this.now});

  /// Heure de référence (tests).
  final DateTime? now;

  @override
  ConsumerState<CommunityAlertsScreen> createState() =>
      _CommunityAlertsScreenState();
}

class _CommunityAlertsScreenState extends ConsumerState<CommunityAlertsScreen> {
  AlertsFilter _filter = AlertsFilter.all;
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  bool _matches(CommunityAlert alert) {
    final ok = switch (_filter) {
      AlertsFilter.all => true,
      AlertsFilter.messages => alert.kind == ReportKind.message,
      AlertsFilter.photos => alert.kind == ReportKind.photo,
    };
    final query = _search.text.trim().toLowerCase();
    if (!ok || query.isEmpty) return ok;
    return [
      alert.title,
      alert.body,
      alert.element,
      ?alert.excerpt,
    ].any((t) => t.toLowerCase().contains(query));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = LumiereTokens.of(context);
    if (!ref.watch(communityEnabledProvider)) {
      return Scaffold(
        appBar: TabAppBar(title: l10n.alertsTitle),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Text(
              l10n.alertsUnavailable,
              textAlign: TextAlign.center,
              style: LumiereType.body(context),
            ),
          ),
        ),
      );
    }
    final alerts = ref.watch(communityAlertsProvider);
    Future<void> refresh() => ref.refresh(communityAlertsProvider.future);
    final now = widget.now ?? DateTime.now();
    String groupLabel(AlertGroup g) => switch (g) {
      AlertGroup.pinned => l10n.alertsGroupPinned,
      AlertGroup.today => l10n.alertsGroupToday,
      AlertGroup.yesterday => l10n.alertsGroupYesterday,
      AlertGroup.week => l10n.alertsGroupWeek,
      AlertGroup.older => l10n.alertsGroupOlder,
    };
    return Scaffold(
      appBar: TabAppBar(title: l10n.alertsTitle),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: refresh,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              LumiereSpace.screen,
              4,
              LumiereSpace.screen,
              28,
            ),
            children: [
              Text(
                l10n.alertsLead,
                style: LumiereType.body(context, color: t.muted),
              ),
              const SizedBox(height: 12),
              Semantics(
                container: true,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: t.attentionSoft,
                    borderRadius: BorderRadius.circular(
                      LumiereSpace.radiusControl,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(SafeIcons.doNotTouch, size: 20, color: t.attention),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          l10n.alertsWarning,
                          style: LumiereType.body(
                            context,
                            color: t.attention,
                          ).copyWith(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              ...switch (alerts) {
                AsyncData(:final value) when value.isEmpty => [
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 32),
                    child: Text(
                      l10n.alertsEmpty,
                      textAlign: TextAlign.center,
                      style: LumiereType.body(context),
                    ),
                  ),
                ],
                AsyncData(:final value) => [
                  TextField(
                    controller: _search,
                    onChanged: (_) => setState(() {}),
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      hintText: l10n.alertsSearch,
                      prefixIcon: const Icon(SafeIcons.search),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(
                          LumiereSpace.radiusControl,
                        ),
                        borderSide: BorderSide(color: t.stroke),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(
                          LumiereSpace.radiusControl,
                        ),
                        borderSide: BorderSide(color: t.stroke),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SegmentedFilter<AlertsFilter>(
                    choices: [
                      (
                        value: AlertsFilter.all,
                        label: l10n.alertsFilterAll,
                        count: value.length,
                      ),
                      (
                        value: AlertsFilter.messages,
                        label: l10n.alertsFilterMessages,
                        count: value
                            .where((a) => a.kind == ReportKind.message)
                            .length,
                      ),
                      (
                        value: AlertsFilter.photos,
                        label: l10n.alertsFilterPhotos,
                        count: value
                            .where((a) => a.kind == ReportKind.photo)
                            .length,
                      ),
                    ],
                    selected: _filter,
                    onChanged: (f) => setState(() => _filter = f),
                  ),
                  const SizedBox(height: 20),
                  ..._groups(
                    context,
                    value.where(_matches).toList(),
                    now,
                    groupLabel,
                  ),
                ],
                AsyncError() => [
                  Text(l10n.alertsError, textAlign: TextAlign.center),
                  const SizedBox(height: 12),
                  Center(
                    child: OutlinedButton.icon(
                      icon: const Icon(SafeIcons.refresh),
                      label: Text(l10n.analysisRetry),
                      onPressed: refresh,
                    ),
                  ),
                ],
                _ => [
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 32),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                ],
              },
              const SizedBox(height: 8),
              InviteBox(
                child: Row(
                  children: [
                    const IconBadge(SafeIcons.campaign, size: 44),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.alertsInviteTitle,
                            style: LumiereType.card(context),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            l10n.alertsInviteBody,
                            style: LumiereType.small(context),
                          ),
                          const SizedBox(height: 10),
                          FilledButton(
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(0, 44),
                            ),
                            onPressed: () => context.go(AppRoutes.home),
                            child: Text(l10n.alertsInviteButton),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _groups(
    BuildContext context,
    List<CommunityAlert> shown,
    DateTime now,
    String Function(AlertGroup) label,
  ) {
    if (shown.isEmpty) {
      return [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 24),
          child: Text(
            AppLocalizations.of(context).alertsNoMatch,
            textAlign: TextAlign.center,
            style: LumiereType.body(context),
          ),
        ),
      ];
    }
    final groups = <AlertGroup, List<CommunityAlert>>{};
    for (final alert in shown) {
      (groups[alertGroupOf(alert, now)] ??= []).add(alert);
    }
    return [
      for (final group in AlertGroup.values)
        if (groups[group] case final list?) ...[
          GroupedBlock(
            label: label(group),
            children: [
              for (final alert in list)
                AlertListRow(
                  alert: alert,
                  now: now,
                  onTap: () => context.go(
                    AppRoutes.communityAlert(alert.id),
                    extra: alert,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 20),
        ],
    ];
  }
}

/// Une alerte en entier, pour la console d'administration : titre, texte,
/// élément neutralisé, date.
class CommunityAlertCard extends StatelessWidget {
  const new({required this.alert, this.trailing, super.key});

  final CommunityAlert alert;

  /// Actions (administration).
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = SafeLinkColors.of(context);
    final level = alert.level == 'danger'
        ? RiskLevel.danger
        : RiskLevel.attention;
    final accent = VerdictPresentation.colorOf(context, level);
    return SoftCard(
      padding: EdgeInsets.zero,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              width: 6,
              decoration: BoxDecoration(
                color: accent,
                borderRadius: const BorderRadius.horizontal(
                  left: Radius.circular(20),
                ),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 14, 16, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      alert.title,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(alert.body, style: theme.textTheme.bodyMedium),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: VerdictPresentation.softColorOf(context, level),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        alertElement(alert),
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      [
                        l10n.alertsPublished(alertDate(alert.publishedAt)),
                        if (alert.retractedAt != null) l10n.adminRetracted,
                      ].join(' · '),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                    ?trailing,
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
