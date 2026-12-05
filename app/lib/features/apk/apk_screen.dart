import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/core/icons/safe_icons.dart';
import 'package:safelink/core/illustrations/illustration.dart';
import 'package:safelink/core/settings/expert_mode_controller.dart';
import 'package:safelink/core/theme/safelink_colors.dart';
import 'package:safelink/core/widgets/surfaces.dart';
import 'package:safelink/features/ai/ai_advice_card.dart';
import 'package:safelink/features/ai/ai_app_subject.dart';
import 'package:safelink/features/analysis/analysis_screen.dart';
import 'package:safelink/features/apk/apk_check.dart';
import 'package:safelink/features/feedback/false_result.dart';
import 'package:safelink/features/results/permissions_view.dart';
import 'package:safelink/features/results/reason_tiles.dart';
import 'package:safelink/features/results/report.dart';
import 'package:safelink/features/results/result_views.dart';
import 'package:safelink/features/results/result_widgets.dart';
import 'package:safelink/features/results/share_card.dart';
import 'package:safelink/features/results/verdict_hero.dart';
import 'package:safelink/features/results/verdict_presentation.dart';
import 'package:safelink/features/tips/official_numbers_block.dart';
import 'package:safelink/l10n/generated/app_localizations.dart';
import 'package:safelink_engine/safelink_engine.dart';

/// Vérification d'un fichier APK reçu : sans fichier, l'écran explique et
/// ouvre le sélecteur du système ; avec un fichier (choisi ou partagé), il
/// l'examine sans l'installer et montre le verdict.
class ApkScreen extends ConsumerStatefulWidget {
  const new({this.request, super.key});

  /// Fichier partagé vers SafeLink ; nul depuis l'accueil.
  final ApkCheckRequest? request;

  @override
  ConsumerState<ApkScreen> createState() => _ApkScreenState();
}

class _ApkScreenState extends ConsumerState<ApkScreen> {
  late ApkCheckRequest? _request = widget.request;

  @override
  void didUpdateWidget(ApkScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Un nouveau fichier partagé pendant que l'écran est ouvert.
    if (widget.request != oldWidget.request && widget.request != null) {
      _request = widget.request;
    }
  }

  Future<void> _pick() async {
    final uri = await ref.read(apkPlatformProvider).pick();
    if (!mounted || uri == null) return;
    setState(() => _request = ApkCheckRequest(uri));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final request = _request;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.apkTitle)),
      body: SafeArea(
        child: request == null
            ? _ApkIntro(onPick: _pick)
            : switch (ref.watch(apkCheckProvider(request))) {
                AsyncData(:final value) => switch (value) {
                  ApkCheckOutcome(inspection: ApkTooLarge()) => _ApkMessage(
                    icon: SafeIcons.sdCardAlert,
                    title: l10n.apkTooLargeTitle,
                    body: l10n.apkTooLargeBody,
                    action: FilledButton.icon(
                      icon: const Icon(SafeIcons.folderOpen),
                      label: Text(l10n.apkPickAnother),
                      onPressed: _pick,
                    ),
                  ),
                  ApkCheckOutcome(:final inspection, :final result?) =>
                    ApkResultView(
                      result: result,
                      icon: switch (inspection) {
                        ApkInspected(:final icon) => icon,
                        _ => null,
                      },
                      onPickAnother: _pick,
                    ),
                  ApkCheckOutcome() => _ApkMessage(
                    icon: SafeIcons.error,
                    title: l10n.analysisErrorTitle,
                    body: l10n.analysisErrorBody,
                    action: FilledButton.icon(
                      icon: const Icon(SafeIcons.folderOpen),
                      label: Text(l10n.apkPickAnother),
                      onPressed: _pick,
                    ),
                  ),
                },
                AsyncError() => _ApkMessage(
                  icon: SafeIcons.error,
                  title: l10n.analysisErrorTitle,
                  body: l10n.analysisErrorBody,
                  action: FilledButton.icon(
                    icon: const Icon(SafeIcons.refresh),
                    label: Text(l10n.analysisRetry),
                    onPressed: () => ref.invalidate(apkCheckProvider(request)),
                  ),
                ),
                _ => const _ApkRunning(),
              },
      ),
    );
  }
}

/// Explication et bouton du sélecteur de fichiers.
class _ApkIntro extends StatelessWidget {
  const new({required this.onPick});

  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = SafeLinkColors.of(context);
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const Center(child: Illustration(Illustrations.fakeApp, width: 132)),
        const SizedBox(height: 12),
        Semantics(
          header: true,
          child: Text(
            l10n.homeApkTitle,
            textAlign: TextAlign.center,
            style: theme.textTheme.titleLarge,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          l10n.apkIntroBody,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyLarge,
        ),
        const SizedBox(height: 24),
        Center(
          child: FilledButton.icon(
            icon: const Icon(SafeIcons.folderOpen),
            label: Text(l10n.apkPickButton),
            onPressed: onPick,
          ),
        ),
        const SizedBox(height: 24),
        Text(
          l10n.apkIntroShare,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: colors.textSecondary,
          ),
        ),
      ],
    );
  }
}

/// Examen en cours ; il dure en général moins d'une seconde.
class _ApkRunning extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const ExcludeSemantics(child: Scanner(online: false)),
          const SizedBox(height: 20),
          Semantics(
            liveRegion: true,
            child: Text(
              l10n.apkRunning,
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
        ],
      ),
    );
  }
}

/// Message plein écran : erreur ou fichier refusé.
class _ApkMessage extends StatelessWidget {
  const new({
    required this.icon,
    required this.title,
    required this.body,
    required this.action,
  });

  final IconData icon;
  final String title;
  final String body;
  final Widget action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        ExcludeSemantics(
          child: Icon(icon, size: 48, color: theme.colorScheme.primary),
        ),
        const SizedBox(height: 16),
        Semantics(
          header: true,
          child: Text(
            title,
            textAlign: TextAlign.center,
            style: theme.textTheme.titleLarge,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          body,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium,
        ),
        const SizedBox(height: 24),
        Center(child: action),
      ],
    );
  }
}

/// Résultat de l'examen d'un APK : verdict en grand, carte de l'appli,
/// pouvoirs relevés et gestes en pictogrammes ; limites et détails
/// techniques repliés hors du mode expert.
class ApkResultView extends ConsumerWidget {
  const new({required this.result, this.icon, this.onPickAnother, super.key});

  final ApkAnalysisResult result;

  /// Icône de l'appli (PNG), si elle a pu être lue.
  final Uint8List? icon;

  /// Ouvre le sélecteur pour examiner un autre fichier.
  final VoidCallback? onPickAnother;

  /// Rang d'affichage d'une raison : pouvoirs d'abord, du plus grave au
  /// moins grave, puis les indices sur l'origine du fichier.
  static int _rank(RiskSignal s) {
    final i = ApkSignalCodes.all.indexOf(s.code);
    return i < 0 ? ApkSignalCodes.all.length : i;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final expert = ref.watch(expertModeProvider);
    final presentation = VerdictPresentation.forApk(result, l10n);
    final facts = result.facts;
    final signals = [...result.signals]
      ..sort((a, b) => _rank(a).compareTo(_rank(b)));
    final actions = result.recommendedActions;
    final limits = ResultSection(
      title: l10n.sectionNotChecked,
      children: [
        BulletList(
          icon: SafeIcons.info,
          items: [for (final l in result.limitations) l.description],
        ),
      ],
    );
    return ResultList(
      children: [
        VerdictHero(
          presentation: presentation,
          expert: expert,
          confidence: result.verdict == ApkVerdict.invalidApk
              ? null
              : result.confidence,
          speech: verdictSpeech(
            l10n,
            presentation,
            signals: signals,
            actions: actions,
            about: facts?.label,
          ),
        ),
        if (facts != null)
          ApkIdentityCard(
            facts: facts,
            icon: icon,
            color: VerdictPresentation.colorOf(context, presentation.level),
          ),
        SectionBlock(
          title: l10n.sectionWhy,
          children: [
            ReasonList(
              signals: signals,
              expert: expert,
              emptyText: l10n.sectionWhyEmpty,
            ),
          ],
        ),
        if (aiSubjectForApk(result) case final subject?)
          AiSubjectAdviceCard(subject: subject),
        if (result.verdict == ApkVerdict.highRiskApk) const VictimSheetLink(),
        if (facts != null)
          SoftCard(
            child: PermissionsView(
              permissions: facts.permissions,
              beforeInstall: true,
            ),
          ),
        SectionBlock(
          title: l10n.sectionWhatToDo,
          children: [ActionGrid(actions: actions, expert: expert)],
        ),
        if (facts != null && worthReporting(presentation.level, signals))
          ReportSection(signals: signals),
        if (expert) ...[
          limits,
          if (facts != null)
            TechnicalDetailsSection(rows: apkDetailRows(facts, l10n)),
        ] else
          MoreSection(children: [limits]),
        if (facts != null)
          OutlinedButton.icon(
            icon: const Icon(SafeIcons.share),
            label: Text(l10n.shareImageButton),
            onPressed: () =>
                showShareCardSheet(context, ShareCardData.ofApk(result, l10n)),
          ),
        if (onPickAnother case final pick?)
          Center(
            child: OutlinedButton.icon(
              icon: const Icon(SafeIcons.folderOpen),
              label: Text(l10n.apkPickAnother),
              onPressed: pick,
            ),
          ),
        if (facts != null)
          FalseResultButton(report: FalseResultReport.ofApk(result)),
      ],
    );
  }
}

/// Carte de l'appli : icône, nom, version et taille.
class ApkIdentityCard extends StatelessWidget {
  const new({required this.facts, required this.color, this.icon, super.key});

  final ApkFacts facts;
  final Uint8List? icon;

  /// Couleur du verdict, pour le pictogramme de secours.
  final Color color;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = SafeLinkColors.of(context);
    final name = facts.label ?? l10n.apkUnnamed;
    final size = facts.sizeBytes;
    final details = [
      if (facts.versionName case final version?) l10n.apkVersion(version),
      if (size != null) l10n.apkSizeMb(apkMegabytes(size)),
    ].join(' · ');
    final fallback = PictoBadge(icon: SafeIcons.android, color: color);
    final icon = this.icon;
    return SoftCard(
      child: Semantics(
        container: true,
        label: [
          l10n.apkIdentityTitle,
          name,
          if (details.isNotEmpty) details,
          l10n.apkNeverInstalled,
        ].join('. '),
        child: ExcludeSemantics(
          child: Row(
            children: [
              if (icon == null)
                fallback
              else
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.memory(
                    icon,
                    width: 48,
                    height: 48,
                    gaplessPlayback: true,
                    errorBuilder: (_, _, _) => fallback,
                  ),
                ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (details.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(details, style: theme.textTheme.bodyMedium),
                    ],
                    const SizedBox(height: 4),
                    Text(
                      l10n.apkNeverInstalled,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.textSecondary,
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
}

/// Taille en mégaoctets, à la française (« 12,3 »).
String apkMegabytes(int bytes) =>
    (bytes / (1024 * 1024)).toStringAsFixed(1).replaceAll('.', ',');

/// Lignes des détails techniques (mode expert).
List<DetailRow> apkDetailRows(ApkFacts facts, AppLocalizations l10n) {
  final unknown = l10n.apkDetailUnknown;
  final size = facts.sizeBytes;
  final permissions = [
    for (final p in facts.permissions.toList()..sort())
      permissionDetail(p, l10n),
  ];
  return [
    DetailRow(label: l10n.apkDetailPackage, value: facts.packageName),
    DetailRow(
      label: l10n.apkDetailVersion,
      value: facts.versionName ?? unknown,
    ),
    DetailRow(
      label: l10n.apkDetailTarget,
      value: facts.targetSdk?.toString() ?? unknown,
    ),
    DetailRow(
      label: l10n.apkDetailSize,
      value: size == null ? unknown : l10n.apkSizeMb(apkMegabytes(size)),
    ),
    DetailRow(
      label: l10n.apkDetailCertificate,
      value: facts.certificateSha256 ?? unknown,
    ),
    DetailRow(
      label: l10n.apkDetailPermissions,
      value: permissions.isEmpty ? l10n.apkDetailNone : permissions.join('\n'),
    ),
  ];
}
