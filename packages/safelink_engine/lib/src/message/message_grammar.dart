// Les motifs sont des expressions régulières coupées sur plusieurs lignes :
// les chaînes adjacentes s'y collent sans espace, volontairement.
// ignore_for_file: missing_whitespace_between_adjacent_strings

/// Langue dont les règles analysent un message.
enum MessageLanguage {
  /// Français : langue principale, règles les plus complètes.
  french('fr'),

  /// Anglais : offres d'emploi, cryptomonnaies, héritages, colis…
  english('en');

  new(this.code);

  /// Code ISO 639-1.
  final String code;
}

/// Mots-outils d'une langue, sur le texte replié (minuscules, sans
/// accents, apostrophes droites) : négations, pronoms, tournures
/// hypothétiques ou de mise en garde. Ils complètent le dictionnaire des
/// expressions recherchées.
final class MessageGrammar {
  /// Crée une grammaire.
  new({
    required this.language,
    required this.negation,
    required this.emphaticNegation,
    required this.conditionalNegation,
    required this.warningContext,
    required this.hypothetical,
    required this.addressee,
    required this.askingVerb,
    required this.credentialPronouns,
    required this.purposeIntro,
    required this.noFees,
    required this.inherentlyMonetary,
    required this.moneyWords,
    required this.agentClaim,
  });

  /// Langue décrite.
  final MessageLanguage language;

  /// Négation : « ne… pas », « jamais », « not », « never »…
  final RegExp negation;

  /// Tournures négatives qui renforcent un ordre au lieu de l'annuler :
  /// « n'hésitez pas », « don't miss ».
  final RegExp emphaticNegation;

  /// Négation dans une condition, qui n'annule pas la demande : « si vous
  /// ne payez pas », « if you don't pay ».
  final RegExp conditionalNegation;

  /// Mots d'une mise en garde : « arnaque », « attention », « scam »…
  final RegExp warningContext;

  /// Tournures hypothétiques : « si quelqu'un vous demande… ».
  final RegExp hypothetical;

  /// Pronoms qui s'adressent au destinataire.
  final RegExp addressee;

  /// Verbes qui demandent sans transmettre (« demander », « ask ») : ils
  /// décrivent souvent une arnaque dans une mise en garde.
  final RegExp askingVerb;

  /// Pronoms après un verbe de transmission, quand le secret est nommé
  /// avant : « le code reçu, envoie-le moi », « the code, send it to me ».
  final String credentialPronouns;

  /// Introduction du but d'un paiement : « pour », « to », « for ».
  final String purposeIntro;

  /// Frais écartés : « sans frais », « free of charge ».
  final RegExp noFees;

  /// Verbes qui désignent toujours un paiement.
  final RegExp inherentlyMonetary;

  /// Mots qui désignent de l'argent.
  final RegExp moneyWords;

  /// Tournure par laquelle un message se réclame d'un opérateur, à partir
  /// des mots qui le désignent : « service client Orange », « Orange
  /// customer care ».
  final String Function(String operatorWords) agentClaim;

  /// Grammaire du français, y compris en style SMS.
  static final MessageGrammar french = MessageGrammar(
    language: MessageLanguage.french,
    negation: RegExp(
      // « n' » est suivi d'une lettre (« n'envoyez ») ; les autres mots sont
      // entiers. « sans » n'est pas retenu : « prêt sans intérêt » n'annule
      // rien ; « sans frais » est traité par la règle de paiement.
      "(?<![a-z])(?:n'|(?:ne|jamais|aucun|aucune|nul|nulle|pas|rien|ni)"
      '(?![a-z]))',
    ),
    emphaticNegation: RegExp(
      r"n'(oubliez|oublie|hesitez|hesite)\s+pas|ne\s+(tardez|tarde|manquez|"
      r'manque|ratez|rate)\s+pas',
    ),
    conditionalNegation: RegExp(r'(?<![a-z])(si|sinon)\s+(vous|tu)\s+n'),
    warningContext: RegExp(
      r'(?<![a-z])(?:arnaque\w*|escroc\w*|fraude\w*|fraudeur\w*|attention|'
      r'mefie\w*|prudence|vigilan\w*|jamais)(?![a-z])',
    ),
    hypothetical: RegExp(
      "(?<![a-z])(?:si|s'il|s'ils|quand|lorsque|lorsqu)(?![a-z])",
    ),
    addressee: RegExp(
      '(?<![a-z])(?:vous|votre|vos|tu|ton|ta|tes|toi)(?![a-z])',
    ),
    askingVerb: RegExp('^demand'),
    credentialPronouns: '[- ](?:le|la|les|nous|moi|lui|leur)',
    purposeIntro: 'pour (?:les? |la )?',
    noFees: RegExp(
      '(?<![a-z])(?:sans|aucun|aucuns|pas de|zero) (?:frais|taxes?|caution)',
    ),
    inherentlyMonetary: RegExp('^(?:pay|regl|vers|depos|faites|faire)'),
    moneyWords: RegExp(
      '(?<![a-z])(?:argent|frais|somme|montant|credit|unites|recharge|'
      'mobile money|orange money|moov money|wave|fcfa|cfa|depot|paiement|'
      'transfert|caution|avance)(?![a-z])',
    ),
    agentClaim: (words) =>
        r'(?<![a-z])(?:service|agent|agence|equipe|conseill\w*|direction|'
        "de la part d(?:e |'))(?:[ '][a-z]+){0,2}[ ']+(?:"
        '$words'
        ')(?![a-z])',
  );

  /// Grammaire de l'anglais, y compris en style SMS (« u », « ur »).
  static final MessageGrammar english = MessageGrammar(
    language: MessageLanguage.english,
    negation: RegExp(
      // « n't » termine un mot (« don't », « won't ») ; les autres mots sont
      // entiers. « without » n'est pas retenu : « send it without delay »
      // reste un ordre.
      "(?:n't(?![a-z])|(?<![a-z])(?:not|never|no|dont|cant|wont|cannot|"
      'nobody|nothing|neither|nor)(?![a-z]))',
    ),
    emphaticNegation: RegExp(
      r"(?:don't|dont|do not)\s+(?:miss|hesitate|delay|wait|forget|"
      r'waste|lose|let)|(?:no|not)\s+later\s+than|no\s+matter|never\s+miss',
    ),
    conditionalNegation: RegExp(
      r'(?<![a-z])(?:if|unless|or|otherwise|else)\s+(?:you|u)\s+(?:do not|'
      "don't|dont|did not|didn't|fail|won't|wont|cannot|can't)",
    ),
    warningContext: RegExp(
      r'(?<![a-z])(?:scam\w*|fraud\w*|beware|be careful|caution|'
      r'vigilan\w*|never)(?![a-z])',
    ),
    hypothetical: RegExp(
      '(?<![a-z])(?:if|when|whenever|in case|should (?:anyone|someone|'
      'somebody))(?![a-z])',
    ),
    addressee: RegExp('(?<![a-z])(?:you|your|yours|yourself|u|ur)(?![a-z])'),
    askingVerb: RegExp('^(?:ask|request)'),
    credentialPronouns: ' (?:it|them|to me|to us|back)',
    purposeIntro: '(?:to|for|in order to) (?:the |your |ur |my )?',
    noFees: RegExp(
      '(?<![a-z])(?:no|free of|zero|without any|without) '
      '(?:fees?|charges?|tax|taxes|deposit|payment)',
    ),
    inherentlyMonetary: RegExp('^(?:pay|deposit|wire|remit|make)'),
    moneyWords: RegExp(
      r'(?:\$|€|(?<![a-z])(?:money|cash|fees?|charges?|amount|sum|credit|'
      'airtime|top ?up|mobile money|orange money|moov money|wave|fcfa|cfa|'
      'xof|usd|dollars?|euros?|eur|btc|bitcoin|usdt|crypto|deposit|'
      'payment|transfer|funds?)(?![a-z]))',
    ),
    agentClaim: (words) =>
        '(?<![a-z])(?:'
        '$words'
        ')(?:[ ][a-z]+){0,1} (?:agent|agency|team|staff|officer|advis[eo]r|'
        'support|customer (?:care|service|support)|service|department|'
        'management)(?![a-z])|(?<![a-z])on behalf of (?:the )?(?:'
        '$words'
        ')(?![a-z])',
  );
}
