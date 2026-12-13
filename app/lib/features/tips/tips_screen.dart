import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/app/routes.dart';
import 'package:safelink/core/icons/safe_icons.dart';
import 'package:safelink/core/illustrations/illustration.dart';
import 'package:safelink/core/motion/appear.dart';
import 'package:safelink/core/theme/app_theme.dart';
import 'package:safelink/core/theme/safelink_colors.dart';
import 'package:safelink/core/widgets/action_sheet.dart';
import 'package:safelink/core/widgets/surfaces.dart';
import 'package:safelink/features/community/content_image_view.dart';
import 'package:safelink/features/community/remote_catalog.dart';
import 'package:safelink/features/results/listen_button.dart';
import 'package:safelink/features/results/reason_tiles.dart';
import 'package:safelink/features/results/verdict_presentation.dart';
import 'package:safelink/features/share/invite.dart';
import 'package:safelink/features/tips/official_numbers_block.dart';
import 'package:safelink/features/tips/tip_share.dart';
import 'package:safelink/features/tips/tip_sheets.dart';
import 'package:safelink/l10n/generated/app_localizations.dart';

/// Fiches de l'appli, puis celles de l'équipe (sans doublon
/// d'identifiant).
List<TipSheet> allTipSheets(AppLocalizations l10n, WidgetRef ref) {
  final own = tipSheets(l10n);
  final ids = {for (final s in own) s.id};
  return [
    ...own,
    for (final s in ref.watch(teamTipsProvider))
      if (!ids.contains(s.id)) s,
  ];
}

/// Conseils : fiches de prévention en grandes vignettes, la fiche
/// d'urgence « Déjà piégé ? » en tête, puis celles ajoutées par l'équipe
/// depuis la console (étape 4c).
class TipsScreen extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final sheets = allTipSheets(l10n, ref);
    final urgent = sheets.first;
    final others = sheets.skip(1).toList();
    return Scaffold(
      appBar: TabAppBar(title: l10n.tipsTitle),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                l10n.tipsIntro,
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: SafeLinkColors.of(context).textSecondary,
                ),
              ),
            ),
            const SizedBox(height: 16),
            const SizedBox(height: 16),
            Appear(child: _UrgentTile(sheet: urgent)),
            const SizedBox(height: 12),
            TileGrid(
              children: [
                for (final (i, sheet) in others.indexed)
                  Appear(
                    index: i + 1,
                    child: _SheetTile(sheet: sheet),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            const InviteCard(),
          ],
        ),
      ),
    );
  }
}

/// Vignette d'une fiche : pictogramme et titre.
class _SheetTile extends StatelessWidget {
  const new({required this.sheet});

  final TipSheet sheet;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      button: true,
      onTapHint: AppLocalizations.of(context).tipOpen,
      onLongPressHint: AppLocalizations.of(context).longPressHint,
      child: SoftCard(
        radius: 14,
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 14),
        onTap: () => context.goBelow(sheet.id),
        onLongPress: () => showTipActions(context, sheet),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (sheet.imagePath case final path?)
              ContentImage(path: path, alt: sheet.imageAlt, radius: 8)
            else
              Illustration(sheet.illustration, width: 72),
            const SizedBox(height: 8),
            Text(
              sheet.title,
              style: theme.textTheme.titleSmall?.copyWith(
                fontSize: 15,
                height: 1.25,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Fiche d'urgence, en large et en rouge.
class _UrgentTile extends StatelessWidget {
  const new({required this.sheet});

  final TipSheet sheet;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // Rouge plein, texte blanc : la fiche d'urgence se voit d'abord. En
    // sombre, un rouge profond garde le texte blanc lisible.
    final background = theme.brightness == Brightness.dark
        ? const Color(0xFF8B1A1A)
        : SafeLinkColors.of(context).danger;
    const onColor = Colors.white;
    return Semantics(
      button: true,
      onTapHint: AppLocalizations.of(context).tipOpen,
      onLongPressHint: AppLocalizations.of(context).longPressHint,
      child: SoftCard(
        color: background,
        radius: 14,
        padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
        onTap: () => context.goBelow(sheet.id),
        onLongPress: () => showTipActions(context, sheet),
        child: Row(
          children: [
            Container(
              width: 60,
              height: 60,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white,
              ),
              alignment: Alignment.center,
              child: Illustration(sheet.illustration, width: 54),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    sheet.title,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontFamily: AppTheme.headingFont,
                      fontWeight: FontWeight.w800,
                      fontSize: 17,
                      color: onColor,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    sheet.trap,
                    style: theme.textTheme.bodyMedium?.copyWith(color: onColor),
                  ),
                ],
              ),
            ),
            const ExcludeSemantics(
              child: Icon(SafeIcons.chevronRight, color: onColor),
            ),
          ],
        ),
      ),
    );
  }
}

/// Blocs d'une fiche de conseil (sans les boutons du bas), repris dans
/// l'aperçu de la console.
List<Widget> tipSheetBlocks(
  BuildContext context,
  TipSheet sheet, {
  bool listen = true,
}) {
  final l10n = AppLocalizations.of(context);
  final theme = Theme.of(context);
  final color = VerdictPresentation.colorOf(context, sheet.level);
  final danger = SafeLinkColors.of(context).danger;
  return <Widget>[
    Column(
      children: [
        if (sheet.imagePath case final path?)
          ContentImage(path: path, alt: sheet.imageAlt)
        else
          Illustration(sheet.illustration, width: 128),
        const SizedBox(height: 12),
        Semantics(
          header: true,
          child: Text(
            sheet.title,
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        if (listen) const SizedBox(height: 12),
        if (listen) ListenButton(text: sheet.speech(l10n)),
      ],
    ),
    _Block(
      title: l10n.tipTrap,
      color: color,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            PictoBadge(icon: SafeIcons.warning, color: color),
            const SizedBox(width: 12),
            Expanded(child: Text(sheet.trap, style: theme.textTheme.bodyLarge)),
          ],
        ),
      ],
    ),
    if (sheet.steps.isNotEmpty)
      _Block(
        title: l10n.tipHowItGoes,
        color: color,
        children: [
          for (final (i, step) in sheet.steps.indexed)
            _Step(number: i + 1, text: step),
        ],
      ),
    if (sheet.example case final example?)
      _Block(
        title: l10n.tipExample,
        color: color,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: SafeLinkColors.of(context).neutralSoft,
              borderRadius: const BorderRadius.only(
                topRight: Radius.circular(12),
                bottomLeft: Radius.circular(12),
                bottomRight: Radius.circular(12),
                topLeft: Radius.circular(4),
              ),
            ),
            child: Text(example, style: theme.textTheme.bodyLarge),
          ),
          const SizedBox(height: 8),
          Text(
            l10n.tipExampleNote,
            style: theme.textTheme.bodySmall?.copyWith(
              color: SafeLinkColors.of(context).textSecondary,
            ),
          ),
          const SizedBox(height: 8),
        ],
      ),
    _Block(
      title: sheet.signsTitle ?? l10n.tipSigns,
      color: color,
      children: [for (final line in sheet.signs) _Line(line, color: color)],
    ),
    // Fiche d'urgence : les numéros officiels, pour appeler soi-même,
    // juste après les gestes à faire tout de suite.
    if (sheet.id == 'victime') const OfficialNumbersBlock(),
    _Block(
      title: sheet.actionsTitle ?? l10n.tipActions,
      color: theme.colorScheme.primary,
      children: [
        for (final line in sheet.actions)
          _Line(line, color: line.forbid ? danger : theme.colorScheme.primary),
      ],
    ),
  ];
}

/// Contenu d'une fiche de conseil tel que le voient les utilisateurs.
class TipSheetView extends StatelessWidget {
  const new({required this.sheet, this.listen = true, super.key});

  final TipSheet sheet;

  /// Montre « Écouter » (pas dans l'aperçu de la console).
  final bool listen;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 16,
    children: tipSheetBlocks(context, sheet, listen: listen),
  );
}

/// Fiche de prévention : le piège, les signes, que faire, et « Écouter ».
class TipDetailScreen extends ConsumerWidget {
  const new({required this.id, super.key});

  /// Identifiant de la fiche.
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final sheet = allTipSheets(l10n, ref).where((s) => s.id == id).firstOrNull;
    if (sheet == null) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.tipsTitle)),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(l10n.tipNotFound, style: theme.textTheme.titleMedium),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: context.goUp,
                  child: Text(l10n.tipBackToTips),
                ),
              ],
            ),
          ),
        ),
      );
    }
    final children = <Widget>[
      ...tipSheetBlocks(context, sheet),
      FilledButton.icon(
        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
        icon: const Icon(SafeIcons.shield),
        label: Text(l10n.tipCheckNow),
        onPressed: () => context.go(AppRoutes.home),
      ),
      OutlinedButton.icon(
        style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
        icon: const Icon(SafeIcons.share),
        label: Text(l10n.tipShareTitle),
        onPressed: () => showTipShareSheet(context, sheet),
      ),
    ];
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.tipsTitle),
        actions: [
          // Partager le conseil en image, en haut (choix du porteur).
          TextButton.icon(
            icon: const Icon(SafeIcons.share),
            label: Text(l10n.tipShare),
            onPressed: () => showTipShareSheet(context, sheet),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            for (final (i, child) in children.indexed)
              Padding(
                padding: EdgeInsets.only(top: i == 0 ? 0 : 16),
                child: Appear(index: i, child: child),
              ),
          ],
        ),
      ),
    );
  }
}

class _Block extends StatelessWidget {
  const new({required this.title, required this.color, required this.children});

  final String title;
  final Color color;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              header: true,
              child: Text(title, style: theme.textTheme.titleMedium),
            ),
            const SizedBox(height: 12),
            ...children,
          ],
        ),
      ),
    );
  }
}

/// Étape numérotée de « Comment ça se passe ».
class _Step extends StatelessWidget {
  const new({required this.number, required this.text});

  final int number;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 28,
            height: 28,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: theme.colorScheme.onSurface,
              shape: BoxShape.circle,
            ),
            child: Text(
              '$number',
              style: theme.textTheme.labelLarge?.copyWith(
                color: theme.colorScheme.surface,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(child: Text(text, style: theme.textTheme.bodyLarge)),
        ],
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const new(this.line, {required this.color});

  final TipLine line;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          PictoBadge(icon: line.icon, color: color, forbid: line.forbid),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              line.text,
              style: Theme.of(context).textTheme.bodyLarge,
            ),
          ),
        ],
      ),
    );
  }
}

/// Appui long sur un conseil : l'ouvrir ou le partager en image.
void showTipActions(BuildContext context, TipSheet sheet) {
  final l10n = AppLocalizations.of(context);
  unawaited(
    showActionSheet(
      context,
      title: sheet.title,
      actions: [
        SheetAction(
          icon: SafeIcons.chevronRight,
          label: l10n.longPressOpen,
          onSelected: () => context.goBelow(sheet.id),
        ),
        SheetAction(
          icon: SafeIcons.share,
          label: l10n.tipShareTitle,
          onSelected: () => unawaited(showTipShareSheet(context, sheet)),
        ),
      ],
    ),
  );
}
