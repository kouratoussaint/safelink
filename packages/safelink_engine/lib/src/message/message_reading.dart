import 'package:meta/meta.dart';
import 'package:safelink_engine/src/common/signal.dart';
import 'package:safelink_engine/src/message/message_extraction.dart';
import 'package:safelink_engine/src/message/message_rules.dart';
import 'package:safelink_engine/src/message/message_text.dart';

// Lecture phrase par phrase (07/12/2026, demande du porteur) : au lieu de
// montrer des mots isolés, SafeLink dit ce que fait chaque phrase qui pose
// problème — qui demande quoi, et sous quel prétexte — en tenant compte du
// reste du message (« on vous demande de l'argent » devient « une personne
// qui dit avoir changé de numéro vous demande de l'argent »).

/// Sens d'une phrase, du plus grave au plus léger. Le texte affiché est
/// dans l'application (une phrase simple par sens).
enum SentenceMeaning {
  /// On demande un code, un PIN ou un mot de passe.
  asksSecret,

  /// On demande de renvoyer un argent reçu « par erreur ».
  mistakenTransfer,

  /// On fait composer un code qui peut envoyer de l'argent.
  transferCode,

  /// Fausse alerte : le téléphone serait piraté ou infecté.
  fakeAlert,

  /// Une personne qui dit avoir changé de numéro demande de l'argent.
  fakeRelative,

  /// On demande de payer pour recevoir ou débloquer quelque chose (gain,
  /// colis, emploi…) : frais à l'avance.
  advanceFee,

  /// On demande de payer sous la menace d'un blocage ou d'une sanction.
  paymentUnderThreat,

  /// On demande de l'argent en racontant une difficulté.
  moneyForTrouble,

  /// On demande de l'argent ou un paiement.
  asksMoney,

  /// Le lien ne correspond pas à l'organisme cité, ou le numéro n'est pas
  /// celui de l'opérateur cité.
  wrongContact,

  /// On annonce un gain, un cadeau ou une sélection inattendus.
  promisesGain,

  /// On menace de bloquer ou de suspendre un compte.
  threatens,

  /// La personne dit avoir changé de numéro ou de téléphone.
  newNumber,

  /// La personne raconte une difficulté.
  distress,

  /// On invite à continuer sur une messagerie privée ou à appeler un
  /// numéro.
  leavesOfficialChannel,

  /// On pousse à ouvrir un lien ou à agir dessus.
  pushesLink,

  /// Le message se présente comme venant d'un organisme.
  claimsOrganization,

  /// On presse d'agir vite.
  pressures;

  /// Sens de base de chaque code d'indice.
  static const Map<String, SentenceMeaning> ofCode = {
    MessageSignalCodes.credentialsRequest: asksSecret,
    MessageSignalCodes.secretEntry: asksSecret,
    MessageSignalCodes.mistakenTransfer: mistakenTransfer,
    MessageSignalCodes.ussdTransfer: transferCode,
    MessageSignalCodes.fakeAlert: fakeAlert,
    MessageSignalCodes.fakeRelative: fakeRelative,
    MessageSignalCodes.paymentRequest: asksMoney,
    MessageSignalCodes.moneyAsk: asksMoney,
    MessageSignalCodes.linkBrandMismatch: wrongContact,
    MessageSignalCodes.phoneBrandMismatch: wrongContact,
    MessageSignalCodes.prize: promisesGain,
    MessageSignalCodes.selection: promisesGain,
    MessageSignalCodes.accountThreat: threatens,
    MessageSignalCodes.newNumber: newNumber,
    MessageSignalCodes.distress: distress,
    MessageSignalCodes.offChannel: leavesOfficialChannel,
    MessageSignalCodes.callNumber: leavesOfficialChannel,
    MessageSignalCodes.linkAction: pushesLink,
    MessageSignalCodes.impersonation: claimsOrganization,
    MessageSignalCodes.urgency: pressures,
  };
}

/// Une phrase du message, avec ce qu'elle fait.
@immutable
final class SentenceReading {
  /// Crée la lecture d'une phrase.
  new({
    required this.span,
    required this.excerpt,
    required List<SentenceMeaning> meanings,
    required this.severity,
    required List<MessageSpan> focus,
    required this.quoted,
  }) : meanings = List.unmodifiable(meanings),
       focus = List.unmodifiable(focus) {
    if (meanings.isEmpty) {
      throw ArgumentError.value(meanings, 'meanings', 'au moins un sens');
    }
  }

  /// Phrase entière, en positions du texte d'origine, sans les espaces
  /// autour.
  final MessageSpan span;

  /// Texte de la phrase, codes et numéros masqués (les sommes restent),
  /// espaces réduites : à montrer à l'écran.
  final String excerpt;

  /// Sens de la phrase, du plus grave au plus léger ; le premier est le
  /// sens principal.
  final List<SentenceMeaning> meanings;

  /// Gravité la plus forte des indices de la phrase.
  final Severity severity;

  /// Passages précis des indices dans la phrase (mots ou groupes de mots),
  /// pour une phrase trop longue à encadrer en entier.
  final List<MessageSpan> focus;

  /// Vrai si tous les indices de la phrase sont dans un passage cité
  /// (mise en garde, message transféré) : elle compte moins.
  final bool quoted;

  /// Sens principal.
  SentenceMeaning get meaning => meanings.first;

  @override
  String toString() => 'SentenceReading($span, ${meanings.join(', ')})';
}

/// Lit un message phrase par phrase à partir de ses indices.
abstract final class MessageReader {
  /// Phrases de [message] qui portent au moins un indice (hors indices
  /// d'information), dans l'ordre du texte.
  static List<SentenceReading> read(
    PreparedMessage message,
    MessageExtraction extraction,
    List<MessageFinding> findings,
  ) {
    // Contexte du message entier, hors passages cités.
    final direct = {
      for (final f in findings)
        if (!f.quoted && f.signal.severity != Severity.info) f.signal.code,
    };
    bool has(String code) => direct.contains(code);
    final gain =
        has(MessageSignalCodes.prize) || has(MessageSignalCodes.selection);
    final threat = has(MessageSignalCodes.accountThreat);
    final trouble = has(MessageSignalCodes.distress);
    final relative = has(MessageSignalCodes.fakeRelative);
    // Un paiement aggravé (gain, organisme, urgence, menace) fait un
    // message à haut risque : la phrase du paiement est alors la plus grave.
    final aggravated =
        has(MessageSignalCodes.paymentRequest) &&
        (gain ||
            threat ||
            has(MessageSignalCodes.impersonation) ||
            has(MessageSignalCodes.urgency));

    final bySentence = <MessageSpan, _Sentence>{};
    for (final finding in findings) {
      if (!SentenceMeaning.ofCode.containsKey(finding.signal.code)) continue;
      for (final (i, span) in finding.spans.indexed) {
        final severity = finding.spanSeverities[i];
        if (severity == Severity.info) continue;
        final entry = bySentence[_sentenceOf(message, span)] ??= _Sentence();
        entry.codes.add(finding.signal.code);
        entry.focus.add(span);
        entry.quoted =
            entry.quoted &&
            message.isQuoted(
              MessageSpan(
                message.folded.toFolded(span.start),
                message.folded.toFolded(span.end),
              ),
            );
        if (severity.rank > entry.severity.rank) entry.severity = severity;
        if (aggravated &&
            !finding.quoted &&
            finding.signal.code == MessageSignalCodes.paymentRequest) {
          entry.severity = Severity.high;
        }
      }
    }
    for (final entry in bySentence.values) {
      for (final code in entry.codes) {
        final base = SentenceMeaning.ofCode[code]!;
        entry.meanings.add(
          base != SentenceMeaning.asksMoney
              ? base
              : relative
              ? SentenceMeaning.fakeRelative
              : gain
              ? SentenceMeaning.advanceFee
              : entry.codes.contains(MessageSignalCodes.accountThreat)
              ? SentenceMeaning.paymentUnderThreat
              : trouble
              ? SentenceMeaning.moneyForTrouble
              : code == MessageSignalCodes.paymentRequest &&
                    entry.severity.rank >= Severity.medium.rank
              ? SentenceMeaning.advanceFee
              : SentenceMeaning.asksMoney,
        );
      }
    }

    final readings = [
      for (final MapEntry(key: sentence, value: entry) in bySentence.entries)
        SentenceReading(
          span: sentence,
          excerpt: MessageRedaction.redact(
            message,
            extraction,
            sentence,
          ).replaceAll(_spaces, ' ').trim(),
          meanings: (entry.meanings.toList()
            ..sort((a, b) => a.index.compareTo(b.index))),
          severity: entry.severity,
          focus: (entry.focus.toList()
            ..sort((a, b) => a.start.compareTo(b.start))),
          quoted: entry.quoted,
        ),
    ]..sort((a, b) => a.span.start.compareTo(b.span.start));
    return readings;
  }

  /// Phrase (positions d'origine, sans espaces autour) qui contient le
  /// début de [span], étendue à tout [span] s'il déborde.
  static MessageSpan _sentenceOf(PreparedMessage message, MessageSpan span) {
    final folded = message.sentenceAt(message.folded.toFolded(span.start));
    final original = message.folded.toOriginal(folded.start, folded.end);
    final text = message.original;
    var start = original.start;
    var end = original.end > span.end ? original.end : span.end;
    while (start < end && _blank.hasMatch(text[start])) {
      start++;
    }
    while (end > start && _blank.hasMatch(text[end - 1])) {
      end--;
    }
    return MessageSpan(start, end);
  }

  static final _blank = RegExp(r'\s');
  static final _spaces = RegExp(r'\s+');
}

final class _Sentence {
  final Set<String> codes = {};
  final Set<SentenceMeaning> meanings = {};
  final Set<MessageSpan> focus = {};
  Severity severity = Severity.info;
  bool quoted = true;
}
