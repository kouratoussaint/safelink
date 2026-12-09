import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/core/icons/safe_icons.dart';
import 'package:safelink/core/settings/expert_mode_controller.dart';
import 'package:safelink/core/settings/preferences.dart';
import 'package:safelink/core/theme/safelink_colors.dart';
import 'package:safelink/core/widgets/surfaces.dart';
import 'package:safelink/core/widgets/top_toast.dart';
import 'package:safelink/features/analysis/analysis_service.dart';
import 'package:safelink/features/community/account_session.dart';
import 'package:safelink/features/community/alert_views.dart';
import 'package:safelink/features/community/alerts_screen.dart';
import 'package:safelink/features/community/community_api.dart';
import 'package:safelink/features/community/content_image_view.dart';
import 'package:safelink/features/community/report_sheet.dart';
import 'package:safelink/features/results/checklist.dart';
import 'package:safelink/features/results/reason_tiles.dart';
import 'package:safelink/features/results/result_widgets.dart';
import 'package:safelink/features/results/sentence_readings.dart';
import 'package:safelink/features/results/share_card.dart';
import 'package:safelink/features/share/invite.dart';
import 'package:safelink/l10n/generated/app_localizations.dart';

/// Alertes pour lesquelles l'utilisateur a déjà dit « Je l'ai reçu aussi »
/// (gardé sur le téléphone : un seul appui par alerte).
final NotifierProvider<ConfirmedAlerts, Set<String>> confirmedAlertsProvider =
    NotifierProvider(ConfirmedAlerts.new);

/// Voir [confirmedAlertsProvider].
class ConfirmedAlerts extends Notifier<Set<String>> {
  static const _key = 'community_confirmed_alerts';

  @override
  Set<String> build() =>
      (ref.watch(sharedPreferencesProvider).getStringList(_key) ?? const [])
          .toSet();

  /// Retient [id].
  Future<void> add(String id) async {
    state = {...state, id};
    final kept = state.toList();
    await ref
        .read(sharedPreferencesProvider)
        .setStringList(
          _key,
          kept.length > 300 ? kept.sublist(kept.length - 300) : kept,
        );
  }
}

/// Analyse locale de l'élément d'une alerte, pour expliquer « pourquoi » avec
/// les mêmes mots que les résultats de SafeLink. Nulle pour un numéro ou une
/// appli (rien à relire).
AnalysisOutcome? alertAnalysis(CommunityAlert alert) {
  try {
    return switch (alert.kind) {
      ReportKind.link => DeviceAnalysisService.analyzeNow(
        AnalysisKind.link,
        alert.element.contains('://')
            ? alert.element
            : 'https://${alert.element}',
      ),
      ReportKind.message || ReportKind.document || ReportKind.photo
          when (alert.excerpt ?? alert.element).trim().isNotEmpty =>
        DeviceAnalysisService.analyzeNow(
          AnalysisKind.message,
          alert.excerpt ?? alert.element,
        ),
      _ => null,
    };
  } on Object {
    return null;
  }
}

/// Fiche complète d'une alerte de la communauté.
class AlertDetailScreen extends ConsumerStatefulWidget {
  const new({required this.alertId, this.alert, super.key});

  final String alertId;

  /// Alerte venue de la liste ; sinon cherchée parmi les alertes publiées.
  final CommunityAlert? alert;

  @override
  ConsumerState<AlertDetailScreen> createState() => _AlertDetailScreenState();
}

class _AlertDetailScreenState extends ConsumerState<AlertDetailScreen> {
  CommunityAlert? _alert;
  AnalysisOutcome? _analysis;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _set(widget.alert);
  }

  void _set(CommunityAlert? alert) {
    if (alert == null || alert.id == _alert?.id) return;
    _alert = alert;
    _analysis = alertAnalysis(alert);
  }

  Future<void> _confirm(CommunityAlert alert) async {
    setState(() => _sending = true);
    final count = await confirmAlertReceived(context, ref, alert);
    if (!mounted) return;
    setState(() {
      _sending = false;
      if (count != null) _alert = alert.withConfirmations(count);
    });
  }

  Future<void> _warn(CommunityAlert alert) =>
      warnRelative(ref, AppLocalizations.of(context), alert);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (_alert == null) {
      final known = ref.watch(communityAlertsProvider).value;
      _set(known?.where((a) => a.id == widget.alertId).firstOrNull);
    }
    final alert = _alert;
    if (alert == null) {
      final loading = ref.watch(communityAlertsProvider).isLoading;
      return Scaffold(
        appBar: AppBar(title: Text(l10n.alertDetailTitle)),
        body: Center(
          child: loading
              ? const CircularProgressIndicator()
              : Padding(
                  padding: const EdgeInsets.all(32),
                  child: Text(l10n.alertNotFound, textAlign: TextAlign.center),
                ),
        ),
      );
    }
    final theme = Theme.of(context);
    final colors = SafeLinkColors.of(context);
    final expert = ref.watch(expertModeProvider);
    final (accent, soft) = alertColors(alert.level, colors);
    final confirmed = ref.watch(confirmedAlertsProvider).contains(alert.id);
    final analysis = _analysis;
    final message = switch (analysis) {
      MessageOutcome(:final result) => result.message,
      _ => null,
    };
    final readings = message == null
        ? const <Never>[]
        : visibleReadings(message);
    final signals = switch (analysis) {
      LinkOutcome(:final result) => result.signals,
      MessageOutcome(:final result) => result.message.signals,
      null => const <Never>[],
    };
    final checklist = analysis == null
        ? const <Never>[]
        : ChecklistSection.of(analysis, l10n);
    final tips = switch (alert.kind) {
      ReportKind.phone => [
        l10n.alertPhoneTip1,
        l10n.alertPhoneTip2,
        l10n.alertPhoneTip3,
      ],
      ReportKind.app => [
        l10n.alertAppTip1,
        l10n.alertAppTip2,
        l10n.alertAppTip3,
      ],
      _ => const <String>[],
    };
    return Scaffold(
      appBar: AppBar(title: Text(l10n.alertDetailTitle)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
          children: [
            // En-tête coloré par le niveau.
            DecoratedBox(
              decoration: BoxDecoration(
                color: soft,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: accent,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            alertKindIcon(alert.kind),
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              AlertLevelChip(level: alert.level),
                              const SizedBox(height: 4),
                              Text(
                                [
                                  alertKindLabel(alert.kind, l10n),
                                  alertAgo(
                                    alert.publishedAt,
                                    DateTime.now(),
                                    l10n,
                                  ),
                                ].join(' · '),
                                style: theme.textTheme.labelMedium?.copyWith(
                                  color: colors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Semantics(
                      header: true,
                      child: Text(
                        alert.title,
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(alert.body, style: theme.textTheme.bodyLarge),
                    if (alert.pinned || alert.expiresAt != null) ...[
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        children: [
                          if (alert.pinned)
                            Chip(
                              avatar: const Icon(SafeIcons.pushPin, size: 16),
                              label: Text(l10n.alertPinned),
                            ),
                          if (alert.expiresAt case final at?)
                            Chip(
                              avatar: const Icon(SafeIcons.timer, size: 16),
                              label: Text(l10n.alertUntil(alertDate(at))),
                            ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Icon(SafeIcons.groups, size: 18, color: accent),
                        const SizedBox(width: 6),
                        Text(
                          alertPeople(alert, l10n),
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: accent,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            SectionBlock(
              title:
                  alert.kind == ReportKind.message ||
                      alert.kind == ReportKind.photo
                  ? l10n.alertAsReceived
                  : l10n.alertAsReported,
              children: [
                SoftCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      AlertElementView(alert: alert, compact: false),
                      // Image d'une alerte écrite à la main (lot 5b).
                      if (alert.kind != ReportKind.photo &&
                          alert.imagePath != null) ...[
                        const SizedBox(height: 10),
                        ContentImage(
                          path: alert.imagePath!,
                          alt: alert.imageAlt,
                          bucket: 'alertes',
                        ),
                      ],
                      if (alert.kind != ReportKind.message &&
                          alert.excerpt != null &&
                          // Capture publiée sans image : déjà en bulle.
                          !(alert.kind == ReportKind.photo &&
                              alert.imagePath == null)) ...[
                        const SizedBox(height: 10),
                        AlertElementView(
                          alert: CommunityAlert(
                            id: alert.id,
                            kind: ReportKind.message,
                            element: alert.excerpt!,
                            title: alert.title,
                            body: alert.body,
                            level: alert.level,
                            publishedAt: alert.publishedAt,
                          ),
                          compact: false,
                        ),
                      ],
                      if (alert.kind == ReportKind.message ||
                          alert.kind == ReportKind.photo ||
                          alert.excerpt != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          l10n.alertMaskedNote,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.textSecondary,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            if (readings.isNotEmpty) ...[
              const SizedBox(height: 20),
              SentenceReadingsSection(readings: readings),
            ],
            if (signals.isNotEmpty) ...[
              const SizedBox(height: 20),
              SectionBlock(
                title: l10n.alertWhy,
                children: [
                  ReasonList(
                    signals: signals,
                    expert: expert,
                    emptyText: l10n.sectionWhyEmpty,
                  ),
                ],
              ),
            ],
            if (checklist.isNotEmpty) ...[
              const SizedBox(height: 20),
              ChecklistSection(items: checklist),
            ],
            if (tips.isNotEmpty) ...[
              const SizedBox(height: 20),
              SectionBlock(
                title: l10n.alertWhat,
                children: [
                  SoftCard(
                    child: BulletList(items: tips, icon: SafeIcons.checkCircle),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 24),
            if (alert.retractedAt == null)
              FilledButton.tonalIcon(
                icon: _sending
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Icon(
                        confirmed ? SafeIcons.checkCircle : SafeIcons.groups,
                      ),
                label: Text(
                  confirmed ? l10n.alertReceivedDone : l10n.alertReceivedToo,
                ),
                onPressed: confirmed || _sending ? null : () => _confirm(alert),
              ),
            const SizedBox(height: 10),
            FilledButton.icon(
              icon: const Icon(SafeIcons.share),
              label: Text(l10n.alertWarnRelative),
              onPressed: () => _warn(alert),
            ),
          ],
        ),
      ),
    );
  }
}

/// « Je l'ai reçu aussi » : envoyé une fois par alerte ; message bref de
/// remerciement ou d'erreur. Rend le nouveau nombre, ou `null`.
Future<int?> confirmAlertReceived(
  BuildContext context,
  WidgetRef ref,
  CommunityAlert alert,
) async {
  final l10n = AppLocalizations.of(context);
  final messenger = Toaster.of(context);
  try {
    final session = await ref.read(accountProvider.notifier).fresh();
    final count = await ref
        .read(communityApiProvider)
        .confirmAlert(
          alert.id,
          installation: ref.read(installationIdProvider),
          session: session,
        );
    await ref.read(confirmedAlertsProvider.notifier).add(alert.id);
    ref.invalidate(communityAlertsProvider);
    messenger.showSnackBar(SnackBar(content: Text(l10n.alertReceivedThanks)));
    return count;
  } on Object {
    messenger.showSnackBar(SnackBar(content: Text(l10n.alertsError)));
    return null;
  }
}

/// Élément d'une alerte, sans lien cliquable, pour le partage ou la copie.
String alertShareElement(CommunityAlert alert) {
  final (host, path) = neutralLink(alert.element);
  return switch (alert.kind) {
    ReportKind.link => '$host$path',
    ReportKind.phone => groupDigits(alert.element),
    ReportKind.message ||
    ReportKind.photo => '« ${alert.excerpt ?? alert.element} »',
    _ => alert.element,
  };
}

/// « Prévenir un proche » : l'alerte partagée en texte.
Future<void> warnRelative(
  WidgetRef ref,
  AppLocalizations l10n,
  CommunityAlert alert,
) async {
  await ref
      .read(outgoingShareProvider)
      .shareText(
        l10n.alertShareText(
          alert.title,
          alertShareElement(alert),
          alert.body,
          safeLinkStoreUrl,
        ),
        l10n.alertWarnRelative,
      );
}
