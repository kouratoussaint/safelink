import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/app/routes.dart';
import 'package:safelink/core/icons/safe_icons.dart';
import 'package:safelink/core/theme/safelink_colors.dart';
import 'package:safelink/features/analysis/analysis_service.dart';
import 'package:safelink/features/community/alert_views.dart';
import 'package:safelink/features/community/alerts_screen.dart';
import 'package:safelink/features/community/community_api.dart';
import 'package:safelink/l10n/generated/app_localizations.dart';
import 'package:safelink_engine/safelink_engine.dart';

// « Signalé par la communauté » (étape 4b) : pendant l'analyse, SafeLink
// compare les liens et les numéros vérifiés aux alertes publiées par
// l'équipe. Une correspondance s'ajoute au résultat ; elle ne change pas
// le verdict du moteur, qui reste la détection réelle.

String _host(String host) {
  final h = host.toLowerCase();
  return h.startsWith('www.') ? h.substring(4) : h;
}

String _lastDigits(String text) {
  final digits = text.replaceAll(RegExp(r'\D'), '');
  return digits.length > 8 ? digits.substring(digits.length - 8) : digits;
}

/// Alertes publiées qui visent un lien ou un numéro de [outcome], les plus
/// reçues d'abord.
List<CommunityAlert> communityMatches(
  AnalysisOutcome outcome,
  List<CommunityAlert> alerts,
) {
  final links = <ParsedUrl>[
    ...switch (outcome) {
      LinkOutcome(:final result) => [?result.url],
      MessageOutcome(:final result) => [
        for (final l in result.links) ?l.result.url,
      ],
    },
    for (final d in outcome.destinations.values) ?d.url,
  ];
  final phones = switch (outcome) {
    MessageOutcome(:final result) => {
      for (final p
          in result.message.extraction?.phoneNumbers ??
              const <ExtractedPhoneNumber>[])
        _lastDigits(p.digits),
    },
    LinkOutcome() => const <String>{},
  };
  bool matches(CommunityAlert alert) {
    if (alert.retractedAt != null) return false;
    switch (alert.kind) {
      case ReportKind.link:
        final target = Uri.tryParse(alert.element);
        if (target == null || target.host.isEmpty) return false;
        final path = target.path == '/' ? '' : target.path;
        return links.any(
          (url) =>
              _host(url.host) == _host(target.host) &&
              (path.isEmpty || url.path.startsWith(path)),
        );
      case ReportKind.phone:
        final digits = _lastDigits(alert.element);
        return digits.length == 8 && phones.contains(digits);
      case ReportKind.message ||
          ReportKind.document ||
          ReportKind.app ||
          ReportKind.photo:
        return false;
    }
  }

  return [
    for (final alert in alerts)
      if (matches(alert)) alert,
  ]..sort((a, b) => b.people.compareTo(a.people));
}

/// Carte « Signalé par la communauté », sous le verdict ; rien sans
/// correspondance.
class CommunityMatchCard extends ConsumerWidget {
  const new({required this.outcome, super.key});

  final AnalysisOutcome outcome;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(communityEnabledProvider)) return const SizedBox.shrink();
    final alerts = ref.watch(communityAlertsProvider).value;
    if (alerts == null) return const SizedBox.shrink();
    final matches = communityMatches(outcome, alerts);
    if (matches.isEmpty) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = SafeLinkColors.of(context);
    final alert = matches.first;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Material(
        color: colors.dangerSoft,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () =>
              context.go(AppRoutes.communityAlert(alert.id), extra: alert),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: colors.danger,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(SafeIcons.groups, color: Colors.white),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.communityMatchTitle,
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: colors.danger,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(alert.title, style: theme.textTheme.bodyMedium),
                      Text(
                        [
                          alertPeople(alert, l10n),
                          if (matches.length > 1)
                            l10n.communityMatchMore(matches.length - 1),
                        ].join(' · '),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(SafeIcons.chevronRight, color: colors.danger),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
