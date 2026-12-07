// Les motifs sont des expressions régulières coupées sur plusieurs lignes :
// les chaînes adjacentes s'y collent sans espace, volontairement.
// ignore_for_file: missing_whitespace_between_adjacent_strings

import 'package:meta/meta.dart';
import 'package:safelink_engine/src/message/message_grammar.dart';

/// Catégorie d'indice dans le texte d'un message (cahier des charges,
/// F03bis), plus les variantes locales.
enum MessageSignalCategory {
  /// Demande d'identifiants, de code OTP ou PIN, de mot de passe.
  credentials,

  /// Paiement ou frais à avancer.
  payment,

  /// Gain, cadeau ou sélection inespérés.
  prize,

  /// Menace de blocage ou de suspension.
  accountThreat,

  /// Organisme, marque ou agent cité.
  impersonation,

  /// Incitation à quitter le canal officiel.
  offChannel,

  /// Urgence ou pression.
  urgency,

  /// Lien qui ne correspond pas à la marque citée, ou lien déguisé.
  deceptiveLink,

  /// Variante locale : transfert prétendument fait « par erreur ».
  mistakenTransfer,

  /// Variante locale : code USSD qui déclenche un transfert.
  ussdTransfer,

  /// Fausse alerte : téléphone « piraté » ou « infecté », à « nettoyer »
  /// tout de suite.
  fakeAlert,

  /// Variante locale : faux proche. Une personne qui dirait avoir changé
  /// de numéro, ou raconte une difficulté, demande de l'argent.
  fakeRelative,
}

/// Expression du dictionnaire : motif sur le texte replié (minuscules,
/// sans accents, apostrophes droites).
@immutable
final class PhrasePattern {
  /// Crée une expression. Avec [addressed], l'expression ne compte que si
  /// la phrase s'adresse au destinataire (« vous », « votre », « tu »…) :
  /// « grande tombola de la paroisse » n'est pas une annonce de gain.
  new(this.id, String source, {this.addressed = false})
    : regex = RegExp(source);

  /// Identifiant stable, pour les tests et la documentation.
  final String id;

  /// Vrai si la phrase doit s'adresser au destinataire.
  final bool addressed;

  /// Motif compilé.
  final RegExp regex;
}

/// Dictionnaire versionné des expressions recherchées dans les messages.
///
/// Configurable : un autre dictionnaire peut être fourni aux règles. Aucune
/// expression ne vaut preuve à elle seule ; les règles combinent les
/// indices et écartent les tournures niées ou citées.
final class MessageDictionary {
  /// Crée un dictionnaire.
  new({
    required this.version,
    required this.transmissionVerbs,
    required this.entryVerbs,
    required this.secrets,
    required this.strongSecrets,
    required this.paymentVerbs,
    required this.paymentPurposes,
    required this.scamFees,
    required this.ordinaryFees,
    required this.prizes,
    required this.selections,
    required this.accountThreats,
    required this.impersonations,
    required this.messagingApps,
    required this.contactVerbs,
    required this.urgencies,
    required this.mistakenTransfers,
    required this.returnRequests,
    required this.dialVerbs,
    required this.linkActionVerbs,
    this.infectionClaims = const [],
    this.cleanupActions = const [],
    this.numberChanges = const [],
    this.distressStories = const [],
    this.moneyAsks = const [],
    MessageGrammar? grammar,
  }) : grammar = grammar ?? MessageGrammar.french;

  /// Mots-outils de la langue du dictionnaire : négations, pronoms…
  final MessageGrammar grammar;

  /// Version du dictionnaire, citée dans les résultats.
  final String version;

  /// Verbes de transmission à une personne : envoyer, communiquer,
  /// donner…
  final String transmissionVerbs;

  /// Verbes de saisie : saisir, entrer, taper…
  final String entryVerbs;

  /// Secrets : code, PIN, OTP, mot de passe…
  final String secrets;

  /// Secrets qu'aucun service ne fait saisir dans un message : PIN, code
  /// secret, mot de passe, numéro de carte, CVV.
  final String strongSecrets;

  /// Verbes de paiement.
  final String paymentVerbs;

  /// Buts d'un paiement anticipé : recevoir, débloquer, retirer…
  final String paymentPurposes;

  /// Frais typiques des arnaques : dossier, déblocage, inscription…
  final String scamFees;

  /// Frais ordinaires (« frais de scolarité ») : une demande de paiement
  /// avec ces frais n'est qu'un indice faible, sauf combinée à un gain.
  final String ordinaryFees;

  /// Expressions de gain.
  final List<PhrasePattern> prizes;

  /// Sélection ou offre inespérée (indice faible).
  final List<PhrasePattern> selections;

  /// Menaces de blocage.
  final List<PhrasePattern> accountThreats;

  /// Organismes et agents cités.
  final List<PhrasePattern> impersonations;

  /// Messageries privées.
  final String messagingApps;

  /// Verbes de contact.
  final String contactVerbs;

  /// Expressions d'urgence.
  final List<PhrasePattern> urgencies;

  /// Transfert « par erreur ».
  final List<PhrasePattern> mistakenTransfers;

  /// Demandes de restitution.
  final String returnRequests;

  /// Verbes pour composer un code.
  final String dialVerbs;

  /// Verbes qui demandent d'agir sur un lien : cliquer, confirmer,
  /// réactiver…
  final String linkActionVerbs;

  /// Affirmations que l'appareil est piraté ou infecté (« votre téléphone a
  /// été piraté », « nous avons détecté 3 virus »).
  final List<PhrasePattern> infectionClaims;

  /// Ordres de « nettoyer » : supprimer les virus, installer un antivirus,
  /// appeler un « support ».
  final List<PhrasePattern> cleanupActions;

  /// La personne dirait avoir changé de numéro ou de téléphone, ou écrire
  /// depuis le téléphone d'un autre : « j'ai changé de numéro », « je
  /// t'écris avec le numéro d'un ami ».
  final List<PhrasePattern> numberChanges;

  /// Récit d'une difficulté à la première personne : « je suis à
  /// l'hôpital », « j'ai eu un accident », « je suis bloqué ».
  final List<PhrasePattern> distressStories;

  /// Demandes d'argent familières, entre proches : « aide-moi avec 15 000 »,
  /// « fais un dépôt sur ce numéro », « prête-moi 5 000 ». Elles ne comptent
  /// que si la phrase parle d'argent (somme, « argent », « dépôt »…).
  final List<PhrasePattern> moneyAsks;

  /// Dictionnaire français du MVP.
  static final MessageDictionary french = MessageDictionary(
    version: 'fr-1.2.0',
    transmissionVerbs:
        r'(?:r?envoi\w*|r?envoy\w*|communiqu\w*|donn\w*|transmet\w*|'
        r'transmis|partag\w*|dict\w*|indiqu\w*|fourni\w*|remet\w*|'
        r'demand\w*|dis|dites|dire|file|filez|faire parvenir|repond\w*|'
        r'fai\w* parvenir)',
    entryVerbs:
        r'(?:saisi\w*|entre[rz]?|entrez|tape[rz]?|inscri\w*|'
        r'renseign\w*|rempli\w*|confirm\w*|valid\w*)',
    // « code » seul, sauf les codes qui ne donnent accès à rien d'important
    // (« code du wifi », « code promo », « code postal »…).
    secrets:
        "(?:codes?(?! (?:du |de la |de l'|d')?(?:wifi|wi-fi|porte|portail|"
        'cadenas|promo|promotionnel|postal|route|couleur|vestimentaire|'
        'source|qr|barre|article|civil|penal|travail|electoral|reduction|'
        'parrainage))|code secret|code pin|pin|otp|mots? de passe|mdp|'
        'identifiants?|numero de (?:votre |ta )?carte|cvv|cvc|'
        "code (?:de |d')(?:confirmation|validation|verification|retrait|"
        'securite|transaction|activation))',
    strongSecrets:
        '(?:code secret|code pin|pin|mots? de passe|mdp|'
        'numero de (?:votre |ta )?carte|cvv|cvc)',
    paymentVerbs:
        '(?:payez|payer|paye|payes|reglez|regler|regle|versez|verser|'
        'verse|deposez|deposer|depose|envoyez|envoyer|envoie|transferez|'
        'transferer|transfere|rechargez|recharger|recharge|achetez|'
        'acheter|achete|effectuez|effectuer|faites (?:un |le )?'
        '(?:depot|transfert|versement|paiement)|faire (?:un |le )?'
        '(?:depot|transfert|versement|paiement))',
    paymentPurposes:
        '(?:recevoir|debloquer|deblocage|retirer|valider|activer|obtenir|'
        'beneficier|toucher|recuperer|liberer|finaliser|confirmer|'
        "encaisser|eviter|(?:l'|le |la |les |votre |ton |vos )?"
        '(?:enregistrement|inscription|dossier|activation|validation|'
        'traitement|ouverture|liberation|deblocage|reception|remise))',
    scamFees:
        "(?:frais (?:de |d')(?:dossier|deblocage|inscription|douane|"
        'activation|traitement|enregistrement|validation|'
        'dedouanement|liberation|ouverture|livraison|reexpedition)|'
        'taxes?|amendes?|penalites?|caution|droits de douane)',
    ordinaryFees: "(?:frais (?:de |d')[a-z]+|cotisations?|contributions?)",
    prizes: [
      PhrasePattern(
        'won',
        // Un gain suivi d'un objet ou d'une somme : « tu as gagné le match »
        // ne compte pas.
        '(?<![a-z])(?:vous avez|tu as|vous etes|tu es) (?:ete )?'
            r'(?:gagne|remporte|beneficie)[^.!?\n]{0,40}?(?:\d|(?<![a-z])'
            '(?:lot|prix|cadeau|bonus|telephone|smartphone|iphone|samsung|'
            'tecno|ordinateur|tablette|moto|voiture|millions?|somme|argent|'
            'bourse|voyage|billet|recompense|gain|credit|unites|tirage))',
      ),
      PhrasePattern(
        'winner',
        '(?<![a-z])(?:gagnant|gagnante|gagnants)(?![a-z])',
        addressed: true,
      ),
      PhrasePattern(
        'draw',
        '(?<![a-z])(?:tirage au sort|tire au sort)(?![a-z])',
        addressed: true,
      ),
      PhrasePattern(
        'lottery',
        '(?<![a-z])(?:loterie|jackpot|tombola|jeu concours)(?![a-z])',
        addressed: true,
      ),
      PhrasePattern(
        'lucky',
        '(?<![a-z])(?:heureux|heureuse|grand) (?:gagnant|beneficiaire|elu)',
      ),
      PhrasePattern(
        'multiply',
        '(?<![a-z])(?:doublez|triplez|multipliez|doubler|tripler) '
            '(?:votre|ton|vos|tes|son) (?:argent|capital|mise|investissement|'
            'gain|solde)',
      ),
      PhrasePattern('earn', r'(?<![a-z])gagnez (?:jusqu.a |plus de )?\d'),
      PhrasePattern(
        'pending_money',
        '(?<![a-z])(?:argent|fonds|paiement|transfert|remboursement|gain|'
            r'somme|\d[\d .]* ?(?:f|fcfa|francs?))(?![a-z])[^.!?\n]{0,20}?'
            'en attente',
      ),
      PhrasePattern(
        'gift',
        '(?<![a-z])(?:votre|ton|un) (?:lot|prix|cadeau|gain|bonus) '
            "(?:de|d'une valeur|vous attend|t'attend)",
      ),
    ],
    selections: [
      PhrasePattern(
        'selected',
        '(?<![a-z])(?:vous avez|tu as) ete (?:selectionne|retenu|choisi)',
      ),
      PhrasePattern(
        'windfall',
        '(?<![a-z])(?:pret|credit|subvention|bourse|aide|financement|'
            r'indemnite)(?![a-z])[^.!?\n]{0,40}?(?<![a-z])(?:accorde|'
            'approuve|octroye|debloque|attribue)',
      ),
      PhrasePattern(
        'job',
        "(?<![a-z])(?:offre d'emploi|recrutement|recrute|embauche|"
            'poste a pourvoir)(?![a-z])',
      ),
    ],
    accountThreats: [
      PhrasePattern(
        'will_be_blocked',
        '(?<![a-z])(?:compte|carte|sim|ligne|numero|puce|abonnement|acces|'
            r'wallet|portefeuille)(?![a-z])[^.!?\n]{0,40}?(?<![a-z])'
            '(?:sera|va etre|vont etre|seront|est|a ete|sont|ont ete|'
            "risque d'etre|pourrait etre) (?:temporairement |"
            'definitivement |automatiquement )?(?:suspendu|bloque|desactive|'
            'ferme|supprime|resilie|gele|restreint|coupe|perdu)(?:es?|s)?',
      ),
      PhrasePattern(
        'suspension',
        '(?<![a-z])(?:suspension|blocage|desactivation|fermeture|'
            'resiliation|suppression)(?: definitive| immediate)? '
            "(?:de|du|d') ?(?:votre|ton|ta|vos)",
      ),
      PhrasePattern(
        'warning',
        '(?<![a-z])dernier (?:avertissement|rappel)(?![a-z])',
      ),
      PhrasePattern(
        'goods_lost',
        '(?<![a-z])(?:sinon|faute de (?:paiement|quoi)|a defaut|passe ce '
            r'delai)(?![a-z])[^.!?\n]{0,40}?(?<![a-z])(?:sera|seront|va etre|'
            'vont etre) (?:vendu|saisi|detruit|confisque|renvoye|retourne|'
            'mis aux encheres)(?:es?|s)?(?![a-z])',
      ),
    ],
    infectionClaims: [
      PhrasePattern(
        'device_hacked',
        '(?<![a-z])(?:telephone|appareil|android|iphone|smartphone|mobile|'
            'portable|ordinateur|pc|navigateur|systeme|samsung|tecno|'
            r'infinix|itel|xiaomi|huawei)(?![a-z])[^.!?\n]{0,40}?(?<![a-z])'
            '(?:a ete|est|ont ete|sont|semble|semble etre|serait|peut etre|'
            'est peut-etre) (?:gravement |deja |actuellement )?(?:pirate|'
            'infecte|compromis|hacke|endommage|corrompu|contamine|attaque|'
            'espionne)(?:es?|s)?(?![a-z])',
        addressed: true,
      ),
      PhrasePattern(
        'malware_found',
        r'(?<![a-z])(?:detecte|trouve|identifie|repere|decouvert)\w*'
            r'[^.!?\n]{0,60}?(?<![a-z])(?:virus|logiciels? malveillants?|'
            'logiciels? espions?|malwares?|spywares?|chevaux de troie|'
            'cheval de troie|trojans?)(?![a-z])',
        addressed: true,
      ),
      PhrasePattern(
        'virus_count',
        r'(?<![a-z])(?:\d+|des|plusieurs) (?:virus|logiciels? malveillants?|'
            'menaces?|malwares?)(?: dangereux| graves?)? (?:ont ete |a ete |'
            r'sont |est )?(?:detecte|trouve|present)\w*',
        addressed: true,
      ),
    ],
    cleanupActions: [
      PhrasePattern(
        'remove_virus',
        '(?<![a-z])(?:supprime[rz]?|elimine[rz]?|nettoye[rz]?|nettoie|'
            'retire[rz]?|repare[rz]?|scanne[rz]?|desinfecte[rz]?|'
            r'enleve[rz]?|efface[rz]?)(?![a-z])[^.!?\n]{0,30}?(?<![a-z])'
            '(?:virus|logiciels? malveillants?|malwares?|menaces?|'
            'infections?|logiciels? espions?)(?![a-z])',
      ),
      PhrasePattern(
        'install_cleaner',
        '(?<![a-z])(?:installe[rz]?|telecharge[rz]?|active[rz]?|'
            r'mettez a jour|mettre a jour)(?![a-z])[^.!?\n]{0,30}?'
            '(?<![a-z])(?:antivirus|anti-virus|nettoyeur|cleaner|'
            '(?:application|appli) de (?:securite|protection))(?![a-z])',
      ),
      PhrasePattern(
        'call_support',
        '(?<![a-z])(?:appele[rz]?|contacte[rz]?|composez|joignez)(?![a-z])'
            r'[^.!?\n]{0,30}?(?<![a-z])(?:support|assistance|technicien|'
            'service technique|equipe de securite|microsoft|google|apple)'
            '(?![a-z])',
      ),
    ],
    impersonations: [
      PhrasePattern(
        'customer_service',
        '(?<![a-z])(?:service client|service clientele|service technique|'
            'support technique|equipe de securite|service de securite|'
            'cellule de securite)(?![a-z])',
      ),
      PhrasePattern(
        'agent',
        '(?<![a-z])(?:agent|conseiller|technicien|responsable|directeur) '
            "(?:de |d'|du )?(?:orange|moov|telecel|wave|coris|ecobank|"
            "la banque|votre banque|l'operateur|votre operateur|"
            '(?:service|cellule) )',
      ),
      PhrasePattern(
        'bank',
        '(?<![a-z])(?:votre|ta) (?:banque|operateur|agence)(?![a-z])',
      ),
      PhrasePattern(
        'authority',
        '(?<![a-z])(?:police|gendarmerie|douanes?|tresor public|'
            'impots|direction generale|ministere|presidence|interpol|'
            'tribunal|huissier|la poste|sonapost)(?![a-z])',
      ),
    ],
    messagingApps:
        '(?:whatsapp|telegram|messenger|signal|imo|viber|'
        'en prive|inbox|en mp|par mp|en dm)',
    contactVerbs:
        r'(?:ecri\w*|contact\w*|rejoi\w*|ajout\w*|parl\w*|discut\w*|'
        r'appel\w*|joign\w*|rappel\w*|ecrivez|ecris|bip\w*|'
        r'envoy\w* (?:un |moi un |nous un )?(?:message|sms|vocal))',
    urgencies: [
      PhrasePattern(
        'urgent',
        '(?<![a-z])(?:urgent|urgente|urgence|urgemment)(?![a-z])',
      ),
      PhrasePattern(
        'deadline',
        '(?<![a-z])(?:dernier delai|derniere chance|sans delai|vite|'
            'immediatement|au plus vite|des maintenant|tout de suite|'
            'dans les plus brefs delais)(?![a-z])',
      ),
      PhrasePattern(
        'countdown',
        r'(?<![a-z])(?:sous|dans les|dans|avant) \d{1,3} ?'
            '(?:h|heures?|minutes?|min|mn|jours?)(?![a-z])',
      ),
      PhrasePattern(
        'tonight',
        '(?<![a-z])(?:avant (?:ce soir|minuit|demain|la fin de la '
            "journee)|aujourd'hui (?:seulement|uniquement)|expire "
            "(?:aujourd'hui|ce soir|bientot|dans))(?![a-z])",
      ),
    ],
    mistakenTransfers: [
      PhrasePattern(
        'by_mistake',
        '(?<![a-z])(?:envoye|transfere|depose|verse|fait (?:un |le )?'
            '(?:depot|transfert)|recu|envoi|transfert|depot)(?![a-z])'
            r'[^.!?\n]{0,50}?(?<![a-z])par (?:erreur|megarde|accident)',
      ),
      PhrasePattern(
        'wrong_number',
        '(?<![a-z])(?:erreur de (?:numero|transfert|transaction|'
            'destinataire)|trompe(?:e)? de numero|mauvais numero)(?![a-z])',
      ),
    ],
    returnRequests:
        r'(?:r?envoy\w*|r?envoi\w*|rembours\w*|retourn\w*|restitu\w*|'
        r'rend\w*|revers\w*|renvoy\w*)',
    dialVerbs:
        r'(?:compos\w*|tape[rz]?|tapez|fai\w*|saisi\w*|entre[rz]?|'
        'lance[rz]?|valide[rz]?)',
    linkActionVerbs:
        '(?:cliquez|clique|cliquer|confirmez|validez|connectez-vous|'
        'connecte-toi|mettez a jour|verifiez|reactivez|suivez|'
        'rendez-vous|accedez|recuperez|reclamez|payez|inscrivez-vous|'
        'telechargez|installez|ouvrez|activez|completez|renseignez)',
    numberChanges: [
      PhrasePattern(
        'changed_number',
        "(?<![a-z])(?:j'?ai|je viens de|on m'a) (?:change|changer|perdu|"
            'casse|vole|bloque)r? (?:de |mon |ma )?(?:numero|num|puce|'
            'telephone|portable|tel|phone|carte sim|sim)(?![a-z])',
      ),
      PhrasePattern(
        'new_number',
        '(?<![a-z])(?:mon|ma|c.est|voici) (?:nouveau|nouvelle|new) '
            '(?:numero|num|puce|contact|telephone)(?![a-z])',
      ),
      PhrasePattern(
        'borrowed_phone',
        '(?<![a-z])(?:numero|num|telephone|portable|phone|tel|puce) '
            "(?:d'un|d'une|de mon|de ma|de) (?:ami|amie|pote|frere|soeur|"
            "collegue|voisin|voisine|camarade|quelqu'un|emprunt|"
            'infirmier|infirmiere|docteur|medecin|policier)(?![a-z])',
      ),
      PhrasePattern(
        'broken_phone',
        '(?<![a-z])(?:mon|ma) (?:telephone|portable|phone|tel|puce|ecran) '
            "(?:est |a |s'est |s est )?(?:ete )?(?:gate|gates|casse|"
            'tombe en panne|en panne|perdu|vole|bloque|endommage|'
            'mort|eteint)(?![a-z])',
      ),
    ],
    distressStories: [
      PhrasePattern(
        'in_trouble',
        "(?<![a-z])(?:je suis|suis|j'?ai ete|on est|nous sommes) "
            "(?:a l'hopital|hospitalise|hospitalisee|malade|bloque|bloquee|"
            'coince|coincee|arrete|arretee|en garde a vue|en prison|au '
            'commissariat|en panne|en difficulte|dans (?:un |le )?probleme|'
            'en danger|accidente|accidentee|agresse|agressee|'
            'perdu|perdue|a la frontiere|a la douane)(?![a-z])',
      ),
      PhrasePattern(
        'accident',
        "(?<![a-z])(?:j'?ai|on a|nous avons) (?:eu|fait) (?:un |une )?"
            '(?:accident|probleme|souci|panne|operation|urgence)(?![a-z])',
      ),
      PhrasePattern(
        'need_help',
        "(?<![a-z])(?:j'?ai besoin|aide[- ]moi|aidez[- ]moi|sauve[- ]moi|"
            'sauvez[- ]moi|depanne[- ]moi|depannez[- ]moi)(?![a-z])',
      ),
    ],
    moneyAsks: [
      PhrasePattern(
        'help_me_with',
        '(?<![a-z])(?:aide|aidez|depanne|depannez|soutiens|soutenez)'
            '[- ]moi (?:avec|de|par|en)(?![a-z])',
      ),
      PhrasePattern(
        'lend_me',
        '(?<![a-z])(?:prete|pretez|avance|avancez|envoie|envoyez|envoi|'
            'donne|donnez|mets|mettez|transfere|transferez|recharge|'
            'rechargez|fais|faites|fait|depose|deposez)[- ](?:moi|nous)'
            '(?![a-z])',
      ),
      PhrasePattern(
        'make_deposit',
        '(?<![a-z])(?:fais|fait|faites|faire)(?: moi| nous)? (?:un |une |le |'
            'mon |vite un )?(?:depot|transfert|envoi|retrait|versement|'
            'recharge)(?![a-z])',
      ),
      PhrasePattern(
        'to_this_number',
        '(?<![a-z])(?:envoie|envoyez|envoi|depose|deposez|transfere|'
            'transferez|verse|versez|mets|mettez|recharge|rechargez)'
            r'(?![a-z])[^.!?\n]{0,40}?(?<![a-z])(?:sur|a|au|dans) (?:ce|cet|'
            'mon|le|notre|son) (?:nouveau )?(?:numero|num|compte|puce)'
            '(?![a-z])',
      ),
    ],
  );

  /// Dictionnaire anglais : arnaques aux codes, faux gains et héritages,
  /// offres d'emploi, placements en cryptomonnaie, colis bloqués.
  static final MessageDictionary english = MessageDictionary(
    version: 'en-1.2.0',
    grammar: MessageGrammar.english,
    // « send you » décrit l'envoi d'un code au destinataire, pas une
    // demande : « we will send you a code ».
    transmissionVerbs:
        r'(?:(?:re)?send(?:ing)?(?! (?:you|u)(?![a-z]))|forward\w*|'
        'shar(?:e|ing)|giv(?:e|ing)(?! (?:you|u)(?![a-z]))|tell(?:ing)?|'
        r'provid(?:e|ing)|submit\w*|dictat\w*|read (?:out|back)|'
        'repl(?:y|ies)(?: with)?|text (?:me|us)|whatsapp (?:me|us)|'
        r'(?:i|we) need|request\w*|ask\w*)',
    entryVerbs:
        r'(?:enter\w*|type|typing|input|fill(?:ing)? in|key in|'
        r'confirm\w*|validat\w*|verify)',
    // « code » seul, sauf les codes qui ne donnent accès à rien d'important
    // (« promo code », « postal code », « dress code »…).
    secrets:
        '(?:(?<!(?:promo|promotional|discount|postal|zip|area|country|qr|'
        'bar|dress|source|referral|coupon|voucher|wifi|wi-fi|door|gate|'
        'morse|tracking|product|course|class|exam) )codes?(?! (?:of conduct|'
        'of practice|(?:of|for) (?:the |my |your |our )?(?:wifi|wi-fi|door|'
        'gate|house|padlock|lock|locker|room|meeting room|office|alarm|'
        'bike)))|pin|pin code|otp|'
        'one[- ]time (?:password|pin|code)|passwords?|passcodes?|'
        'login details|credentials|card number|card details|cvv|cvc|'
        'security code|verification code|recovery phrase|seed phrase|'
        'secret phrase|private key)',
    strongSecrets:
        '(?:pin|pin code|passwords?|passcodes?|card number|card details|'
        'cvv|cvc|recovery phrase|seed phrase|secret phrase|private key)',
    paymentVerbs:
        // « Transfer of 10,000 F… successful » : un reçu, pas une demande.
        '(?:pay|paying|deposit(?! of )|send|sending|transfer(?! of )|wire|'
        'remit|invest|top up|'
        'recharge|buy|purchase|make (?:a |the )?(?:payment|deposit|'
        'transfer))',
    paymentPurposes:
        '(?:receive|unlock|release|withdraw|claim|collect|activate|'
        'validate|process|complete|finali[sz]e|confirm|redeem|access|avoid|'
        'registration|processing|activation|validation|clearance|delivery|'
        'shipping|handling|insurance|certificate|release of)',
    scamFees:
        '(?:(?:processing|registration|clearance|release|activation|'
        'delivery|shipping|customs|handling|insurance|unlocking|admin|'
        'administrative|administration|application|verification|security|'
        'upgrade|maintenance|tax|stamp duty|legal|training|uniform|'
        'interview|placement|recruitment) fees?|taxes|'
        'tax(?! (?:included|incl|free|invoice|receipt))|'
        'tax clearance|fines?|penalt(?:y|ies)|customs duty|security deposit|'
        'clearance charges?)',
    ordinaryFees: '(?:[a-z]+ fees?|dues|contributions?|subscriptions?)',
    prizes: [
      PhrasePattern(
        'won',
        // Un gain suivi d'un objet ou d'une somme : « you won the match »
        // ne compte pas.
        "(?<![a-z])(?:you have|you've|you|u have|u|your (?:phone |mobile )?"
            '(?:number|email|sim|line|ticket)(?: has)?) (?:just )?'
            '(?:been |are |were )?'
            r"(?:won(?!'t|t(?![a-z]))|win|awarded|entitled to)[^.!?\n]{0,40}?(?:\d|\$|"
            '(?<![a-z])(?:prize|gift|bonus|phone|smartphone|iphone|samsung|'
            'tecno|laptop|tablet|car|motorbike|millions?|sum|money|cash|'
            'grant|scholarship|trip|ticket|reward|voucher|credit|airtime|'
            'jackpot|lottery|draw))',
      ),
      PhrasePattern(
        'winner',
        '(?<![a-z])(?:winner|winners|winning number)(?![a-z])',
        addressed: true,
      ),
      PhrasePattern(
        'draw',
        '(?<![a-z])(?:lucky draw|prize draw|raffle|random draw|randomly '
            'selected)(?![a-z])',
        addressed: true,
      ),
      PhrasePattern(
        'lottery',
        '(?<![a-z])(?:lottery|lotto|jackpot|sweepstakes?|giveaway)(?![a-z])',
        addressed: true,
      ),
      PhrasePattern(
        'lucky',
        '(?<![a-z])(?:lucky|grand) (?:winner|beneficiary|recipient|'
            'customer|subscriber)',
      ),
      PhrasePattern(
        'multiply',
        '(?<![a-z])(?:double|triple|multiply|grow) (?:your|ur) (?:money|'
            'capital|investment|stake|funds|bitcoin|btc|crypto|savings)',
      ),
      PhrasePattern(
        'guaranteed',
        '(?<![a-z])guaranteed (?:daily |weekly |monthly )?(?:profits?|'
            r'returns?|income|earnings|payouts?|gains?)|\d{2,4} ?% '
            '(?:daily|weekly|profit|return|roi|interest)',
      ),
      PhrasePattern(
        'earn',
        '(?<![a-z])(?:earn|make) (?:up to |over |more than |at least )?'
            r'(?:\$ ?|usd ?|€ ?)?\d',
      ),
      PhrasePattern(
        'pending_money',
        '(?<![a-z])(?:money|funds?|payment|transfer|refund|inheritance|'
            r'compensation|prize|reward|\$ ?\d[\d,.]*|\d[\d,. ]* ?(?:usd|'
            'dollars?|euros?|f|fcfa|cfa))(?![a-z])[^.!?\n]{0,30}?'
            '(?:is |are )?(?:pending|on hold|awaiting (?:your|ur)|'
            'waiting for (?:you|u))',
      ),
      PhrasePattern(
        'gift',
        '(?<![a-z])(?:your|a|ur) (?:prize|gift|reward|bonus|voucher) '
            '(?:of|worth|is waiting|awaits)',
      ),
      PhrasePattern(
        'inheritance',
        '(?<![a-z])(?:inheritance|next of kin|unclaimed (?:funds?|'
            'deposit|inheritance)|compensation fund|consignment box|'
            'diplomatic (?:box|bag)|dormant account)(?![a-z])',
        addressed: true,
      ),
    ],
    selections: [
      PhrasePattern(
        'selected',
        "(?<![a-z])(?:you have|you've|u have|you are|you're) "
            '(?:been )?(?:selected|shortlisted|chosen|pre-?approved|'
            'recruited)',
      ),
      PhrasePattern(
        'windfall',
        '(?<![a-z])(?:loan|grant|scholarship|funding|aid|compensation|'
            r'financing|visa)(?![a-z])[^.!?\n]{0,40}?(?<![a-z])(?:approved|'
            'granted|awarded|released|disbursed)',
      ),
      PhrasePattern(
        'job',
        '(?<![a-z])(?:job offer|job opportunity|we are hiring|now hiring|'
            'recruitment|vacancy|vacancies|work from home|part[- ]time job|'
            'online job|remote job|data entry job)(?![a-z])',
      ),
      PhrasePattern(
        'task_job',
        '(?<![a-z])(?:like|rate|review|subscribe to) (?:videos|products|'
            r'hotels|posts|channels)(?![a-z])[^.!?\n]{0,40}?(?<![a-z])'
            '(?:earn|paid|commission|income)',
      ),
    ],
    accountThreats: [
      PhrasePattern(
        'will_be_blocked',
        '(?<![a-z])(?:account|card|sim|line|number|subscription|access|'
            r'wallet)(?![a-z])[^.!?\n]{0,40}?(?<![a-z])(?:will be|has been|'
            'is|have been|are|may be|could be|is about to be|risks being) '
            '(?:temporarily |permanently |automatically )?(?:suspended|'
            'blocked|deactivated|disabled|closed|deleted|terminated|frozen|'
            'restricted|locked|cut off|lost)',
      ),
      PhrasePattern(
        'suspension',
        '(?<![a-z])(?:suspension|blocking|deactivation|closure|termination|'
            'deletion)(?: of)? (?:your|ur)',
      ),
      PhrasePattern(
        'warning',
        '(?<![a-z])(?:final|last) (?:warning|notice|reminder)(?![a-z])',
      ),
    ],
    infectionClaims: [
      PhrasePattern(
        'device_hacked',
        '(?<![a-z])(?:phone|device|android|iphone|smartphone|mobile|'
            r'computer|pc|browser|system)(?![a-z])[^.!?\n]{0,40}?(?<![a-z])'
            '(?:has been|is|was|have been|are|may be|might be|seems to be) '
            '(?:severely |already |currently )?(?:hacked|infected|'
            'compromised|damaged|corrupted|attacked)(?![a-z])',
        addressed: true,
      ),
      PhrasePattern(
        'malware_found',
        '(?<![a-z])(?:detected|found|identified|discovered)(?![a-z])'
            r'[^.!?\n]{0,60}?(?<![a-z])(?:virus(?:es)?|malware|spyware|'
            'trojans?)(?![a-z])',
        addressed: true,
      ),
      PhrasePattern(
        'virus_count',
        r'(?<![a-z])(?:\d+|several|multiple) (?:virus(?:es)?|threats?|'
            'malware) (?:have been |has been |were |was )?(?:detected|found)',
        addressed: true,
      ),
    ],
    cleanupActions: [
      PhrasePattern(
        'remove_virus',
        '(?<![a-z])(?:remove|delete|clean|eliminate|fix|scan|repair|'
            r'get rid of)(?![a-z])[^.!?\n]{0,30}?(?<![a-z])(?:virus(?:es)?|'
            'malware|threats?|infections?|spyware)(?![a-z])',
      ),
      PhrasePattern(
        'install_cleaner',
        '(?<![a-z])(?:install|download|activate|update)(?![a-z])'
            r'[^.!?\n]{0,30}?(?<![a-z])(?:antivirus|anti-virus|cleaner|'
            'security app)(?![a-z])',
      ),
      PhrasePattern(
        'call_support',
        r'(?<![a-z])(?:call|contact|dial|reach)(?![a-z])[^.!?\n]{0,30}?'
            '(?<![a-z])(?:support|technician|help ?desk|microsoft|google|'
            'apple)(?![a-z])',
      ),
    ],
    impersonations: [
      PhrasePattern(
        'customer_service',
        '(?<![a-z])(?:customer (?:service|care|support)|technical support|'
            'tech support|support team|security team|security department|'
            'fraud department|help ?desk)(?![a-z])',
      ),
      PhrasePattern(
        'agent',
        '(?<![a-z])(?:(?:agent|officer|advis[eo]r|technician|manager|'
            'director|representative) (?:of |from |at )?(?:orange|moov|'
            'telecel|wave|coris|ecobank|the bank|your bank|the operator|'
            'your operator)|(?:orange|moov|telecel|wave|coris|ecobank) '
            '(?:money )?(?:agent|officer|staff|team))(?![a-z])',
      ),
      PhrasePattern(
        'bank',
        '(?<![a-z])(?:your|ur) (?:bank|operator|network provider|'
            'service provider)(?![a-z])',
      ),
      PhrasePattern(
        'authority',
        '(?<![a-z])(?:police|gendarmerie|customs|tax office|treasury|'
            'ministry|presidency|interpol|fbi|court|bailiff|united nations|'
            'imf|world bank|western union|moneygram|dhl|fedex|'
            'post office|sonapost|embassy|immigration)(?![a-z])',
      ),
    ],
    messagingApps:
        '(?:whatsapp|telegram|messenger|signal|imo|viber|wechat|'
        'in private|privately|inbox|in dm|via dm|by dm|dm|pm)',
    contactVerbs:
        r'(?:contact\w*|call\w*|text\w*|message (?:me|us|him|her|them)|'
        'inbox (?:me|us)|dm (?:me|us)|write (?:to )?'
        r'(?:me|us)|reach (?:me|us|out)|join\w*|add (?:me|us)|chat\w*|'
        r'talk (?:to|with)|speak (?:to|with)|whatsapp (?:me|us)|dial\w*)',
    urgencies: [
      PhrasePattern(
        'urgent',
        '(?<![a-z])(?:urgent|urgently|emergency|asap)(?![a-z])',
      ),
      PhrasePattern(
        'deadline',
        '(?<![a-z])(?:immediately|right now|right away|as soon as possible|'
            'without delay|last chance|final chance|act now|hurry|quickly|'
            'now or never|today only|limited time)(?![a-z])',
      ),
      PhrasePattern(
        'countdown',
        r'(?<![a-z])(?:within|in|before|under) (?:the next )?\d{1,3} ?'
            '(?:h|hrs?|hours?|minutes?|mins?|days?)(?![a-z])',
      ),
      PhrasePattern(
        'tonight',
        '(?<![a-z])(?:before (?:tonight|midnight|tomorrow|the end of '
            '(?:the )?day)|expires? (?:today|tonight|soon|in)|ends? '
            '(?:today|tonight))(?![a-z])',
      ),
    ],
    mistakenTransfers: [
      PhrasePattern(
        'by_mistake',
        '(?<![a-z])(?:sent|transferred|deposited|paid|credited|received|'
            r'transfer|deposit|payment)(?![a-z])[^.!?\n]{0,50}?(?<![a-z])'
            '(?:by mistake|mistakenly|in error|by accident|accidentally|'
            'erroneously|wrongly)(?![a-z])',
      ),
      PhrasePattern(
        'mistakenly_sent',
        '(?<![a-z])(?:mistakenly|accidentally|wrongly|erroneously) '
            '(?:sent|transferred|credited|deposited)(?![a-z])',
      ),
      PhrasePattern(
        'wrong_number',
        '(?<![a-z])(?:wrong (?:number|account|recipient|person)|mistake in '
            '(?:the )?(?:number|transfer|transaction))(?![a-z])',
      ),
    ],
    returnRequests:
        r'(?:send\w*|return\w*|refund\w*|revers\w*|resend\w*|'
        'give (?:it |them )?back|pay (?:it |me )?back|transfer (?:it )?back)',
    dialVerbs: r'(?:dial\w*|type|enter|press|key in|run|compose)',
    linkActionVerbs:
        '(?:click|tap|press|follow|visit|open|log ?in|sign ?in|verify|'
        'confirm|update|validate|reactivate|unlock|restore|claim|redeem|'
        'register|sign up|download|install|activate|complete|fill|go to|'
        'renew)',
    numberChanges: [
      PhrasePattern(
        'changed_number',
        "(?<![a-z])(?:i(?:'ve| have)? (?:changed|lost|broke|dropped)|i got "
            'a new) (?:my )?(?:number|phone|sim|mobile)(?![a-z])',
      ),
      PhrasePattern(
        'new_number',
        "(?<![a-z])(?:my|this is my|it'?s my|its my) new "
            '(?:number|phone|contact)(?![a-z])',
      ),
      PhrasePattern(
        'borrowed_phone',
        "(?<![a-z])(?:a friend'?s|someone'?s|my friend'?s) "
            '(?:phone|number|mobile)(?![a-z])',
      ),
    ],
    distressStories: [
      PhrasePattern(
        'in_trouble',
        "(?<![a-z])(?:i'?m|i am|we are|we're) (?:in (?:the )?hospital|"
            'stuck|stranded|arrested|in trouble|in jail|in danger|sick)'
            '(?![a-z])',
      ),
      PhrasePattern(
        'accident',
        '(?<![a-z])(?:i|we) (?:had|have had|just had) an? '
            '(?:accident|emergency|problem)(?![a-z])',
      ),
    ],
    moneyAsks: [
      PhrasePattern(
        'send_me',
        '(?<![a-z])(?:send|lend|loan|give|transfer|wire|top up|forward) '
            '(?:me|us)(?![a-z])',
      ),
      PhrasePattern(
        'can_you_send',
        '(?<![a-z])(?:can|could|would) you (?:please )?(?:send|lend|'
            'transfer|pay|help me with)(?![a-z])',
      ),
    ],
  );
}
