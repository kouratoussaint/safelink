import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/core/icons/safe_icons.dart';
import 'package:safelink/core/illustrations/illustration.dart';
import 'package:safelink/core/motion/appear.dart';
import 'package:safelink/core/theme/safelink_colors.dart';
import 'package:safelink/core/widgets/surfaces.dart';
import 'package:safelink/features/apps/apps_scan.dart';
import 'package:safelink/features/results/pictograms.dart';
import 'package:safelink/features/results/reason_tiles.dart';
import 'package:safelink/features/results/result_widgets.dart';
import 'package:safelink/features/results/verdict_hero.dart';
import 'package:safelink/features/results/verdict_presentation.dart';
import 'package:safelink/l10n/generated/app_localizations.dart';
import 'package:safelink_engine/safelink_engine.dart';

/// « Mes applis » : explication, vérification des applis installées, puis
/// rapport (les plus graves d'abord) et fiche de chaque appli. Rien n'est
/// envoyé ni enregistré.
class AppsScreen extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final scan = ref.watch(appsScanProvider);
    void start() => ref.read(appsScanProvider.notifier).scan();
    return Scaffold(
      appBar: AppBar(title: Text(l10n.appsTitle)),
      body: SafeArea(
        child: switch (scan) {
          null => _AppsIntro(onScan: start),
          AsyncData(:final value) => _AppsReportView(
            scan: value,
            onScanAgain: start,
          ),
          AsyncError() => _AppsMessage(
            title: l10n.appsErrorTitle,
            body: l10n.appsErrorBody,
            action: FilledButton.icon(
              icon: const Icon(SafeIcons.refresh),
              label: Text(l10n.analysisRetry),
              onPressed: start,
            ),
          ),
          _ => _AppsRunning(label: l10n.appsScanning),
        },
      ),
    );
  }
}

class _AppsIntro extends StatelessWidget {
  const new({required this.onScan});

  final VoidCallback onScan;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = SafeLinkColors.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      children: [
        LayoutBuilder(
          builder: (context, constraints) => Center(
            child: Illustration(
              Illustrations.unknown,
              width: constraints.maxWidth.clamp(0, 260).toDouble(),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Semantics(
          header: true,
          child: Text(
            l10n.appsIntroTitle,
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineSmall,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          l10n.appsIntroBody,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyLarge?.copyWith(
            color: colors.textSecondary,
            height: 1.45,
          ),
        ),
        const SizedBox(height: 20),
        FilledButton.icon(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
          icon: const Icon(SafeIcons.verifiedUser),
          label: Text(l10n.appsScanButton),
          onPressed: onScan,
        ),
        const SizedBox(height: 16),
        Text(
          l10n.appsIntroLimit,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: colors.textSecondary,
          ),
        ),
      ],
    );
  }
}

class _AppsRunning extends StatelessWidget {
  const new({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) => Center(
    child: Semantics(
      liveRegion: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CircularProgressIndicator(),
          const SizedBox(height: 16),
          Text(label, style: Theme.of(context).textTheme.titleMedium),
        ],
      ),
    ),
  );
}

class _AppsMessage extends StatelessWidget {
  const new({required this.title, required this.body, required this.action});

  final String title;
  final String body;
  final Widget action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Icon(SafeIcons.error, size: 48, color: theme.colorScheme.error),
        const SizedBox(height: 12),
        Text(
          title,
          textAlign: TextAlign.center,
          style: theme.textTheme.titleLarge,
        ),
        const SizedBox(height: 8),
        Text(body, textAlign: TextAlign.center),
        const SizedBox(height: 20),
        action,
      ],
    );
  }
}

/// Mot du verdict d'une appli.
String appVerdictLabel(AppLocalizations l10n, InstalledAppVerdict verdict) =>
    switch (verdict) {
      InstalledAppVerdict.dangerous => l10n.appsVerdictDangerous,
      InstalledAppVerdict.suspicious => l10n.appsVerdictSuspicious,
      InstalledAppVerdict.toCheck => l10n.appsVerdictToCheck,
      InstalledAppVerdict.nothingFound => l10n.appsVerdictNothing,
    };

/// Origine d'une appli, en mots simples.
String appSourceLabel(AppLocalizations l10n, InstalledAppFacts app) =>
    switch (app.source) {
      InstallSource.playStore => l10n.appsSourcePlay,
      InstallSource.otherStore => l10n.appsSourceStore(app.storeName!),
      InstallSource.outsideStore => switch (app.initiatorLabel) {
        final String via => l10n.appsSourceFileVia(via),
        null => l10n.appsSourceFile,
      },
    };

class _AppsReportView extends StatefulWidget {
  const new({required this.scan, required this.onScanAgain});

  final AppsScan scan;
  final VoidCallback onScanAgain;

  @override
  State<_AppsReportView> createState() => _AppsReportViewState();
}

class _AppsReportViewState extends State<_AppsReportView> {
  bool _showAll = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = SafeLinkColors.of(context);
    final report = widget.scan.report;
    final worst = report.worst;
    final level = worst.level;
    final color = VerdictPresentation.colorOf(context, level);
    final nothing = report.withVerdict(InstalledAppVerdict.nothingFound);
    Widget section(InstalledAppVerdict verdict, String title) {
      final apps = report.withVerdict(verdict);
      if (apps.isEmpty) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(top: 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            GroupLabel('$title (${apps.length})'),
            GroupedCard(
              children: [
                for (final app in apps)
                  _AppRow(result: app, icon: widget.scan.icons),
              ],
            ),
          ],
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        Appear(
          child: SoftCard(
            color: VerdictPresentation.softColorOf(context, level),
            radius: 24,
            padding: const EdgeInsets.fromLTRB(18, 6, 18, 18),
            child: Column(
              children: [
                LayoutBuilder(
                  builder: (context, constraints) => Illustration(
                    VerdictHero.illustrationOf(level),
                    width: constraints.maxWidth.clamp(0, 220).toDouble(),
                  ),
                ),
                const SizedBox(height: 6),
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 7,
                    ),
                    child: Text(
                      VerdictPresentation.heroWord(l10n, level),
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleLarge?.copyWith(
                        color: PictoBadge.onColor(color),
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Semantics(
                  header: true,
                  child: Text(
                    switch (worst) {
                      InstalledAppVerdict.dangerous => l10n.appsHeroDanger,
                      InstalledAppVerdict.suspicious => l10n.appsHeroAttention,
                      InstalledAppVerdict.toCheck => l10n.appsHeroToCheck,
                      InstalledAppVerdict.nothingFound => l10n.appsHeroNothing,
                    },
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                      height: 1.3,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  [
                    l10n.appsCount(report.results.length),
                    l10n.appsCheckedAt(
                      formatAnalysisDate(report.scannedAt.toUtc()),
                    ),
                  ].join(' · '),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
        section(InstalledAppVerdict.dangerous, l10n.appsSectionDangerous),
        section(InstalledAppVerdict.suspicious, l10n.appsSectionSuspicious),
        section(InstalledAppVerdict.toCheck, l10n.appsSectionToCheck),
        if (nothing.isNotEmpty) ...[
          const SizedBox(height: 18),
          GroupLabel('${l10n.appsSectionNothing} (${nothing.length})'),
          if (_showAll)
            GroupedCard(
              children: [
                for (final app in nothing)
                  _AppRow(result: app, icon: widget.scan.icons),
              ],
            ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              icon: Icon(
                _showAll ? SafeIcons.expandMore : SafeIcons.chevronRight,
              ),
              label: Text(
                _showAll ? l10n.appsHideAll : l10n.appsShowAll(nothing.length),
              ),
              onPressed: () => setState(() => _showAll = !_showAll),
            ),
          ),
        ],
        const SizedBox(height: 14),
        if (report.systemAppsSkipped > 0)
          Text(
            l10n.appsSystemSkipped(report.systemAppsSkipped),
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colors.textSecondary,
            ),
          ),
        const SizedBox(height: 8),
        Text(
          l10n.appsIntroLimit,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: colors.textSecondary,
          ),
        ),
        const SizedBox(height: 16),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(52),
          ),
          icon: const Icon(SafeIcons.refresh),
          label: Text(l10n.appsScanAgain),
          onPressed: widget.onScanAgain,
        ),
      ],
    );
  }
}

class _AppIcon extends StatelessWidget {
  const new({required this.bytes, this.size = 40});

  final Uint8List? bytes;
  final double size;

  @override
  Widget build(BuildContext context) {
    final bytes = this.bytes;
    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(size * 0.25),
        child: bytes == null || bytes.isEmpty
            ? Container(
                width: size,
                height: size,
                color: SafeLinkColors.of(context).neutralSoft,
                child: Icon(SafeIcons.android, size: size * 0.6),
              )
            : Image.memory(
                bytes,
                width: size,
                height: size,
                gaplessPlayback: true,
              ),
      ),
    );
  }
}

class _AppRow extends StatelessWidget {
  const new({required this.result, required this.icon});

  final InstalledAppResult result;
  final Map<String, Uint8List> icon;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final app = result.facts;
    final first = result.signals.isEmpty
        ? null
        : signalPictogram(result.signals.first.code, l10n)?.label;
    return CardRow(
      leading: _AppIcon(bytes: icon[app.packageName]),
      title: app.label ?? app.packageName,
      subtitle: [appVerdictLabel(l10n, result.verdict), ?first].join(' · '),
      onTap: () => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (context) => DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.85,
          maxChildSize: 0.95,
          builder: (context, controller) => _AppDetail(
            result: result,
            icon: icon[app.packageName],
            controller: controller,
          ),
        ),
      ),
    );
  }
}

class _AppDetail extends ConsumerWidget {
  const new({required this.result, required this.icon, this.controller});

  final InstalledAppResult result;
  final Uint8List? icon;
  final ScrollController? controller;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = SafeLinkColors.of(context);
    final app = result.facts;
    final level = result.verdict.level;
    final color = VerdictPresentation.colorOf(context, level);
    final codes = {for (final s in result.signals) s.code};
    final platform = ref.read(appsPlatformProvider);
    Future<void> open(Future<bool> Function() action) async {
      final messenger = ScaffoldMessenger.of(context);
      if (!await action()) {
        messenger.showSnackBar(SnackBar(content: Text(l10n.appsOpenFailed)));
      }
    }

    final installed = app.firstInstalled;
    return ListView(
      controller: controller,
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      children: [
        Row(
          children: [
            _AppIcon(bytes: icon, size: 56),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    header: true,
                    child: Text(
                      app.label ?? app.packageName,
                      style: theme.textTheme.titleLarge,
                    ),
                  ),
                  if (app.versionName case final version?)
                    Text(
                      l10n.apkVersion(version),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Align(
          alignment: Alignment.centerLeft,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              child: Text(
                appVerdictLabel(l10n, result.verdict),
                style: theme.textTheme.titleMedium?.copyWith(
                  color: PictoBadge.onColor(color),
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text(appSourceLabel(l10n, app), style: theme.textTheme.bodyLarge),
        if (installed != null)
          Text(
            l10n.appsInstalledOn(formatDay(installed.toUtc())),
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colors.textSecondary,
            ),
          ),
        const SizedBox(height: 18),
        SectionTitle(l10n.appsWhy),
        if (result.signals.isEmpty)
          Text(l10n.appsNoReason, style: theme.textTheme.bodyLarge)
        else
          for (final signal in result.signals)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  PictoBadge(
                    icon:
                        signalPictogram(signal.code, l10n)?.icon ??
                        SafeIcons.info,
                    color: VerdictPresentation.colorOf(
                      context,
                      VerdictPresentation.levelOfSeverity(signal.severity),
                    ),
                    size: 40,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (signalPictogram(signal.code, l10n)?.label
                            case final label?)
                          Text(label, style: theme.textTheme.titleSmall),
                        Text(signal.reason, style: theme.textTheme.bodyMedium),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        const SizedBox(height: 10),
        SectionTitle(l10n.appsWhatToDo),
        if (codes.contains(InstalledAppSignalCodes.accessibilityOn)) ...[
          OutlinedButton.icon(
            icon: const Icon(SafeIcons.accessibility),
            label: Text(l10n.appsOpenAccessibility),
            onPressed: () => open(platform.openAccessibility),
          ),
          const SizedBox(height: 10),
        ],
        if (codes.contains(InstalledAppSignalCodes.deviceAdminOn)) ...[
          OutlinedButton.icon(
            icon: const Icon(SafeIcons.adminPanel),
            label: Text(l10n.appsOpenSecurity),
            onPressed: () => open(platform.openSecurity),
          ),
          const SizedBox(height: 6),
          Text(l10n.appsAdminHint, style: theme.textTheme.bodyMedium),
          const SizedBox(height: 10),
        ],
        FilledButton.icon(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          icon: const Icon(SafeIcons.settings),
          label: Text(l10n.appsOpenApp),
          onPressed: () => open(() => platform.openApp(app.packageName)),
        ),
        const SizedBox(height: 12),
        if (result.verdict == InstalledAppVerdict.dangerous)
          Text(l10n.appsAfterDanger, style: theme.textTheme.bodyLarge)
        else if (result.verdict != InstalledAppVerdict.nothingFound)
          Text(l10n.appsKeepIfSure, style: theme.textTheme.bodyLarge),
      ],
    );
  }
}
