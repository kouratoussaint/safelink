import 'package:material_ui/material_ui.dart';
import 'package:safelink/core/theme/safelink_colors.dart';
import 'package:safelink/core/widgets/surfaces.dart';
import 'package:safelink/features/results/verdict_presentation.dart';
import 'package:safelink/l10n/generated/app_localizations.dart';
import 'package:safelink_engine/safelink_engine.dart';

// Lecture phrase par phrase (07/12/2026, demande du porteur) : les phrases
// entières qui posent problème, chacune avec son sens en mots simples
// (« Ici, on vous demande de l'argent… »), au lieu de mots isolés.

/// Sens d'une phrase, en une phrase simple.
String sentenceMeaningText(
  SentenceMeaning meaning,
  AppLocalizations l10n,
) => switch (meaning) {
  SentenceMeaning.asksSecret => l10n.sentenceMeaningAsksSecret,
  SentenceMeaning.mistakenTransfer => l10n.sentenceMeaningMistakenTransfer,
  SentenceMeaning.transferCode => l10n.sentenceMeaningTransferCode,
  SentenceMeaning.fakeAlert => l10n.sentenceMeaningFakeAlert,
  SentenceMeaning.fakeRelative => l10n.sentenceMeaningFakeRelative,
  SentenceMeaning.advanceFee => l10n.sentenceMeaningAdvanceFee,
  SentenceMeaning.paymentUnderThreat => l10n.sentenceMeaningPaymentUnderThreat,
  SentenceMeaning.moneyForTrouble => l10n.sentenceMeaningMoneyForTrouble,
  SentenceMeaning.asksMoney => l10n.sentenceMeaningAsksMoney,
  SentenceMeaning.wrongContact => l10n.sentenceMeaningWrongContact,
  SentenceMeaning.promisesGain => l10n.sentenceMeaningPromisesGain,
  SentenceMeaning.threatens => l10n.sentenceMeaningThreatens,
  SentenceMeaning.newNumber => l10n.sentenceMeaningNewNumber,
  SentenceMeaning.distress => l10n.sentenceMeaningDistress,
  SentenceMeaning.leavesOfficialChannel =>
    l10n.sentenceMeaningLeavesOfficialChannel,
  SentenceMeaning.pushesLink => l10n.sentenceMeaningPushesLink,
  SentenceMeaning.claimsOrganization => l10n.sentenceMeaningClaimsOrganization,
  SentenceMeaning.pressures => l10n.sentenceMeaningPressures,
};

/// Libellé court d'un sens (celui de l'indice), pour « Aussi : … ».
String sentenceMeaningShort(SentenceMeaning meaning, AppLocalizations l10n) =>
    switch (meaning) {
      SentenceMeaning.asksSecret => l10n.sigAskCode,
      SentenceMeaning.mistakenTransfer => l10n.sigMistakenTransfer,
      SentenceMeaning.transferCode => l10n.sigUssd,
      SentenceMeaning.fakeAlert => l10n.sigFakeAlert,
      SentenceMeaning.fakeRelative => l10n.sigFakeRelative,
      SentenceMeaning.advanceFee ||
      SentenceMeaning.paymentUnderThreat ||
      SentenceMeaning.moneyForTrouble ||
      SentenceMeaning.asksMoney => l10n.sigPayment,
      SentenceMeaning.wrongContact => l10n.sigLinkMismatch,
      SentenceMeaning.promisesGain => l10n.sigPrize,
      SentenceMeaning.threatens => l10n.sigAccountThreat,
      SentenceMeaning.newNumber => l10n.sigNewNumber,
      SentenceMeaning.distress => l10n.sigDistress,
      SentenceMeaning.leavesOfficialChannel => l10n.sigOffChannel,
      SentenceMeaning.pushesLink => l10n.sigLinkAction,
      SentenceMeaning.claimsOrganization => l10n.sigImpersonation,
      SentenceMeaning.pressures => l10n.sigUrgency,
    };

/// Libellés courts des autres sens de [reading], sans doublon ni le sens
/// principal.
List<String> otherMeaningLabels(
  SentenceReading reading,
  AppLocalizations l10n,
) {
  final main = sentenceMeaningShort(reading.meaning, l10n);
  return [
    for (final label in {
      for (final m in reading.meanings.skip(1)) sentenceMeaningShort(m, l10n),
    })
      if (label != main) label,
  ];
}

/// Phrases à expliquer : celles d'un indice moyen ou fort ; aussi celles
/// d'un indice faible quand le message est jugé suspect ou dangereux.
/// Jamais une phrase citée (mise en garde, message transféré).
List<SentenceReading> visibleReadings(MessageAnalysisResult message) {
  final risky =
      message.verdict == MessageVerdict.highRiskMessage ||
      message.verdict == MessageVerdict.suspiciousMessage;
  return [
    for (final r in message.readings)
      if (!r.quoted &&
          (r.severity.rank >= Severity.medium.rank ||
              (risky && r.severity.rank >= Severity.low.rank)))
        r,
  ];
}

/// [text] avec des espaces insécables dans les sommes (« 15 000 F ») : une
/// somme n'est jamais coupée en fin de ligne.
String keepSumsTogether(String text) =>
    text.replaceAll(_thousands, '\u00A0').replaceAll(_currency, '\u00A0');

final _thousands = RegExp(r'(?<=\d) (?=\d{3}(?!\d))');
final _currency = RegExp(
  r'(?<=\d) (?=(?:F|FCFA|CFA|francs?)(?!\p{L}))',
  unicode: true,
);

/// Niveau de couleur d'une phrase.
RiskLevel readingLevel(SentenceReading reading) =>
    VerdictPresentation.levelOfSeverity(reading.severity);

/// Section « Phrase par phrase ».
class SentenceReadingsSection extends StatelessWidget {
  const new({required this.readings, super.key});

  final List<SentenceReading> readings;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = SafeLinkColors.of(context);
    return SectionBlock(
      title: l10n.sentencesTitle,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 10),
          child: Text(
            l10n.sentencesIntro,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colors.textSecondary,
            ),
          ),
        ),
        for (final reading in readings)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: SentenceReadingCard(reading: reading),
          ),
      ],
    );
  }
}

/// Une phrase du message et ce qu'elle veut dire.
class SentenceReadingCard extends StatelessWidget {
  const new({required this.reading, super.key});

  final SentenceReading reading;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = SafeLinkColors.of(context);
    final level = readingLevel(reading);
    final accent = VerdictPresentation.colorOf(context, level);
    final meaning = sentenceMeaningText(reading.meaning, l10n);
    final others = otherMeaningLabels(reading, l10n);
    return Semantics(
      container: true,
      label: [
        l10n.sentencesSemantics(reading.excerpt, meaning),
        if (others.isNotEmpty) l10n.sentencesAlso(others.join(', ')),
      ].join(' '),
      child: ExcludeSemantics(
        child: SoftCard(
          padding: EdgeInsets.zero,
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  width: 6,
                  decoration: BoxDecoration(
                    color: accent,
                    borderRadius: const BorderRadius.horizontal(
                      left: Radius.circular(20),
                    ),
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 14, 16, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: VerdictPresentation.softColorOf(
                              context,
                              level,
                            ),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            '«\u00A0${keepSumsTogether(reading.excerpt)}'
                            '\u00A0»',
                            style: theme.textTheme.bodyLarge?.copyWith(
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          meaning,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (others.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            l10n.sentencesAlso(others.join(' · ')),
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: colors.textSecondary,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
