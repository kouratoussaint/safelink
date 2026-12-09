import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/app/routes.dart';
import 'package:safelink/core/icons/safe_icons.dart';
import 'package:safelink/core/illustrations/illustration.dart';
import 'package:safelink/core/theme/safelink_colors.dart';
import 'package:safelink/core/widgets/action_sheet.dart';
import 'package:safelink/core/widgets/surfaces.dart';
import 'package:safelink/core/widgets/top_toast.dart';
import 'package:safelink/features/analysis/analysis_service.dart';
import 'package:safelink/features/history/history_controller.dart';
import 'package:safelink/features/history/history_dialogs.dart';
import 'package:safelink/features/history/history_entry.dart';
import 'package:safelink/features/history/history_presentation.dart';
import 'package:safelink/features/history/monthly_stats_card.dart';
import 'package:safelink/features/results/reason_tiles.dart';
import 'package:safelink/features/results/share_card.dart';
import 'package:safelink/features/results/verdict_presentation.dart';
import 'package:safelink/l10n/generated/app_localizations.dart';
import 'package:safelink_engine/safelink_engine.dart';

/// Historique local des vérifications, filtrable par nature, niveau, période
/// et domaine.
class HistoryScreen extends ConsumerStatefulWidget {
  const new({super.key});

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  HistoryFilter _filter = const HistoryFilter();
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  final GlobalKey _filterKey = GlobalKey();

  /// Chiffre du bilan touché : la liste du mois, limitée aux arnaques ou
  /// aux vérifications à surveiller, juste sous les filtres.
  void _showFigure(MonthFigure figure) {
    _search.clear();
    setState(
      () => _filter = HistoryFilter(
        period: HistoryPeriod.thisMonth,
        levels: switch (figure) {
          MonthFigure.checks => const {},
          MonthFigure.scams => const {RiskLevel.danger},
          MonthFigure.watch => const {RiskLevel.attention},
        },
      ),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _filterKey.currentContext;
      if (target == null || !target.mounted) return;
      Scrollable.ensureVisible(
        target,
        duration: const Duration(milliseconds: 300),
      );
    });
  }

  void _resetFilters() {
    _search.clear();
    setState(() => _filter = const HistoryFilter());
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final choice = ref.watch(historyChoiceProvider);
    final history = ref.watch(historyProvider);
    final entries = history.value ?? const <HistoryEntry>[];
    return Scaffold(
      appBar: TabAppBar(
        title: l10n.historyTitle,
        actions: [
          if (entries.isNotEmpty)
            IconButton(
              icon: const Icon(SafeIcons.deleteSweep),
              tooltip: l10n.historyClearAll,
              onPressed: () => confirmClearHistory(context, ref),
            ),
        ],
      ),
      body: SafeArea(
        child: switch (history) {
          AsyncError() when !history.hasValue => _Centered(
            icon: SafeIcons.error,
            title: l10n.historyLoadError,
            action: FilledButton(
              onPressed: () => ref.invalidate(historyProvider),
              child: Text(l10n.historyRetry),
            ),
          ),
          AsyncLoading() when !history.hasValue => const Center(
            child: CircularProgressIndicator(),
          ),
          _ when entries.isEmpty => _EmptyState(choice: choice),
          _ => _buildList(context, entries, choice),
        },
      ),
    );
  }

  Widget _buildList(
    BuildContext context,
    List<HistoryEntry> entries,
    HistoryChoice choice,
  ) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final now = DateTime.now();
    final shown = _filter.apply(entries, now);
    final rows = <Widget>[
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        child: MonthlyStatsCard(onFigureTap: _showFigure),
      ),
      if (choice != HistoryChoice.enabled)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: _ChoiceCard(choice: choice),
        ),
      _FilterBar(
        key: _filterKey,
        filter: _filter,
        search: _search,
        onChanged: (update) => setState(() => _filter = update(_filter)),
      ),
    ];
    if (shown.isEmpty) {
      rows.add(
        Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              Text(l10n.historyNoMatch, textAlign: TextAlign.center),
              const SizedBox(height: 8),
              TextButton(
                onPressed: _resetFilters,
                child: Text(l10n.historyClearFilters),
              ),
            ],
          ),
        ),
      );
    }
    // Une carte par jour, chaque vérification sur une ligne.
    final days = <(String, List<HistoryEntry>)>[];
    for (final entry in shown) {
      final entryDay = historyDay(entry.analyzedAt, now, l10n);
      if (days.isEmpty || days.last.$1 != entryDay) {
        days.add((entryDay, [entry]));
      } else {
        days.last.$2.add(entry);
      }
    }
    for (final (day, dayEntries) in days) {
      rows.add(
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              GroupLabel(day),
              GroupedCard(
                children: [for (final entry in dayEntries) _EntryTile(entry)],
              ),
            ],
          ),
        ),
      );
    }
    rows.add(
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        child: Text(
          l10n.historyFooter(entries.length),
          style: theme.textTheme.bodyMedium?.copyWith(
            color: SafeLinkColors.of(context).textSecondary,
          ),
        ),
      ),
    );
    return ListView.builder(
      itemCount: rows.length,
      itemBuilder: (context, index) => rows[index],
    );
  }
}

class _FilterBar extends StatelessWidget {
  const new({
    required this.filter,
    super.key,
    required this.search,
    required this.onChanged,
  });

  final HistoryFilter filter;
  final TextEditingController search;

  /// Applique une modification au filtre courant.
  final void Function(HistoryFilter Function(HistoryFilter) update) onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final active =
        filter.levels.length + (filter.period == HistoryPeriod.all ? 0 : 1);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            label: l10n.historyFilterKindLabel,
            container: true,
            child: SegmentedButton<HistoryKind?>(
              segments: [
                ButtonSegment(
                  value: null,
                  label: _SegmentLabel(l10n.historyFilterAll),
                ),
                ButtonSegment(
                  value: HistoryKind.link,
                  label: _SegmentLabel(l10n.historyFilterLinks),
                ),
                ButtonSegment(
                  value: HistoryKind.message,
                  label: _SegmentLabel(l10n.historyFilterMessages),
                ),
                ButtonSegment(
                  value: HistoryKind.apps,
                  label: _SegmentLabel(l10n.historyFilterApps),
                ),
              ],
              selected: {filter.kind},
              showSelectedIcon: false,
              // Quatre choix sur une ligne, même sur un petit écran.
              style: const ButtonStyle(
                padding: WidgetStatePropertyAll(
                  EdgeInsets.symmetric(horizontal: 4),
                ),
              ),
              onSelectionChanged: (selection) => onChanged(
                (filter) => filter.copyWith(kind: () => selection.single),
              ),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: search,
            keyboardType: TextInputType.url,
            autocorrect: false,
            enableSuggestions: false,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              labelText: l10n.historySearchLabel,
              prefixIcon: const Icon(SafeIcons.search),
              border: const OutlineInputBorder(),
            ),
            onChanged: (query) =>
                onChanged((filter) => filter.copyWith(query: query)),
          ),
          Theme(
            // Pas de traits au-dessus et au-dessous du volet.
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              // Ouvert dès qu'un filtre est posé (chiffre du bilan touché).
              key: ValueKey(active > 0),
              initiallyExpanded: active > 0,
              tilePadding: EdgeInsets.zero,
              childrenPadding: const EdgeInsets.only(bottom: 8),
              expandedCrossAxisAlignment: CrossAxisAlignment.start,
              leading: const ExcludeSemantics(child: Icon(SafeIcons.tune)),
              title: Text(l10n.historyMoreFilters),
              subtitle: Text(l10n.historyActiveFilters(active)),
              children: [
                Wrap(
                  spacing: 8,
                  children: [
                    for (final level in RiskLevel.values.reversed)
                      FilterChip(
                        avatar: Icon(
                          VerdictPresentation.iconOf(level),
                          color: VerdictPresentation.colorOf(context, level),
                        ),
                        label: Text(
                          VerdictPresentation.levelLabel(l10n, level),
                        ),
                        selected: filter.levels.contains(level),
                        showCheckmark: false,
                        onSelected: (selected) => onChanged(
                          (filter) => filter.copyWith(
                            levels: selected
                                ? {...filter.levels, level}
                                : ({...filter.levels}..remove(level)),
                          ),
                        ),
                      ),
                  ],
                ),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final period in HistoryPeriod.values)
                      ChoiceChip(
                        label: Text(period.label(l10n)),
                        selected: filter.period == period,
                        showCheckmark: false,
                        onSelected: (_) => onChanged(
                          (filter) => filter.copyWith(period: period),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Libellé d'un choix de nature, sur une seule ligne (réduit si besoin).
class _SegmentLabel extends StatelessWidget {
  const new(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Text(text, maxLines: 1, softWrap: false),
  );
}

class _EntryTile extends ConsumerWidget {
  const new(this.entry);

  final HistoryEntry entry;

  /// Appui long : ouvrir, analyser à nouveau, partager, copier, supprimer.
  void _actions(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final presentation = historyVerdict(entry, l10n);
    final title = historyTitle(entry, l10n);
    final content = entry.content;
    final kind = switch (entry.kind) {
      HistoryKind.link => AnalysisKind.link,
      HistoryKind.message => AnalysisKind.message,
      _ => null,
    };
    unawaited(
      showActionSheet(
        context,
        title: title,
        subtitle: '${presentation.label} · ${historyTime(entry.analyzedAt)}',
        actions: [
          SheetAction(
            icon: SafeIcons.chevronRight,
            label: l10n.longPressOpen,
            onSelected: () => context.go(AppRoutes.historyEntry(entry.id)),
          ),
          if (content != null && kind != null)
            SheetAction(
              icon: SafeIcons.search,
              label: l10n.historyReanalyze,
              onSelected: () => context.go(
                AppRoutes.analysis,
                extra: AnalysisRequest(kind, content),
              ),
            ),
          SheetAction(
            icon: SafeIcons.share,
            label: l10n.longPressShareResult,
            onSelected: () => ref
                .read(outgoingShareProvider)
                .shareText(
                  l10n.historyShareText(
                    presentation.label,
                    neutralShareText(content ?? title),
                  ),
                  l10n.longPressShareResult,
                ),
          ),
          if (content != null)
            SheetAction(
              icon: SafeIcons.copy,
              label: kind == AnalysisKind.link
                  ? l10n.longPressCopyLink
                  : l10n.longPressCopyText,
              onSelected: () {
                unawaited(Clipboard.setData(ClipboardData(text: content)));
                Toaster.of(
                  context,
                ).showSnackBar(SnackBar(content: Text(l10n.longPressCopied)));
              },
            ),
          SheetAction(
            icon: SafeIcons.delete,
            label: l10n.historyDelete,
            destructive: true,
            onSelected: () =>
                unawaited(confirmDeleteEntry(context, ref, entry.id)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final presentation = historyVerdict(entry, l10n);
    final color = VerdictPresentation.colorOf(context, entry.level);
    return CardRow(
      key: ValueKey('history-${entry.id}'),
      leading: PictoBadge(
        icon: VerdictPresentation.iconOf(entry.level),
        color: color,
        filled: true,
        round: true,
        size: 40,
      ),
      title: historyTitle(entry, l10n),
      subtitle: '${presentation.label} · ${historyTime(entry.analyzedAt)}',
      onTap: () => context.go(AppRoutes.historyEntry(entry.id)),
      onLongPress: () => _actions(context, ref),
      longPressHint: l10n.longPressHint,
    );
  }
}

/// Proposition d'activer l'historique, ou rappel qu'il est désactivé.
class _ChoiceCard extends ConsumerWidget {
  const new({required this.choice});

  final HistoryChoice choice;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final undecided = choice == HistoryChoice.undecided;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              header: true,
              child: Text(
                undecided ? l10n.historyOfferTitle : l10n.historyDisabledTitle,
                style: theme.textTheme.titleMedium,
              ),
            ),
            const SizedBox(height: 8),
            Text(undecided ? l10n.historyOfferBody : l10n.historyDisabledBody),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.end,
              children: [
                if (undecided)
                  TextButton(
                    onPressed: () => ref
                        .read(historyChoiceProvider.notifier)
                        .select(enabled: false),
                    child: Text(l10n.historyDecline),
                  ),
                FilledButton(
                  onPressed: () => ref
                      .read(historyChoiceProvider.notifier)
                      .select(enabled: true),
                  child: Text(l10n.historyEnable),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const new({required this.choice});

  final HistoryChoice choice;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (choice != HistoryChoice.enabled) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const MonthlyStatsCard(),
          LayoutBuilder(
            builder: (context, constraints) => Center(
              child: Illustration(
                Illustrations.privacy,
                width: constraints.maxWidth.clamp(0, 260).toDouble(),
              ),
            ),
          ),
          const SizedBox(height: 8),
          _ChoiceCard(choice: choice),
        ],
      );
    }
    return _Centered(
      icon: SafeIcons.history,
      illustration: Illustrations.privacy,
      title: l10n.historyEmptyTitle,
      body: l10n.historyEmptyBody,
    );
  }
}

class _Centered extends StatelessWidget {
  const new({
    required this.icon,
    required this.title,
    this.illustration,
    this.body,
    this.action,
  });

  final IconData icon;

  /// Remplace l'icône quand il y en a une.
  final Illustrations? illustration;
  final String title;
  final String? body;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (illustration case final art?)
              Illustration(art, width: 240)
            else
              ExcludeSemantics(
                child: Icon(
                  icon,
                  size: 56,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            const SizedBox(height: 16),
            Text(
              title,
              style: theme.textTheme.titleLarge,
              textAlign: TextAlign.center,
            ),
            if (body != null) ...[
              const SizedBox(height: 8),
              Text(
                body!,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: SafeLinkColors.of(context).textSecondary,
                ),
                textAlign: TextAlign.center,
              ),
            ],
            if (action != null) ...[const SizedBox(height: 16), action!],
          ],
        ),
      ),
    );
  }
}
