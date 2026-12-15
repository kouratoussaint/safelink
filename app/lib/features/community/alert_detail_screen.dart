import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/core/icons/safe_icons.dart';
import 'package:safelink/core/platform/iphone_store.dart';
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
import 'package:safelink/features/feedback/feedback_mail.dart';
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

/// Alertes masquées sur ce téléphone (« Masquer cette alerte », règle 1.2
/// de l'App Store) : elles ne sont plus montrées dans la liste.
final NotifierProvider<HiddenAlerts, Set<String>> hiddenAlertsProvider =
    NotifierProvider(HiddenAlerts.new);

/// Voir [hiddenAlertsProvider].
class HiddenAlerts extends Notifier<Set<String>> {
  static const _key = 'community_hidden_alerts';

  @override
  Set<String> build() =>
      (ref.watch(sharedPreferencesProvider).getStringList(_key) ?? const [])
          .toSet();

  /// Masque [id].
  Future<void> hide(String id) => _save({...state, id});

  /// Réaffiche [id].
  Future<void> show(String id) => _save({...state}..remove(id));

  /// Réaffiche toutes les alertes.
  Future<void> showAll() => _save(const {});

  Future<void> _save(Set<String> ids) async {
    state = ids;
    final kept = ids.toList();
    await ref
        .read(sharedPreferencesProvider)
        .setStringList(
          _key,
          kept.length > 300 ? kept.sublist(kept.length - 300) : kept,
        );
  }
}

/// « Masquer cette alerte » : l'alerte quitte la liste, avec « Annuler ».
Future<void> hideAlert(
  BuildContext context,
  WidgetRef ref,
  CommunityAlert alert,
) async {
  final l10n = AppLocalizations.of(context);
  final messenger = Toaster.of(context);
  final hidden = ref.read(hiddenAlertsProvider.notifier);
  await hidden.hide(alert.id);
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(l10n.alertHidden),
        action: SnackBarAction(
          label: l10n.alertHiddenUndo,
          onPressed: () => unawaited(hidden.show(alert.id)),
        ),
      ),
    );
}

/// « Signaler un problème avec cette alerte » : la personne choisit le
/// problème, voit l'e-mail préparé pour l'équipe, puis l'envoie elle-même
/// (règle 1.2 de l'App Store). Rend vrai si l'e-mail a été préparé.
Future<bool> reportAlertProblem(
  BuildContext context,
  WidgetRef ref,
  CommunityAlert alert,
) async {
  final l10n = AppLocalizations.of(context);
  final to = ref.read(contactAddressProvider);
  if (to == null) return false;
  final reasons = [
    l10n.alertReportOffensive,
    l10n.alertReportWrong,
    l10n.alertReportPrivate,
    l10n.alertReportOther,
  ];
  final reason = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    useSafeArea: true,
    builder: (context) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text(
              l10n.alertReportTitle,
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
          ),
          for (final r in reasons)
            ListTile(
              leading: const Icon(SafeIcons.flag),
              title: Text(r),
              onTap: () => Navigator.of(context).pop(r),
            ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
  if (reason == null || !context.mounted) return false;
  await writeFeedbackMail(
    context,
    ref,
    to: to,
    title: l10n.alertReport,
    intro: l10n.alertReportIntro,
    subject: l10n.alertReportSubject(alert.title),
    body: l10n.alertReportBody(alert.title, alert.id, reason),
  );
  return true;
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
        if (iphoneApp) l10n.alertAppTip2Iphone else l10n.alertAppTip2,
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
            const SizedBox(height: 18),
            // Règle 1.2 de l'App Store : signaler un contenu, et ne plus le
            // voir.
            if (ref.watch(contactAddressProvider) != null)
              TextButton.icon(
                icon: const Icon(SafeIcons.flag),
                label: Text(l10n.alertReport),
                onPressed: () =>
                    unawaited(reportAlertProblem(context, ref, alert)),
              ),
            TextButton.icon(
              icon: const Icon(SafeIcons.visibilityOff),
              label: Text(l10n.alertHide),
              onPressed: () async {
                await hideAlert(context, ref, alert);
                if (context.mounted) Navigator.of(context).maybePop();
              },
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
          safeLinkStoreLink,
        ),
        l10n.alertWarnRelative,
      );
}
