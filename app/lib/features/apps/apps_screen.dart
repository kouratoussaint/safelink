import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/core/icons/safe_icons.dart';
import 'package:safelink/core/illustrations/illustration.dart';
import 'package:safelink/core/motion/appear.dart';
import 'package:safelink/core/theme/safelink_colors.dart';
import 'package:safelink/core/widgets/action_sheet.dart';
import 'package:safelink/core/widgets/surfaces.dart';
import 'package:safelink/core/widgets/top_toast.dart';
import 'package:safelink/features/ai/ai_advice_card.dart';
import 'package:safelink/features/ai/ai_app_subject.dart';
import 'package:safelink/features/apk/apk_screen.dart' show apkMegabytes;
import 'package:safelink/features/apps/apps_history_views.dart';
import 'package:safelink/features/apps/apps_scan.dart';
import 'package:safelink/features/history/history_controller.dart';
import 'package:safelink/features/results/permissions_view.dart';
import 'package:safelink/features/results/pictograms.dart';
import 'package:safelink/features/results/reason_tiles.dart';
import 'package:safelink/features/results/result_widgets.dart';
import 'package:safelink/features/results/verdict_hero.dart';
import 'package:safelink/features/results/verdict_presentation.dart';
import 'package:safelink/l10n/generated/app_localizations.dart';
import 'package:safelink_engine/safelink_engine.dart';

/// « Mes applis » : explication, vérification des applis installées, puis
/// rapport (les plus graves d'abord) et fiche de chaque appli. Rien n'est
/// envoyé ; si l'historique est activé, le rapport y est gardé et rouvert
/// ici, avec les changements depuis la vérification précédente.
class AppsScreen extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final scan = ref.watch(appsScanProvider);
    // Sans vérification dans cette session : le dernier rapport gardé.
    final storedScan = scan == null ? ref.watch(storedAppsScanProvider) : null;
    final stored = storedScan?.value;
    final historyOn = ref.watch(historyChoiceProvider) == HistoryChoice.enabled;
    void start() => ref.read(appsScanProvider.notifier).scan();
    Future<void> keep() async {
      await ref.read(historyChoiceProvider.notifier).select(enabled: true);
      await ref.read(appsScanProvider.notifier).keep();
    }

    Widget report(AppsScan value) => _AppsReportView(
      scan: value,
      onScanAgain: start,
      onKeep: historyOn || value.saved ? null : keep,
    );
    return Scaffold(
      appBar: AppBar(title: Text(l10n.appsTitle)),
      body: SafeArea(
        child: switch (scan) {
          null when stored != null => report(stored),
          // Dernier rapport en cours de lecture : pas d'écran d'accueil qui
          // laisserait croire qu'un appui n'a rien fait.
          null when storedScan is AsyncLoading => _AppsRunning(
            label: l10n.appsOpeningReport,
          ),
          null => _AppsIntro(onScan: start),
          AsyncData(:final value) => report(value),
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
  const new({required this.scan, required this.onScanAgain, this.onKeep});

  final AppsScan scan;
  final VoidCallback onScanAgain;

  /// Active l'historique et y garde le rapport ; `null` s'il est déjà
  /// gardé ou que l'historique est activé.
  final Future<void> Function()? onKeep;

  @override
  State<_AppsReportView> createState() => _AppsReportViewState();
}

class _AppsReportViewState extends State<_AppsReportView> {
  bool _showAll = false;
  final _search = TextEditingController();
  final _scroll = ScrollController();
  final GlobalKey _heroKey = GlobalKey();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// Nouvelle recherche : si la liste a défilé plus bas que le résumé, elle
  /// remonte pour que les applis trouvées commencent juste sous le champ.
  void _onQuery(String query) {
    setState(() => _query = query);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final hero = _heroKey.currentContext?.size?.height;
      if (hero == null || !_scroll.hasClients) return;
      final top = hero + 8;
      if (_scroll.offset > top) _scroll.jumpTo(top);
    });
  }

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
    // Recherche : toutes les applis, les plus graves d'abord ; `null` sans
    // recherche.
    final searched = appsMatching(report.results, _query);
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

    final searchField = TextField(
      controller: _search,
      autocorrect: false,
      enableSuggestions: false,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        labelText: l10n.appsSearchLabel,
        hintText: l10n.appsSearchHint,
        prefixIcon: const Icon(SafeIcons.search),
        border: const OutlineInputBorder(),
        suffixIcon: _query.isEmpty
            ? null
            : IconButton(
                tooltip: l10n.appsSearchClear,
                icon: const Icon(SafeIcons.close),
                onPressed: () {
                  _search.clear();
                  _onQuery('');
                },
              ),
      ),
      onChanged: _onQuery,
    );

    // Le résumé défile ; la recherche reste en haut de l'écran pendant
    // qu'on parcourt les applis (demande du porteur, 04/12/2026).
    final hero = Appear(
      key: _heroKey,
      child: SoftCard(
        color: VerdictPresentation.softColorOf(context, level),
        radius: 16,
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
    );
    final scan = widget.scan;
    final changes = scan.changes;
    final rest = <Widget>[
      if (scan.restored) ...[
        const SizedBox(height: 4),
        Text(
          l10n.appsRestored,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: colors.textSecondary,
          ),
        ),
      ],
      if (changes != null && searched == null) ...[
        const SizedBox(height: 14),
        AppsChangesCard(
          changes: changes,
          onOpen: (package) {
            final result = report.results
                .where((r) => r.facts.packageName == package)
                .firstOrNull;
            if (result != null) _showAppDetail(context, result, scan.icons);
          },
        ),
      ],
      if (searched case final found?) ...[
        const SizedBox(height: 18),
        if (found.isEmpty)
          Text(
            l10n.appsSearchNone(_query.trim()),
            style: theme.textTheme.bodyLarge,
          )
        else ...[
          GroupLabel(l10n.appsSearchResults(found.length)),
          GroupedCard(
            children: [
              for (final app in found)
                _AppRow(result: app, icon: widget.scan.icons),
            ],
          ),
        ],
      ] else ...[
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
      if (widget.onKeep case final keep?)
        SoftCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                header: true,
                child: Text(
                  l10n.appsKeepTitle,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(l10n.appsKeepBody, style: theme.textTheme.bodyMedium),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton(
                  onPressed: keep,
                  child: Text(l10n.appsKeepEnable),
                ),
              ),
            ],
          ),
        )
      else if (scan.saved)
        Row(
          children: [
            Icon(SafeIcons.history, color: colors.textSecondary, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                l10n.appsKept,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.textSecondary,
                ),
              ),
            ),
          ],
        ),
      const SizedBox(height: 16),
      (scan.restored ? FilledButton.icon : OutlinedButton.icon)(
        style: (scan.restored
            ? FilledButton.styleFrom(minimumSize: const Size.fromHeight(52))
            : OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52))),
        icon: const Icon(SafeIcons.refresh),
        label: Text(l10n.appsScanAgain),
        onPressed: widget.onScanAgain,
      ),
    ];
    final fieldHeight = 24 + MediaQuery.textScalerOf(context).scale(60);
    return CustomScrollView(
      controller: _scroll,
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          sliver: SliverToBoxAdapter(child: hero),
        ),
        SliverPersistentHeader(
          pinned: true,
          delegate: _PinnedSearch(height: fieldHeight, child: searchField),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          sliver: SliverList.list(children: rest),
        ),
      ],
    );
  }
}

/// Champ de recherche épinglé en haut de la liste, sur le fond de l'écran ;
/// un trait le sépare des applis qui passent dessous.
class _PinnedSearch extends SliverPersistentHeaderDelegate {
  new({required this.height, required this.child});

  final double height;
  final Widget child;

  @override
  double get minExtent => height;

  @override
  double get maxExtent => height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    final theme = Theme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.scaffoldBackgroundColor,
        border: overlapsContent || shrinkOffset > 0
            ? Border(bottom: BorderSide(color: theme.dividerColor))
            : null,
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
        child: Align(alignment: Alignment.topCenter, child: child),
      ),
    );
  }

  @override
  bool shouldRebuild(_PinnedSearch oldDelegate) =>
      oldDelegate.height != height || oldDelegate.child != child;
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

class _AppRow extends ConsumerWidget {
  const new({required this.result, required this.icon});

  final InstalledAppResult result;
  final Map<String, Uint8List> icon;

  /// Appui long : voir la fiche, ouvrir l'appli dans les réglages,
  /// copier la fiche.
  void _actions(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final app = result.facts;
    unawaited(
      showActionSheet(
        context,
        title: app.label ?? app.packageName,
        subtitle: appVerdictLabel(l10n, result.verdict),
        actions: [
          SheetAction(
            icon: SafeIcons.chevronRight,
            label: l10n.longPressOpen,
            onSelected: () => _showAppDetail(context, result, icon),
          ),
          SheetAction(
            icon: SafeIcons.settings,
            label: l10n.appsOpenApp,
            onSelected: () => unawaited(
              ref.read(appsPlatformProvider).openApp(app.packageName),
            ),
          ),
          SheetAction(
            icon: SafeIcons.assignment,
            label: l10n.appsFileCopy,
            onSelected: () {
              unawaited(
                Clipboard.setData(
                  ClipboardData(
                    text: appFileText(app, l10n, brand: result.brand),
                  ),
                ),
              );
              Toaster.of(context)
                  .showSnackBar(SnackBar(content: Text(l10n.appsFileCopied)));
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final app = result.facts;
    final first = result.signals.isEmpty
        ? null
        : signalPictogram(result.signals.first.code, l10n)?.label;
    return CardRow(
      leading: _AppIcon(bytes: icon[app.packageName]),
      title: app.label ?? app.packageName,
      subtitle: [appVerdictLabel(l10n, result.verdict), ?first].join(' · '),
      onTap: () => _showAppDetail(context, result, icon),
      onLongPress: () => _actions(context, ref),
      longPressHint: l10n.longPressHint,
    );
  }
}

/// Ouvre la fiche de [result].
void _showAppDetail(
  BuildContext context,
  InstalledAppResult result,
  Map<String, Uint8List> icons,
) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.85,
      maxChildSize: 0.95,
      builder: (context, controller) => _AppDetail(
        result: result,
        icon: icons[result.facts.packageName],
        controller: controller,
      ),
    ),
  ).ignore();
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
      final messenger = Toaster.of(context);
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
        if (aiSubjectForInstalledApp(result) case final subject?)
          AiSubjectAdviceCard(subject: subject),
        SoftCard(child: PermissionsView(permissions: app.grantedPermissions)),
        const SizedBox(height: 18),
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
        const SizedBox(height: 22),
        SectionTitle(l10n.appsFileTitle),
        // Valeurs copiables par appui long, comme les détails techniques.
        SelectionArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: appFileRows(app, l10n, brand: result.brand),
          ),
        ),
        const SizedBox(height: 4),
        TechnicalDetailsSection(rows: appTechnicalRows(app, l10n)),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          icon: const Icon(SafeIcons.assignment),
          label: Text(l10n.appsFileCopy),
          onPressed: () async {
            final messenger = Toaster.of(context);
            await Clipboard.setData(
              ClipboardData(text: appFileText(app, l10n, brand: result.brand)),
            );
            messenger
              ..hideCurrentSnackBar()
              ..showSnackBar(SnackBar(content: Text(l10n.appsFileCopied)));
          },
        ),
      ],
    );
  }
}

/// Version d'Android correspondant à un niveau d'API ; `null` si inconnu.
String? androidRelease(int api) => switch (api) {
  21 => '5.0',
  22 => '5.1',
  23 => '6',
  24 => '7.0',
  25 => '7.1',
  26 => '8.0',
  27 => '8.1',
  28 => '9',
  29 => '10',
  30 => '11',
  31 => '12',
  32 => '12L',
  33 => '13',
  34 => '14',
  35 => '15',
  36 => '16',
  _ => null,
};

String _android(int? api, AppLocalizations l10n) {
  if (api == null) return l10n.apkDetailUnknown;
  final release = androidRelease(api);
  return release == null
      ? l10n.appsFileApi('$api')
      : l10n.appsFileAndroid('$api', release);
}

/// Fiche de l'appli, toujours visible : identifiant, version, taille,
/// dates et pouvoirs actifs.
List<DetailRow> appFileRows(
  InstalledAppFacts app,
  AppLocalizations l10n, {
  Brand? brand,
}) {
  final signature = brand?.signatureOf(app.packageName, app.certificatesSha256);
  final version = app.versionName;
  final code = app.versionCode;
  final size = app.sizeBytes;
  final installed = app.firstInstalled;
  final updated = app.lastUpdated;
  final powers = [
    if (app.accessibilityEnabled) l10n.appsFilePowerAccessibility,
    if (app.notificationListenerEnabled) l10n.appsFilePowerNotifications,
    if (app.deviceAdminActive) l10n.appsFilePowerAdmin,
  ];
  return [
    DetailRow(label: l10n.appsFilePackage, value: app.packageName),
    DetailRow(
      label: l10n.appsFileVersion,
      value: switch ((version, code)) {
        (final String v, final int c) => l10n.appsFileVersionCode(v, '$c'),
        (final String v, null) => v,
        (null, final int c) => '$c',
        (null, null) => l10n.apkDetailUnknown,
      },
    ),
    if (size != null)
      DetailRow(
        label: l10n.appsFileSize,
        value: l10n.apkSizeMb(apkMegabytes(size)),
      ),
    if (installed != null)
      DetailRow(
        label: l10n.appsFileInstalled,
        value: formatAnalysisDate(installed.toUtc()),
      ),
    if (updated != null &&
        (installed == null ||
            updated.difference(installed).inMinutes.abs() > 1))
      DetailRow(
        label: l10n.appsFileUpdated,
        value: formatAnalysisDate(updated.toUtc()),
      ),
    if (brand != null && signature == SignatureCheck.official)
      DetailRow(
        label: l10n.appsFileSignature,
        value: l10n.appsFileSignatureOfficial(brand.name),
      )
    else if (brand != null && signature == SignatureCheck.different)
      DetailRow(
        label: l10n.appsFileSignature,
        value: l10n.appsFileSignatureDifferent(brand.name),
      ),
    DetailRow(
      label: l10n.appsFilePowers,
      value: powers.isEmpty ? l10n.appsFileNoPower : powers.join('\n'),
    ),
  ];
}

/// Détails techniques, repliés : origine exacte, versions d'Android,
/// certificat de signature, autorisations.
List<DetailRow> appTechnicalRows(InstalledAppFacts app, AppLocalizations l10n) {
  final unknown = l10n.apkDetailUnknown;
  final granted = [
    for (final p in app.grantedPermissions.toList()..sort())
      permissionDetail(p, l10n),
  ];
  final sha = app.certificateSha256;
  return [
    DetailRow(
      label: l10n.appsFileInstaller,
      value: app.installer ?? l10n.appsFileNoInstaller,
    ),
    if (app.initiator case final initiator?)
      DetailRow(
        label: l10n.appsFileInitiator,
        value: switch (app.initiatorLabel) {
          final String label => '$label ($initiator)',
          null => initiator,
        },
      ),
    DetailRow(label: l10n.appsFileTarget, value: _android(app.targetSdk, l10n)),
    DetailRow(label: l10n.appsFileMin, value: _android(app.minSdk, l10n)),
    DetailRow(
      label: l10n.appsFileCertificate,
      value: switch (sha) {
        null => unknown,
        final String s when app.debugCertificate => l10n.appsFileDebugKey(s),
        final String s => s,
      },
    ),
    if (app.certificateSubject case final subject?)
      DetailRow(label: l10n.appsFileSigner, value: subject),
    DetailRow(
      label: l10n.appsFileGranted(granted.length),
      value: granted.isEmpty ? l10n.apkDetailNone : granted.join('\n'),
    ),
    DetailRow(
      label: l10n.appsFileRequested,
      value: '${app.requestedPermissions.length}',
    ),
  ];
}

/// Fiche complète en texte, pour la copier (signalement, support).
String appFileText(
  InstalledAppFacts app,
  AppLocalizations l10n, {
  Brand? brand,
}) => [
  app.label ?? app.packageName,
  for (final row in [
    ...appFileRows(app, l10n, brand: brand),
    ...appTechnicalRows(app, l10n),
  ])
    '${row.label}\u00a0: ${row.value.replaceAll('\n', ', ')}',
].join('\n');

/// Texte sans majuscules ni accents, pour la recherche (« Météo » → « meteo »).
String _folded(String text) {
  const from = 'àâäáãåçéèêëíìîïñóòôöõúùûüýÿœæ';
  const to = 'aaaaaaceeeeiiiinooooouuuuyyoa';
  final buffer = StringBuffer();
  for (final char in text.toLowerCase().split('')) {
    final i = from.indexOf(char);
    buffer.write(i < 0 ? char : to[i]);
  }
  return buffer.toString();
}

/// Applis dont le nom ou l'identifiant contient [query] (sans tenir compte
/// des majuscules ni des accents), dans l'ordre du rapport ; `null` si la
/// recherche est vide.
List<InstalledAppResult>? appsMatching(
  Iterable<InstalledAppResult> results,
  String query,
) {
  final wanted = _folded(query.trim());
  if (wanted.isEmpty) return null;
  return [
    for (final r in results)
      if (_folded(r.facts.label ?? '').contains(wanted) ||
          _folded(r.facts.packageName).contains(wanted))
        r,
  ];
}
