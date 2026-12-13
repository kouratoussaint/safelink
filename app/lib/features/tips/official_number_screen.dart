import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/core/feedback/taps.dart';
import 'package:safelink/core/icons/safe_icons.dart';
import 'package:safelink/core/theme/safelink_colors.dart';
import 'package:safelink/core/widgets/top_toast.dart';
import 'package:safelink/features/results/reason_tiles.dart';
import 'package:safelink/features/results/share_card.dart';
import 'package:safelink/features/tips/official_numbers.dart';
import 'package:safelink/l10n/generated/app_localizations.dart';

/// Contenu de la fiche d'un numéro officiel, tel que le voient les
/// utilisateurs. Repris tel quel dans l'aperçu de la console.
class OfficialNumberView extends StatelessWidget {
  const new({required this.number, super.key});

  final OfficialNumber number;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = SafeLinkColors.of(context);
    final primary = theme.colorScheme.primary;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: PictoBadge(
            icon: SafeIcons.call,
            color: primary,
            size: 64,
            round: true,
          ),
        ),
        const SizedBox(height: 12),
        Semantics(
          header: true,
          child: Text(
            number.name,
            textAlign: TextAlign.center,
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          number.display,
          textAlign: TextAlign.center,
          style: theme.textTheme.displaySmall?.copyWith(
            fontWeight: FontWeight.w800,
            color: primary,
            letterSpacing: 1,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          number.purpose,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyLarge,
        ),
        const SizedBox(height: 16),
        DecoratedBox(
          decoration: BoxDecoration(
            color: colors.warning.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: colors.warning.withValues(alpha: 0.35)),
          ),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(SafeIcons.lock, color: colors.warning),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    l10n.numberReminder,
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
              ],
            ),
          ),
        ),
        if (number.sourceHost.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(
            '${l10n.numberSourceOn} ${number.sourceHost}',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.textSecondary,
            ),
          ),
        ],
      ],
    );
  }
}

/// Fiche d'un numéro officiel, ouverte depuis la liste « Numéros
/// officiels » : SafeLink n'appelle jamais, il ouvre le clavier d'appel.
class OfficialNumberScreen extends ConsumerWidget {
  const new({required this.id, super.key});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final number = [
      for (final n in officialNumbers(l10n, ref))
        if (n.id == id) n,
    ].firstOrNull;
    Future<void> call(String dial) async {
      final messenger = Toaster.of(context);
      if (!await ref.read(outgoingShareProvider).dial(dial)) {
        messenger.showSnackBar(
          SnackBar(content: Text(l10n.officialNumbersFailed)),
        );
      }
    }

    Future<void> copy(String text) async {
      final messenger = Toaster.of(context);
      await copyWithTap(text);
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(l10n.numberCopied)));
    }

    return Scaffold(
      appBar: AppBar(title: Text(l10n.numberTitle)),
      body: SafeArea(
        child: number == null
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    l10n.numberGone,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyLarge,
                  ),
                ),
              )
            : ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                children: [
                  OfficialNumberView(number: number),
                  const SizedBox(height: 24),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(56),
                    ),
                    icon: const Icon(SafeIcons.call),
                    label: Text(l10n.numberCall(number.display)),
                    onPressed: () => call(number.dial),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(52),
                    ),
                    icon: const Icon(SafeIcons.copy),
                    label: Text(l10n.numberCopy),
                    onPressed: () => copy(number.display),
                  ),
                ],
              ),
      ),
    );
  }
}
