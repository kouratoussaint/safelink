import 'package:material_ui/material_ui.dart';
import 'package:safelink/core/icons/safe_icons.dart';
import 'package:safelink/core/theme/safelink_colors.dart';
import 'package:safelink/core/widgets/surfaces.dart';
import 'package:safelink/features/results/reason_tiles.dart';
import 'package:safelink/l10n/generated/app_localizations.dart';
import 'package:safelink_engine/safelink_engine.dart';

/// Somme en francs CFA, chiffres groupés par trois : `500 000 FCFA`.
String formatAmount(int value) {
  final digits = value.toString();
  final groups = <String>[];
  for (var end = digits.length; end > 0; end -= 3) {
    groups.insert(0, digits.substring(end - 3 < 0 ? 0 : end - 3, end));
  }
  return '${groups.join(' ')} FCFA';
}

/// Ligne de la carte « Dans ce message ».
@immutable
final class ContentLine {
  /// Crée une ligne.
  const new(this.icon, this.text, {this.detail});

  /// Pictogramme.
  final IconData icon;

  /// Ce qui est écrit et lu à voix haute.
  final String text;

  /// Numéro masqué, montré sous le texte mais jamais lu.
  final String? detail;
}

/// Numéros décrits un par un au-delà desquels on compte seulement.
const maxDescribedPhones = 3;

/// Ce que contient un message, ligne par ligne : liens, numéros (décrits
/// un par un), codes à composer, sommes d'argent. Vide si le message n'en
/// contient aucun.
List<ContentLine> messageContents(
  AppLocalizations l10n,
  MessageExtraction extraction,
) {
  final amounts = extraction.amounts.map((a) => a.value).toList();
  final largest = amounts.isEmpty
      ? null
      : amounts.reduce((a, b) => a > b ? a : b);
  final phones = extraction.phoneNumbers;
  return [
    if (extraction.links.isNotEmpty)
      ContentLine(SafeIcons.link, l10n.contentsLinks(extraction.links.length)),
    for (final phone in phones.take(maxDescribedPhones))
      phoneLine(l10n, const PhoneNumberDescriber().describe(phone.digits)),
    if (phones.length > maxDescribedPhones)
      ContentLine(
        SafeIcons.call,
        l10n.phoneMore(phones.length - maxDescribedPhones),
      ),
    if (extraction.ussdCodes.isNotEmpty)
      ContentLine(
        SafeIcons.dialpad,
        l10n.contentsCodes(extraction.ussdCodes.length),
      ),
    if (largest != null)
      ContentLine(
        SafeIcons.payments,
        amounts.length == 1
            ? l10n.contentsAmount(formatAmount(largest))
            : l10n.contentsAmounts(amounts.length, formatAmount(largest)),
      ),
  ];
}

/// Ligne d'un numéro : sa nature (opérateur, fixe, pays) et le numéro
/// masqué au milieu.
ContentLine phoneLine(AppLocalizations l10n, PhoneNumberInfo info) =>
    switch (info) {
      PhoneNumberInfo(kind: PhoneNumberKind.mobile, :final operator?) =>
        ContentLine(
          SafeIcons.smartphone,
          l10n.phoneMobile(operator.shortName),
          detail: info.masked,
        ),
      PhoneNumberInfo(kind: PhoneNumberKind.fixed) => ContentLine(
        SafeIcons.call,
        l10n.phoneFixed,
        detail: info.masked,
      ),
      PhoneNumberInfo(kind: PhoneNumberKind.foreign, :final country?) =>
        ContentLine(
          SafeIcons.public,
          l10n.phoneForeign(country),
          detail: info.masked,
        ),
      PhoneNumberInfo(kind: PhoneNumberKind.foreign) => ContentLine(
        SafeIcons.public,
        l10n.phoneForeignUnnamed,
        detail: info.masked,
      ),
      PhoneNumberInfo() => ContentLine(
        SafeIcons.help,
        l10n.phoneUnassigned,
        detail: info.masked,
      ),
    };

/// Texte lu de la carte « Dans ce message » : jamais les numéros.
String contentsSpeech(AppLocalizations l10n, List<ContentLine> lines) =>
    l10n.contentsSemantics(
      lines.isEmpty
          ? l10n.contentsNothing
          : lines.map((l) => l.text).join(', '),
    );

/// Carte « Dans ce message » : liens, numéros, codes à composer, sommes
/// d'argent repérés, chacun avec son pictogramme.
class MessageContentsCard extends StatelessWidget {
  const new({required this.extraction, super.key});

  final MessageExtraction extraction;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = SafeLinkColors.of(context);
    final items = messageContents(l10n, extraction);
    final primary = theme.colorScheme.primary;
    final mobile = extraction.phoneNumbers.any(
      (p) =>
          const PhoneNumberDescriber().describe(p.digits).kind ==
          PhoneNumberKind.mobile,
    );
    return SoftCard(
      child: Semantics(
        container: true,
        label: [
          contentsSpeech(l10n, items),
          if (mobile) l10n.phoneOperatorNote,
        ].join(' '),
        child: ExcludeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.contentsTitle,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              if (items.isEmpty)
                Text(l10n.contentsNothing, style: theme.textTheme.bodyLarge),
              for (final line in items)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Row(
                    children: [
                      PictoBadge(icon: line.icon, color: primary, size: 36),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(line.text, style: theme.textTheme.bodyLarge),
                            if (line.detail case final detail?)
                              Text(
                                detail,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: colors.textSecondary,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              if (mobile) ...[
                const SizedBox(height: 10),
                Text(
                  l10n.phoneOperatorNote,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
