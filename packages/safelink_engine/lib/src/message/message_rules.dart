import 'package:meta/meta.dart';
import 'package:safelink_engine/src/common/signal.dart';
import 'package:safelink_engine/src/message/message_dictionary.dart';
import 'package:safelink_engine/src/message/message_extraction.dart';
import 'package:safelink_engine/src/message/message_grammar.dart';
import 'package:safelink_engine/src/message/message_text.dart';
import 'package:safelink_engine/src/phone/phone_numbers.dart';
import 'package:safelink_engine/src/url/brands.dart';
import 'package:safelink_engine/src/url/parsed_url.dart';
import 'package:safelink_engine/src/url/url_parser.dart';

/// Codes stables des indices relevés dans le texte d'un message.
abstract final class MessageSignalCodes {
  /// Demande de transmettre un code, un PIN, un mot de passe.
  static const credentialsRequest = 'MSG_CREDENTIALS_REQUEST';

  /// Demande de saisir un PIN, un mot de passe ou un numéro de carte.
  static const secretEntry = 'MSG_SECRET_ENTRY';

  /// Transfert prétendument fait par erreur, avec demande de restitution.
  static const mistakenTransfer = 'MSG_MISTAKEN_TRANSFER';

  /// Instruction de composer un code USSD de transfert.
  static const ussdTransfer = 'MSG_USSD_TRANSFER';

  /// Paiement ou frais à avancer.
  static const paymentRequest = 'MSG_PAYMENT_REQUEST';

  /// Gain ou cadeau annoncé.
  static const prize = 'MSG_PRIZE';

  /// Menace de blocage ou de suspension.
  static const accountThreat = 'MSG_ACCOUNT_THREAT';

  /// Invitation à poursuivre sur une messagerie privée.
  static const offChannel = 'MSG_OFF_CHANNEL';

  /// Lien qui ne correspond pas à la marque citée.
  static const linkBrandMismatch = 'MSG_LINK_BRAND_MISMATCH';

  /// Numéro à contacter d'un autre opérateur ou d'un autre pays que
  /// l'opérateur dont le message se réclame.
  static const phoneBrandMismatch = 'MSG_PHONE_BRAND_MISMATCH';

  /// Sélection ou offre d'emploi inespérée.
  static const selection = 'MSG_SELECTION';

  /// Organisme, marque ou agent cité.
  static const impersonation = 'MSG_IMPERSONATION';

  /// Invitation à appeler un numéro.
  static const callNumber = 'MSG_CALL_NUMBER';

  /// Urgence ou pression.
  static const urgency = 'MSG_URGENCY';

  /// Invitation à agir sur un lien (cliquer, confirmer, réactiver…).
  static const linkAction = 'MSG_LINK_ACTION';

  /// Lien écrit sous une forme déguisée.
  static const defangedLink = 'MSG_DEFANGED_LINK';

  /// Fausse alerte : l'appareil serait piraté ou infecté (et il faudrait
  /// le « nettoyer » tout de suite).
  static const fakeAlert = 'MSG_FAKE_ALERT';

  /// Faux proche : une personne qui dit avoir changé de numéro (ou écrire
  /// depuis le téléphone d'un autre) demande de l'argent.
  static const fakeRelative = 'MSG_FAKE_RELATIVE';

  /// Demande d'argent familière, entre proches (« aide-moi avec 15 000 »).
  static const moneyAsk = 'MSG_MONEY_ASK';

  /// La personne dit avoir changé de numéro ou de téléphone.
  static const newNumber = 'MSG_NEW_NUMBER';

  /// Récit d'une difficulté : hôpital, accident, blocage…
  static const distress = 'MSG_DISTRESS';

  /// Tous les codes, dans l'ordre de `docs/MESSAGE_RULES.md`.
  static const List<String> all = [
    credentialsRequest, secretEntry, mistakenTransfer, ussdTransfer, //
    fakeAlert,
    fakeRelative,
    paymentRequest,
    moneyAsk,
    prize,
    accountThreat,
    offChannel,
    linkBrandMismatch,
    phoneBrandMismatch, selection, impersonation, callNumber, linkAction,
    newNumber, distress, urgency, defangedLink,
  ];

  /// Catégorie du cahier des charges de chaque code.
  static const Map<String, MessageSignalCategory> categories = {
    credentialsRequest: MessageSignalCategory.credentials,
    secretEntry: MessageSignalCategory.credentials,
    mistakenTransfer: MessageSignalCategory.mistakenTransfer,
    ussdTransfer: MessageSignalCategory.ussdTransfer,
    fakeAlert: MessageSignalCategory.fakeAlert,
    paymentRequest: MessageSignalCategory.payment,
    prize: MessageSignalCategory.prize,
    selection: MessageSignalCategory.prize,
    accountThreat: MessageSignalCategory.accountThreat,
    offChannel: MessageSignalCategory.offChannel,
    callNumber: MessageSignalCategory.offChannel,
    linkBrandMismatch: MessageSignalCategory.deceptiveLink,
    linkAction: MessageSignalCategory.deceptiveLink,
    defangedLink: MessageSignalCategory.deceptiveLink,
    impersonation: MessageSignalCategory.impersonation,
    phoneBrandMismatch: MessageSignalCategory.impersonation,
    urgency: MessageSignalCategory.urgency,
    fakeRelative: MessageSignalCategory.fakeRelative,
    moneyAsk: MessageSignalCategory.fakeRelative,
    newNumber: MessageSignalCategory.fakeRelative,
    distress: MessageSignalCategory.fakeRelative,
  };
}

/// Indice relevé dans un message, avec les passages à surligner.
@immutable
final class MessageFinding {
  /// Crée un indice.
  new({
    required this.signal,
    required this.category,
    required List<MessageSpan> spans,
    required this.quoted,
    List<Severity>? spanSeverities,
  }) : spans = List.unmodifiable(spans),
       spanSeverities = List.unmodifiable(
         spanSeverities ?? [for (final _ in spans) signal.severity],
       ) {
    if (this.spanSeverities.length != spans.length) {
      throw ArgumentError.value(
        spanSeverities,
        'spanSeverities',
        'une gravité par passage',
      );
    }
  }

  /// Indice, avec gravité, confiance, explication et extrait expurgé.
  final RiskSignal signal;

  /// Catégorie du cahier des charges.
  final MessageSignalCategory category;

  /// Passages concernés, en positions du texte d'origine.
  final List<MessageSpan> spans;

  /// Gravité de chaque passage de [spans] (abaissée s'il est cité) : un
  /// même indice peut être fort dans une phrase et faible dans une autre.
  final List<Severity> spanSeverities;

  /// Vrai si l'indice n'apparaît que dans un passage cité : sa gravité est
  /// alors abaissée et il ne compte pas dans les combinaisons fortes.
  final bool quoted;

  @override
  String toString() => 'MessageFinding(${signal.code})';
}

/// Masquage des données sensibles dans les extraits d'un message.
abstract final class MessageRedaction {
  /// Remplacement d'un chiffre masqué.
  static const maskedDigit = '•';

  static final _digitRun = RegExp(r'\d(?:[ .\-]?\d){3,}');
  static final _email = RegExp(r'[^\s@]+@[^\s@]+\.[^\s@]+');

  /// [span] de [message], données sensibles masquées : adresses e-mail,
  /// codes et numéros (4 chiffres ou plus, hors montants ; les deux
  /// derniers chiffres d'un numéro long restent visibles).
  static String redact(
    PreparedMessage message,
    MessageExtraction extraction,
    MessageSpan span,
  ) {
    final text = span.of(message.original);
    final buffer = StringBuffer();
    var last = 0;
    for (final match in _digitRun.allMatches(text)) {
      final absolute = MessageSpan(
        span.start + match.start,
        span.start + match.end,
      );
      if (extraction.amounts.any((a) => a.span.overlaps(absolute))) continue;
      buffer.write(text.substring(last, match.start));
      final run = match[0]!;
      final digits = run.replaceAll(RegExp('[^0-9]'), '').length;
      final keep = digits >= 8 ? 2 : 0;
      var seen = 0;
      for (final char in run.split('')) {
        if (RegExp('[0-9]').hasMatch(char)) {
          seen++;
          buffer.write(seen > digits - keep ? char : maskedDigit);
        } else {
          buffer.write(char);
        }
      }
      last = match.end;
    }
    buffer.write(text.substring(last));
    return buffer.toString().replaceAll(_email, '•••@•••');
  }
}

/// Règles déterministes appliquées au texte d'un message.
///
/// Aucun mot isolé ne vaut preuve : chaque règle exige une construction
/// (verbe + objet, paiement + but, menace + sujet) et écarte les
/// tournures niées. Les passages cités comptent moins.
final class MessageRules {
  /// Crée les règles.
  new({
    MessageDictionary? dictionary,
    BrandMatcher? brandMatcher,
    UrlParser? parser,
  }) : dictionary = dictionary ?? MessageDictionary.french,
       brandMatcher = brandMatcher ?? BrandMatcher(),
       _parser = parser ?? UrlParser() {
    final d = this.dictionary;
    _credentials = [
      RegExp(
        '(?<![a-z])${d.transmissionVerbs}(?![a-z])[^.!?\\n]{0,60}?'
        '(?<![a-z])${d.secrets}(?![a-z])',
      ),
      RegExp(
        '(?<![a-z])${d.secrets}(?![a-z])[^.!?\\n]{0,60}?(?<![a-z])'
        '${d.transmissionVerbs}${d.grammar.credentialPronouns}(?![a-z])',
      ),
    ];
    _secretEntry = RegExp(
      '(?<![a-z])${d.entryVerbs}(?![a-z])[^.!?\\n]{0,40}?'
      '(?<![a-z])${d.strongSecrets}(?![a-z])',
    );
    _paymentVerb = RegExp('(?<![a-z])${d.paymentVerbs}(?![a-z])');
    _paymentPurpose = RegExp(
      '(?<![a-z])${d.grammar.purposeIntro}${d.paymentPurposes}',
    );
    _scamFees = RegExp('(?<![a-z])${d.scamFees}(?![a-z])');
    _ordinaryFees = RegExp('(?<![a-z])${d.ordinaryFees}(?![a-z])');
    _offChannel = RegExp(
      '(?<![a-z])${d.contactVerbs}(?![a-z])[^.!?\\n]{0,40}?'
      '(?<![a-z])${d.messagingApps}(?![a-z])',
    );
    _contact = RegExp('(?<![a-z])${d.contactVerbs}(?![a-z])');
    _returnRequest = RegExp('(?<![a-z])${d.returnRequests}(?![a-z])');
    _dial = RegExp('(?<![a-z])${d.dialVerbs}(?![a-z])');
    _linkAction = RegExp('(?<![a-z])${d.linkActionVerbs}(?![a-z])');
  }

  /// Dictionnaire utilisé.
  final MessageDictionary dictionary;

  /// Marques de référence, pour les organismes cités et les liens.
  final BrandMatcher brandMatcher;

  final UrlParser _parser;

  late final List<RegExp> _credentials;
  late final RegExp _secretEntry;
  late final RegExp _paymentVerb;
  late final RegExp _paymentPurpose;
  late final RegExp _scamFees;
  late final RegExp _ordinaryFees;
  late final RegExp _offChannel;
  late final RegExp _contact;
  late final RegExp _returnRequest;
  late final RegExp _dial;
  late final RegExp _linkAction;

  /// Mots-outils de la langue du dictionnaire.
  MessageGrammar get grammar => dictionary.grammar;

  /// Indices relevés dans [message].
  List<MessageFinding> evaluate(
    PreparedMessage message,
    MessageExtraction extraction,
    DateTime now,
  ) {
    final context = _Context(message, extraction, now, grammar);

    _credentialsRules(context);
    _mistakenTransfer(context);
    _ussd(context);
    _payment(context);
    _fakeRelative(context);
    _patterns(
      context,
      dictionary.prizes,
      MessageSignalCodes.prize,
      Severity.medium,
      Confidence.medium,
      'Le message annonce un gain ou un cadeau inattendu, procédé courant '
      'pour obtenir de l’argent ou des codes.',
    );
    _patterns(
      context,
      dictionary.accountThreats,
      MessageSignalCodes.accountThreat,
      Severity.medium,
      Confidence.medium,
      'Le message menace de bloquer ou de suspendre un compte, une carte ou '
      'une ligne pour pousser à agir vite.',
    );
    _offChannelRules(context);
    _fakeAlert(context);
    _linkRules(context);
    _patterns(
      context,
      dictionary.selections,
      MessageSignalCodes.selection,
      Severity.low,
      Confidence.low,
      'Le message annonce une sélection ou une offre d’emploi ; une offre '
      'sérieuse ne demande jamais de payer pour en bénéficier.',
    );
    _impersonation(context);
    _phoneRules(context);
    _patterns(
      context,
      dictionary.urgencies,
      MessageSignalCodes.urgency,
      Severity.low,
      Confidence.low,
      'Le message presse d’agir vite. L’urgence seule ne prouve rien, mais '
      'elle accompagne souvent les arnaques.',
    );

    final findings = context.build();
    const order = MessageSignalCodes.all;
    findings.sort((a, b) {
      final bySeverity = b.signal.severity.index.compareTo(
        a.signal.severity.index,
      );
      return bySeverity != 0
          ? bySeverity
          : order
                .indexOf(a.signal.code)
                .compareTo(order.indexOf(b.signal.code));
    });
    return findings;
  }

  void _credentialsRules(_Context c) {
    for (final pattern in _credentials) {
      for (final match in pattern.allMatches(c.text)) {
        final span = MessageSpan(match.start, match.end);
        if (c.isNegated(span)) continue;
        final phrase = match[0]!;
        // « demander » décrit souvent une arnaque (« si quelqu'un vous
        // demande votre code ») : il ne compte que hors mise en garde.
        if (grammar.askingVerb.hasMatch(phrase) &&
            c.isWarningOrHypothetical(span)) {
          continue;
        }
        c.add(
          MessageSignalCodes.credentialsRequest,
          Severity.high,
          Confidence.high,
          'Le message demande de transmettre un code, un PIN ou un mot de '
          'passe. Aucun service sérieux ne le demande : ces codes '
          'donnent accès à votre argent ou à vos comptes.',
          span,
        );
      }
    }
    for (final match in _secretEntry.allMatches(c.text)) {
      final span = MessageSpan(match.start, match.end);
      if (c.isNegated(span)) continue;
      c.add(
        MessageSignalCodes.secretEntry,
        Severity.high,
        Confidence.medium,
        'Le message demande de saisir un code secret, un mot de passe ou un '
        'numéro de carte, ce qu’aucun service ne fait demander par '
        'message.',
        span,
      );
    }
  }

  void _mistakenTransfer(_Context c) {
    for (final pattern in dictionary.mistakenTransfers) {
      for (final match in pattern.regex.allMatches(c.text)) {
        final span = MessageSpan(match.start, match.end);
        // « Des escrocs prétendent que… » : une mise en garde, pas une
        // demande.
        if (c.isNegated(span) || c.isWarning(span)) continue;
        final asksReturn = _returnRequest
            .allMatches(c.text, match.end)
            .any((r) => !c.isNegated(MessageSpan(r.start, r.end)));
        c.add(
          MessageSignalCodes.mistakenTransfer,
          asksReturn ? Severity.high : Severity.medium,
          asksReturn ? Confidence.high : Confidence.medium,
          asksReturn
              ? 'Le message parle d’un transfert fait « par erreur » et '
                    'demande de le renvoyer : arnaque très répandue. Vérifiez '
                    'votre solde dans l’application officielle avant tout.'
              : 'Le message parle d’un transfert fait « par erreur ». '
                    'Vérifiez votre solde dans l’application officielle.',
          span,
        );
      }
    }
  }

  void _ussd(_Context c) {
    for (final code in c.extraction.ussdCodes) {
      if (!code.carriesTransferData) continue;
      final foldedStart = c.message.folded.toFolded(code.span.start);
      final sentence = c.message.sentenceAt(foldedStart);
      final before = c.text.substring(sentence.start, foldedStart);
      final instructed = _dial.hasMatch(before);
      final span = MessageSpan(
        foldedStart,
        c.message.folded.toFolded(code.span.end),
      );
      c.add(
        MessageSignalCodes.ussdTransfer,
        instructed ? Severity.high : Severity.medium,
        instructed ? Confidence.high : Confidence.medium,
        'Le message contient un code USSD qui inclut un numéro ou un '
        'montant : le composer peut envoyer de l’argent depuis votre '
        'compte.',
        span,
      );
    }
  }

  void _payment(_Context c) {
    for (final sentence in c.message.sentences) {
      // « Livraison sans frais » : les frais sont écartés, pas demandés.
      final text = sentence
          .of(c.text)
          .replaceAllMapped(grammar.noFees, (m) => ' ' * m[0]!.length);
      final verb = _paymentVerb.firstMatch(text);
      final fees = _scamFees.firstMatch(text);
      final original = c.message.folded.toOriginal(
        sentence.start,
        sentence.end,
      );
      final hasAmount = c.extraction.amounts.any(
        (a) => original.contains(a.span),
      );
      final hasPhone = c.extraction.phoneNumbers.any(
        (p) => original.contains(p.span),
      );
      MessageSpan? span;
      if (verb != null) {
        final verbSpan = MessageSpan(
          sentence.start + verb.start,
          sentence.start + verb.end,
        );
        // Négation cherchée autour du verbe seulement : « payez, sinon vous
        // ne recevrez rien » reste une demande.
        final negated = c.isNegated(
          MessageSpan(
            verbSpan.start,
            (verbSpan.end + 15).clamp(verbSpan.end, sentence.end),
          ),
        );
        final money =
            hasAmount ||
            grammar.inherentlyMonetary.hasMatch(verb[0]!) ||
            grammar.moneyWords.hasMatch(text);
        final purpose = _paymentPurpose.hasMatch(text);
        final threat = dictionary.accountThreats.any(
          (p) => p.regex.hasMatch(text),
        );
        if (!negated &&
            money &&
            (fees != null || purpose || hasPhone || (hasAmount && threat))) {
          span = MessageSpan(verbSpan.start, sentence.end);
        }
      }
      var ordinary = false;
      if (span == null &&
          verb != null &&
          hasAmount &&
          _ordinaryFees.hasMatch(text) &&
          !c.isNegated(
            MessageSpan(
              sentence.start + verb.start,
              (sentence.start + verb.end + 15).clamp(0, sentence.end),
            ),
          )) {
        span = MessageSpan(sentence.start, sentence.end);
        ordinary = true;
      }
      if (span == null && fees != null && hasAmount) {
        final feeSpan = MessageSpan(
          sentence.start + fees.start,
          sentence.start + fees.end,
        );
        if (!c.isNegated(feeSpan)) {
          span = MessageSpan(sentence.start, sentence.end);
        }
      }
      if (span == null) continue;
      c.add(
        MessageSignalCodes.paymentRequest,
        ordinary ? Severity.low : Severity.medium,
        ordinary ? Confidence.low : Confidence.medium,
        ordinary
            ? 'Le message demande un paiement. Payez seulement par les canaux '
                  'officiels, après avoir vérifié la demande.'
            : 'Le message demande de payer ou d’envoyer de l’argent pour '
                  'recevoir ou débloquer quelque chose : c’est le principe des '
                  'arnaques aux frais anticipés.',
        _trim(c.text, span),
      );
    }
  }

  /// Faux proche (variante locale très répandue) : « c'est moi, j'ai
  /// changé de numéro… je suis à l'hôpital… aide-moi avec 15 000 F ». Une
  /// demande d'argent familière n'est qu'un indice faible ; avec un
  /// changement de numéro (ou un téléphone emprunté), c'est un indice fort ;
  /// avec le récit d'une difficulté, un indice moyen. Les mises en garde
  /// et les hypothèses (« si quelqu'un vous dit qu'il a changé de
  /// numéro… ») ne comptent pas.
  void _fakeRelative(_Context c) {
    List<MessageSpan> found(List<PhrasePattern> patterns) => [
      for (final pattern in patterns)
        for (final match in pattern.regex.allMatches(c.text))
          if (MessageSpan(match.start, match.end) case final span
              when !c.isNegated(span) && !c.isWarningOrHypothetical(span))
            span,
    ];
    final numbers = found(dictionary.numberChanges);
    final stories = found(dictionary.distressStories);
    final payments = [
      for (final o in c.occurrences(MessageSignalCodes.paymentRequest))
        c.message.folded.toFolded(o.span.start),
    ];
    final asks = <MessageSpan>[];
    for (final span in found(dictionary.moneyAsks)) {
      final sentence = c.message.sentenceAt(span.start);
      if (asks.any(sentence.contains)) continue;
      final text = sentence.of(c.text);
      final original = c.message.folded.toOriginal(
        sentence.start,
        sentence.end,
      );
      final money =
          grammar.moneyWords.hasMatch(text) ||
          c.extraction.amounts.any((a) => original.contains(a.span)) ||
          _bareSum(c, sentence);
      if (!money) continue;
      asks.add(MessageSpan(span.start, sentence.end));
    }
    // Les demandes de paiement déjà relevées comptent aussi.
    final allAsks = [
      ...asks,
      for (final start in payments) c.message.sentenceAt(start),
    ];
    for (final span in numbers) {
      c.add(
        MessageSignalCodes.newNumber,
        Severity.low,
        Confidence.low,
        'Le message dit venir d’une personne qui a changé de numéro ou de '
        'téléphone. Rien ne prouve que c’est bien elle.',
        span,
      );
    }
    if (allAsks.isEmpty) return;
    for (final span in stories) {
      c.add(
        MessageSignalCodes.distress,
        Severity.low,
        Confidence.low,
        'Le message raconte une difficulté (hôpital, accident, blocage…) '
        'avant de demander de l’argent : une histoire qui émeut pousse à '
        'agir sans vérifier.',
        span,
      );
    }
    for (final span in allAsks) {
      if (numbers.isNotEmpty) {
        c.add(
          MessageSignalCodes.fakeRelative,
          Severity.high,
          Confidence.medium,
          'Une personne qui dit avoir changé de numéro (ou écrire avec le '
          'téléphone d’un autre) demande de l’argent : c’est l’arnaque du '
          'faux proche. Appelez-la sur son numéro habituel avant d’envoyer '
          'quoi que ce soit.',
          _trim(c.text, span),
        );
      } else if (asks.contains(span)) {
        c.add(
          MessageSignalCodes.moneyAsk,
          stories.isEmpty ? Severity.low : Severity.medium,
          stories.isEmpty ? Confidence.low : Confidence.medium,
          stories.isEmpty
              ? 'Le message demande de l’argent. Avant d’envoyer, vérifiez '
                    'par un appel que la demande vient bien de la personne.'
              : 'Le message demande de l’argent en racontant une difficulté. '
                    'Appelez la personne, ou un proche commun, avant '
                    'd’envoyer quoi que ce soit.',
          _trim(c.text, span),
        );
      }
    }
  }

  /// Somme écrite sans devise dans [sentence] (« envoie-moi 5000 ») :
  /// nombre de 3 à 7 chiffres, avec ou sans espace des milliers, qui n'est
  /// ni un numéro de téléphone ni une heure.
  bool _bareSum(_Context c, MessageSpan sentence) {
    for (final match in _sum.allMatches(sentence.of(c.text))) {
      final start = c.message.folded
          .toOriginal(sentence.start + match.start, sentence.start + match.end)
          .start;
      final inPhone = c.extraction.phoneNumbers.any(
        (p) => p.span.start <= start && start < p.span.end,
      );
      if (!inPhone) return true;
    }
    return false;
  }

  static final _sum = RegExp(
    r'(?<![\d:h])(?:\d{1,3}(?:[ .]\d{3}){1,2}|\d{3,7})(?![\d:])',
  );

  void _offChannelRules(_Context c) {
    for (final match in _offChannel.allMatches(c.text)) {
      final span = MessageSpan(match.start, match.end);
      if (c.isNegated(span)) continue;
      c.add(
        MessageSignalCodes.offChannel,
        Severity.medium,
        Confidence.medium,
        'Le message invite à poursuivre sur une messagerie privée, hors des '
        'canaux officiels, où personne ne peut vérifier l’interlocuteur.',
        span,
      );
    }
    for (final phone in c.extraction.phoneNumbers) {
      final foldedStart = c.message.folded.toFolded(phone.span.start);
      final sentence = c.message.sentenceAt(foldedStart);
      final before = c.text.substring(sentence.start, foldedStart);
      final contact = _contact.allMatches(before).lastOrNull;
      if (contact == null) continue;
      final span = MessageSpan(
        sentence.start + contact.start,
        c.message.folded.toFolded(phone.span.end),
      );
      if (c.isNegated(span)) continue;
      c.add(
        MessageSignalCodes.callNumber,
        Severity.low,
        Confidence.low,
        'Le message invite à appeler ou contacter un numéro. Utilisez plutôt '
        'le numéro officiel que vous connaissez déjà.',
        span,
      );
    }
  }

  void _linkRules(_Context c) {
    final linkSpans = [
      for (final link in c.extraction.links)
        MessageSpan(
          c.message.folded.toFolded(link.span.start),
          c.message.folded.toFolded(link.span.end),
        ),
    ];
    for (final (i, link) in c.extraction.links.indexed) {
      if (link.isDefanged) {
        c.add(
          MessageSignalCodes.defangedLink,
          Severity.info,
          Confidence.high,
          'Un lien est écrit sous une forme déguisée (hxxp, [.]…). Les '
          'messages de mise en garde le font pour le neutraliser ; '
          'SafeLink l’analyse sous sa forme réelle.',
          linkSpans[i],
        );
      }
    }
    for (final (i, link) in c.extraction.links.indexed) {
      if (link.isDefanged) continue;
      final sentence = c.message.sentenceAt(linkSpans[i].start);
      final before = c.text.substring(sentence.start, linkSpans[i].start);
      final action = _linkAction.allMatches(before).lastOrNull;
      if (action == null) continue;
      final span = MessageSpan(sentence.start + action.start, linkSpans[i].end);
      if (c.isNegated(span)) continue;
      c.add(
        MessageSignalCodes.linkAction,
        Severity.low,
        Confidence.low,
        'Le message demande d’agir sur un lien (cliquer, confirmer, '
        'réactiver…). Passez plutôt par l’application ou le site officiel '
        'que vous connaissez.',
        span,
      );
    }
    final textWithoutLinks = StringBuffer();
    var last = 0;
    for (final span in linkSpans) {
      textWithoutLinks
        ..write(c.text.substring(last, span.start))
        ..write(' ');
      last = span.end;
    }
    textWithoutLinks.write(c.text.substring(last));
    final cited = brandMatcher.brandsMentionedIn(textWithoutLinks.toString());
    if (cited.isEmpty) return;
    for (final (i, link) in c.extraction.links.indexed) {
      // Un lien déguisé ne se clique pas : il vient d'une mise en garde.
      if (link.isDefanged) continue;
      final parsed = _parser.parse(link.url);
      if (parsed is! ParsedUrl) continue;
      final registrable = parsed.registrableDomain ?? parsed.host;
      if (cited.any((brand) => brand.domains.contains(registrable))) continue;
      final names = (cited.map((b) => b.name).toList()..sort()).join(', ');
      c.add(
        MessageSignalCodes.linkBrandMismatch,
        Severity.medium,
        Confidence.medium,
        'Le message cite $names, mais le lien mène à $registrable, qui '
        'n’est pas un domaine officiel connu de SafeLink pour cette '
        'marque.',
        linkSpans[i],
      );
    }
  }

  /// Fausse alerte de virus : l'appareil serait piraté ou infecté (indice
  /// moyen) ; avec un ordre de le « nettoyer » (supprimer les virus,
  /// installer un antivirus, appeler un « support »), indice fort. Une
  /// mise en garde (« méfiez-vous des fausses alertes… ») ne compte pas.
  void _fakeAlert(_Context c) {
    List<MessageSpan> found(List<PhrasePattern> patterns) => [
      for (final pattern in patterns)
        for (final match in pattern.regex.allMatches(c.text))
          if (MessageSpan(match.start, match.end) case final span
              when !c.isNegated(span) &&
                  !_aboutFakeAlerts(c, span) &&
                  (!pattern.addressed ||
                      grammar.addressee.hasMatch(
                        c.message.sentenceAt(span.start).of(c.text),
                      )))
            span,
    ];
    final claims = found(dictionary.infectionClaims);
    if (claims.isEmpty) return;
    final actions = found(dictionary.cleanupActions);
    if (actions.isEmpty) {
      for (final span in claims) {
        c.add(
          MessageSignalCodes.fakeAlert,
          Severity.medium,
          Confidence.medium,
          'Le message affirme que votre téléphone est piraté ou infecté. Un '
          'message ou une page web ne peut pas le savoir : c’est le procédé '
          'des fausses alertes de virus.',
          span,
        );
      }
      return;
    }
    for (final span in [...claims, ...actions]) {
      c.add(
        MessageSignalCodes.fakeAlert,
        Severity.high,
        Confidence.high,
        'Fausse alerte de virus : le message affirme que votre téléphone est '
        'piraté et demande d’agir tout de suite (supprimer des virus, '
        'installer une appli, appeler un « support »). Les vraies alertes '
        'viennent des réglages du téléphone, jamais d’un message ou d’une '
        'page web.',
        span,
      );
    }
  }

  /// Mise en garde contre les fausses alertes, juste avant [span] :
  /// « méfiez-vous des pages qui disent que votre téléphone est infecté ».
  /// Seulement les mots de la mise en garde, et seulement tout près : une
  /// fausse alerte commence souvent par « Attention ! ».
  bool _aboutFakeAlerts(_Context c, MessageSpan span) {
    final start = span.start > 80 ? span.start - 80 : 0;
    return _fakeAlertWarning.hasMatch(c.text.substring(start, span.end));
  }

  static final _fakeAlertWarning = RegExp(
    r'(?<![a-z])(?:arnaque\w*|escroc\w*|mefie[rz]?\w*|fausses? '
    '(?:alertes?|messages?|pages?|notifications?)|scams?|scammers?|'
    'beware|fake (?:alerts?|messages?|pages?|warnings?))(?![a-z])',
  );

  void _impersonation(_Context c) {
    final names = <String>{
      for (final brand in brandMatcher.brandsMentionedIn(c.text)) brand.name,
    };
    MessageSpan? first;
    for (final pattern in dictionary.impersonations) {
      final match = pattern.regex.firstMatch(c.text);
      if (match == null) continue;
      final span = MessageSpan(match.start, match.end);
      if (first == null || span.start < first.start) first = span;
    }
    if (first == null && names.isEmpty) return;
    final cited = names.isEmpty
        ? 'un organisme'
        : (names.toList()..sort()).join(', ');
    c.add(
      MessageSignalCodes.impersonation,
      Severity.low,
      Confidence.low,
      'Le message se présente comme venant de $cited. Ce nom n’est pas une '
      'preuve : n’importe qui peut l’écrire.',
      first ?? _firstBrandSpan(c, names),
    );
  }

  /// Numéro à contacter ou à payer qui n'est pas de l'opérateur dont le
  /// message se réclame : « numéro Moov ordinaire, pas un service
  /// d'Orange », ou numéro étranger.
  void _phoneRules(_Context c) {
    final claimed = {
      for (final MapEntry(key: operator, value: claim)
          in _operatorClaims.entries)
        if (claim.hasMatch(c.text)) operator,
    };
    if (claimed.isEmpty) return;
    final names = [
      for (final operator in PhoneOperator.values)
        if (claimed.contains(operator)) _of(operator.name),
    ].join(' et ');
    for (final phone in c.extraction.phoneNumbers) {
      final info = _phones.describe(phone.digits);
      final String reason;
      switch (info) {
        case PhoneNumberInfo(kind: PhoneNumberKind.mobile, :final operator?)
            when !claimed.contains(operator):
          reason =
              'Le message se réclame $names, mais donne un numéro '
              '${operator.shortName} ordinaire (${info.masked}) : ce n’est '
              'pas un service $names.';
        case PhoneNumberInfo(kind: PhoneNumberKind.foreign, :final country):
          final where = country == null ? '' : ', $country';
          reason =
              'Le message se réclame $names, mais donne un numéro étranger '
              '(${info.masked}$where) : ce n’est pas un service $names au '
              'Burkina Faso.';
        default:
          continue;
      }
      final foldedStart = c.message.folded.toFolded(phone.span.start);
      final sentence = c.message.sentenceAt(foldedStart);
      final before = c.text.substring(sentence.start, foldedStart);
      // Seulement un numéro à contacter ou à qui payer : un numéro cité
      // (« reçu du … ») ne dit rien du service.
      final verbs = [
        ?_contact.allMatches(before).lastOrNull,
        ?_paymentVerb.allMatches(before).lastOrNull,
      ];
      if (verbs.isEmpty) continue;
      final verb = verbs.reduce((a, b) => a.start > b.start ? a : b);
      final span = MessageSpan(
        sentence.start + verb.start,
        c.message.folded.toFolded(phone.span.end),
      );
      if (c.isNegated(span)) continue;
      c.add(
        MessageSignalCodes.phoneBrandMismatch,
        Severity.medium,
        Confidence.medium,
        reason,
        span,
      );
    }
  }

  /// Le message se réclame de l'opérateur : son nom en en-tête (« Orange : »,
  /// « ORANGE PROMO : », « Moov Money : ») ou après « service », « agent »,
  /// « conseiller », « de la part de »… Un nom cité comme moyen de paiement
  /// (« par Orange Money », « sur ton Orange Money ») ne compte pas.
  late final Map<PhoneOperator, RegExp> _operatorClaims = {
    for (final operator in PhoneOperator.values)
      if (_operatorWords(operator) case final words?)
        operator: RegExp(
          r'(?:^|\n)[^:\n]{0,30}(?<![a-z])(?:'
          '$words'
          r')(?![a-z])[^:\n]{0,30}:'
          '|${grammar.agentClaim(words)}',
        ),
  };

  /// Mots qui désignent l'opérateur (`tokens` de sa marque de référence).
  String? _operatorWords(PhoneOperator operator) {
    for (final brand in brandMatcher.registry.brands) {
      if (brand.id == operator.brandId && brand.tokens.isNotEmpty) {
        return brand.tokens.map(RegExp.escape).join('|');
      }
    }
    return null;
  }

  /// « d’Orange », « de Moov Africa ».
  static String _of(String name) =>
      RegExp('^[AEIOUYÉÈaeiouy]').hasMatch(name) ? 'd’$name' : 'de $name';

  static const _phones = PhoneNumberDescriber();

  MessageSpan _firstBrandSpan(_Context c, Set<String> names) {
    for (final sentence in c.message.sentences) {
      final text = sentence.of(c.text);
      final mentioned = brandMatcher.brandsMentionedIn(text);
      if (mentioned.isEmpty) continue;
      // Le mot qui nomme la marque, plutôt que toute la phrase : un texte
      // lu sur une capture n'a souvent ni point ni retour à la ligne, et
      // sa « phrase » couvrirait tout l'écran.
      for (final word in _brandWord.allMatches(text)) {
        if (brandMatcher.brandsMentionedIn(word[0]!).isNotEmpty) {
          return MessageSpan(
            sentence.start + word.start,
            sentence.start + word.end,
          );
        }
      }
      return sentence;
    }
    return MessageSpan(0, c.text.length);
  }

  /// Mot, avec les signes qui tiennent un nom de marque d'un seul tenant
  /// (`MTN-MoMo`, `orange.bf`).
  static final _brandWord = RegExp(
    r"[\p{L}\p{N}][\p{L}\p{N}\p{M}'’._-]*",
    unicode: true,
  );

  void _patterns(
    _Context c,
    List<PhrasePattern> patterns,
    String code,
    Severity severity,
    Confidence confidence,
    String reason,
  ) {
    for (final pattern in patterns) {
      for (final match in pattern.regex.allMatches(c.text)) {
        final span = MessageSpan(match.start, match.end);
        if (c.isNegated(span)) continue;
        if (pattern.addressed &&
            !grammar.addressee.hasMatch(
              c.message.sentenceAt(span.start).of(c.text),
            )) {
          continue;
        }
        c.add(code, severity, confidence, reason, span);
      }
    }
  }

  static MessageSpan _trim(String text, MessageSpan span) {
    var start = span.start;
    var end = span.end;
    while (start < end && ' \n\t'.contains(text[start])) {
      start++;
    }
    while (end > start && ' \n\t'.contains(text[end - 1])) {
      end--;
    }
    return MessageSpan(start, end);
  }
}

/// Occurrence d'un indice.
typedef _Occurrence = ({
  Severity severity,
  Confidence confidence,
  String reason,
  MessageSpan span,
  bool quoted,
});

/// État d'une évaluation : regroupe les occurrences par code.
final class _Context {
  new(this.message, this.extraction, this.now, this.grammar);

  final PreparedMessage message;
  final MessageGrammar grammar;
  final MessageExtraction extraction;
  final DateTime now;

  final Map<String, List<_Occurrence>> _occurrences = {};

  String get text => message.text;

  /// Vrai si [span] est nié dans sa proposition.
  bool isNegated(MessageSpan span) => message.isNegated(span, grammar: grammar);

  /// Occurrences déjà relevées de [code].
  List<_Occurrence> occurrences(String code) => _occurrences[code] ?? const [];

  bool isWarning(MessageSpan span) =>
      grammar.warningContext.hasMatch(message.sentenceAt(span.start).of(text));

  bool isWarningOrHypothetical(MessageSpan span) {
    final sentence = message.sentenceAt(span.start);
    final clause = text.substring(message.clauseStart(span.start), span.end);
    return grammar.warningContext.hasMatch(sentence.of(text)) ||
        grammar.hypothetical.hasMatch(clause);
  }

  /// Ajoute une occurrence de [code] au passage replié [foldedSpan].
  void add(
    String code,
    Severity severity,
    Confidence confidence,
    String reason,
    MessageSpan foldedSpan,
  ) {
    (_occurrences[code] ??= []).add((
      severity: severity,
      confidence: confidence,
      reason: reason,
      span: _wholeWords(
        message.folded.toOriginal(foldedSpan.start, foldedSpan.end),
      ),
      quoted: message.isQuoted(foldedSpan),
    ));
  }

  static final _wordChar = RegExp(r'[\p{L}\p{N}\p{M}]', unicode: true);

  /// Somme écrite après un chiffre : groupes de milliers et devise.
  static final _amountTail = RegExp(
    r'(?:[ \u00A0\u202F.,]\d+)*(?:[ \u00A0\u202F]?(?:FCFA|F CFA|CFA|francs?|F)'
    r'(?![\p{L}\p{N}]))?',
    unicode: true,
    caseSensitive: false,
  );

  /// Étend [span] aux mots entiers, et à toute la somme quand il s'arrête
  /// sur un chiffre : l'extrait affiché ne coupe jamais un mot ni un
  /// montant (« gagné 500 000 FCFA » plutôt que « gagné 5 »).
  MessageSpan _wholeWords(MessageSpan span) {
    final text = message.original;
    var start = span.start;
    var end = span.end;
    bool isWord(int i) => _wordChar.hasMatch(text[i]);
    while (start > 0 && isWord(start - 1) && isWord(start)) {
      start--;
    }
    while (end < text.length && end > start && isWord(end - 1) && isWord(end)) {
      end++;
    }
    if (end > start && RegExp(r'\d').hasMatch(text[end - 1])) {
      final tail = _amountTail.matchAsPrefix(text, end);
      if (tail != null) end = tail.end;
    }
    return MessageSpan(start, end);
  }

  /// Un indice par code : l'occurrence hors citation la plus grave fixe la
  /// gravité et l'extrait ; tous les passages sont gardés pour le
  /// surlignage.
  List<MessageFinding> build() => [
    for (final MapEntry(key: code, value: occurrences) in _occurrences.entries)
      _finding(code, occurrences),
  ];

  MessageFinding _finding(String code, List<_Occurrence> occurrences) {
    final best = occurrences.reduce((a, b) {
      if (a.quoted != b.quoted) return a.quoted ? b : a;
      return b.severity.index > a.severity.index ? b : a;
    });
    final quoted = best.quoted;
    var evidence = MessageRedaction.redact(
      message,
      extraction,
      best.span,
    ).replaceAll(RegExp(r'\s+'), ' ').trim();
    if (evidence.length > RiskSignal.maxEvidenceLength) {
      evidence = '${evidence.substring(0, RiskSignal.maxEvidenceLength - 1)}…';
    }
    return MessageFinding(
      signal: RiskSignal(
        code: code,
        severity: quoted && best.severity != Severity.info
            ? Severity.low
            : best.severity,
        confidence: quoted ? Confidence.low : best.confidence,
        reason: quoted
            ? '${best.reason} Ce passage est cité : il compte moins.'
            : best.reason,
        source: SignalSource.messageRule,
        detectedAt: now,
        evidence: evidence.isEmpty ? null : evidence,
      ),
      category: MessageSignalCodes.categories[code]!,
      spans: [for (final o in occurrences) o.span],
      spanSeverities: [
        for (final o in occurrences)
          if (o.quoted && o.severity != Severity.info)
            Severity.low
          else
            o.severity,
      ],
      quoted: quoted,
    );
  }
}
