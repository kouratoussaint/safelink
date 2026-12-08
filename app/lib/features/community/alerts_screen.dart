import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/app/routes.dart';
import 'package:safelink/core/icons/safe_icons.dart';
import 'package:safelink/core/theme/safelink_colors.dart';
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

/// « Alertes de la communauté » : arnaques signalées par des utilisateurs
/// et vérifiées par l'équipe SafeLink avant d'être publiées.
class CommunityAlertsScreen extends ConsumerStatefulWidget {
  const new({super.key});

  @override
  ConsumerState<CommunityAlertsScreen> createState() =>
      _CommunityAlertsScreenState();
}

class _CommunityAlertsScreenState extends ConsumerState<CommunityAlertsScreen> {
  /// Type affiché ; null : toutes.
  ReportKind? _filter;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = SafeLinkColors.of(context);
    if (!ref.watch(communityEnabledProvider)) {
      return Scaffold(
        appBar: TabAppBar(title: l10n.alertsTitle),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Text(
              l10n.alertsUnavailable,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyLarge,
            ),
          ),
        ),
      );
    }
    final alerts = ref.watch(communityAlertsProvider);
    Future<void> refresh() => ref.refresh(communityAlertsProvider.future);
    return Scaffold(
      appBar: TabAppBar(title: l10n.alertsTitle),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: refresh,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              Text(
                l10n.alertsIntro,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.textSecondary,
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
                      style: theme.textTheme.bodyLarge,
                    ),
                  ),
                ],
                AsyncData(:final value) => [
                  _Filters(
                    kinds: {for (final a in value) a.kind},
                    selected: _filter,
                    onSelected: (kind) => setState(() => _filter = kind),
                  ),
                  const SizedBox(height: 12),
                  for (final alert in value)
                    if (_filter == null || alert.kind == _filter)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: AlertCompactCard(
                          alert: alert,
                          onTap: () => context.go(
                            AppRoutes.communityAlert(alert.id),
                            extra: alert,
                          ),
                        ),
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
            ],
          ),
        ),
      ),
    );
  }
}

/// Filtres par type, seulement pour les types présents.
class _Filters extends StatelessWidget {
  const new({
    required this.kinds,
    required this.selected,
    required this.onSelected,
  });

  final Set<ReportKind> kinds;
  final ReportKind? selected;
  final ValueChanged<ReportKind?> onSelected;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (kinds.length < 2) return const SizedBox.shrink();
    String label(ReportKind kind) => switch (kind) {
      ReportKind.link => l10n.alertsFilterLinks,
      ReportKind.message => l10n.alertsFilterMessages,
      ReportKind.app => l10n.alertsFilterApps,
      ReportKind.phone => l10n.alertsFilterPhones,
      ReportKind.document => l10n.alertsFilterDocuments,
      ReportKind.photo => l10n.alertsFilterPhotos,
    };
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          ChoiceChip(
            label: Text(l10n.alertsFilterAll),
            selected: selected == null,
            onSelected: (_) => onSelected(null),
          ),
          for (final kind in ReportKind.values)
            if (kinds.contains(kind)) ...[
              const SizedBox(width: 8),
              ChoiceChip(
                avatar: Icon(alertKindIcon(kind), size: 16),
                label: Text(label(kind)),
                selected: selected == kind,
                onSelected: (_) => onSelected(selected == kind ? null : kind),
              ),
            ],
        ],
      ),
    );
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
