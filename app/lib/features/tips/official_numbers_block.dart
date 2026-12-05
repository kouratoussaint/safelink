import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/app/routes.dart';
import 'package:safelink/core/icons/safe_icons.dart';
import 'package:safelink/core/theme/safelink_colors.dart';
import 'package:safelink/core/widgets/surfaces.dart';
import 'package:safelink/features/results/reason_tiles.dart';
import 'package:safelink/features/results/share_card.dart';
import 'package:safelink/features/tips/official_numbers.dart';
import 'package:safelink/l10n/generated/app_localizations.dart';

/// À quoi sert le numéro [id].
String officialNumberPurpose(AppLocalizations l10n, String id) => switch (id) {
  'orangeMoney' => l10n.officialNumberPurposeOrangeMoney,
  'orange' => l10n.officialNumberPurposeOrange,
  'moov' => l10n.officialNumberPurposeMoov,
  'wave' => l10n.officialNumberPurposeWave,
  _ => l10n.officialNumberPurposeCoris,
};

/// Numéros officiels des services clients, dans la fiche d'urgence : le
/// clavier d'appel s'ouvre avec le numéro, la personne appelle elle-même.
class OfficialNumbersBlock extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = SafeLinkColors.of(context);
    Future<void> call(String number) async {
      final messenger = ScaffoldMessenger.of(context);
      if (!await ref.read(outgoingShareProvider).dial(number)) {
        messenger.showSnackBar(
          SnackBar(content: Text(l10n.officialNumbersFailed)),
        );
      }
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Text(
                l10n.officialNumbersTitle,
                style: theme.textTheme.titleMedium,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              l10n.officialNumbersIntro,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.textSecondary,
              ),
            ),
            const SizedBox(height: 8),
            for (final number in OfficialNumbers.all)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(number.name, style: theme.textTheme.titleSmall),
                          Text(
                            officialNumberPurpose(l10n, number.id),
                            style: theme.textTheme.bodyMedium,
                          ),
                          Text(
                            number.display,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton.tonalIcon(
                      icon: const Icon(SafeIcons.call),
                      label: Text(l10n.officialNumbersCall),
                      onPressed: () => call(number.dial),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Lien vers la fiche « Déjà piégé ? Que faire », sous un résultat
/// « danger ».
class VictimSheetLink extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final danger = SafeLinkColors.of(context).danger;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: GroupedCard(
        children: [
          CardRow(
            leading: PictoBadge(
              icon: SafeIcons.emergency,
              color: danger,
              size: 40,
            ),
            title: l10n.resultVictimLink,
            subtitle: l10n.resultVictimLinkBody,
            onTap: () => context.go(AppRoutes.tip('victime')),
          ),
        ],
      ),
    );
  }
}
