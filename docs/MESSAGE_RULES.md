# Règles d'analyse des messages

Règles `message-1.4.0`, dictionnaires `fr-1.2.0` (`MessageDictionary.french`)
et `en-1.2.0` (`MessageDictionary.english`), moteur `safelink_engine`, plan de
numérotation `bf-2023-05-04`. Tout se passe sur l'appareil : SafeLink ne lit jamais
les SMS, notifications ou conversations ; il n'analyse que le texte collé,
saisi ou partagé volontairement.

## Préparation du texte

- Version repliée pour la recherche : minuscules, sans accents,
  apostrophes, guillemets, tirets et espaces unifiés, caractères invisibles
  retirés. Chaque caractère garde sa position d'origine pour surligner
  l'extrait exact.
- Phrases et propositions ; passages cités (« … », “…”, "…", lignes
  commençant par `>`).
- Langue : part des mots-outils français et des mots anglais fréquents
  (hors liens). Un message avec au moins autant de mots anglais que de
  mots français, et au moins 20 % de mots anglais, est analysé avec les
  règles anglaises ; tous les autres avec les règles françaises. Les mots
  anglais retenus n'existent ni en français (« on », « me », « code ») ni en
  mooré ou en dioula (« an », « be », « so »).
- Négations : « ne… jamais », « n'… pas », « aucun »… ; en anglais « not »,
  « never », « no », « don't »… Les tournures qui renforcent un ordre
  (« n'hésitez pas », « don't miss ») et la menace « si vous ne payez pas »
  (« if you don't pay ») ne sont pas des négations.
- Éléments repérés : liens (avec protocole, `www.`, domaines nus et formes
  déguisées `hxxp`, `[.]`, `(dot)`…), numéros de téléphone, codes USSD,
  montants en francs CFA, milliers séparés par une espace, un point ou une
  virgule (« 10,000 F »).

## Indices

Aucun mot isolé ne vaut preuve : chaque règle exige une construction (verbe
et objet, paiement et but, menace et sujet) et écarte les tournures niées.
Un indice relevé seulement dans un passage cité descend au niveau faible.

| Code | Gravité | Catégorie | Ce qui est repéré |
| --- | --- | --- | --- |
| `MSG_CREDENTIALS_REQUEST` | forte | Identifiants ou code | Verbe de transmission (envoyer, communiquer, donner, transmettre…) et code, PIN, OTP, mot de passe. « Ne communiquez jamais votre code » est un conseil ; « si quelqu'un vous demande votre code » une mise en garde |
| `MSG_SECRET_ENTRY` | forte | Identifiants ou code | Saisir un PIN, un code secret, un mot de passe, un numéro de carte ou un CVV. Saisir un code à usage unique sur un site n'est pas un indice |
| `MSG_MISTAKEN_TRANSFER` | forte | Variante locale | Transfert « par erreur » avec demande de le renvoyer (moyenne sans demande) |
| `MSG_USSD_TRANSFER` | forte | Variante locale | Instruction de composer un code USSD contenant un numéro ou un montant (moyenne sans instruction). `*144#` seul n'est pas un indice |
| `MSG_FAKE_ALERT` | forte | Fausse alerte | Le message affirme que le téléphone est piraté ou infecté (« votre Android a été piraté », « nous avons détecté 3 virus ») et ordonne de le « nettoyer » tout de suite : supprimer les virus, installer un antivirus, appeler un « support » (moyenne sans cet ordre). Une mise en garde (« méfiez-vous des fausses alertes ») ne compte pas ; « Attention ! » en tête de l'alerte n'en fait pas une mise en garde |
| `MSG_FAKE_RELATIVE` | forte | Faux proche | Une personne qui dit avoir changé de numéro ou de téléphone (ou écrire avec le téléphone d'un ami) demande de l'argent : « c'est moi, j'ai changé de numéro… aide-moi avec 15 000 F » |
| `MSG_PAYMENT_REQUEST` | moyenne | Paiement ou frais anticipés | Payer ou envoyer de l'argent avec des frais (dossier, déblocage, taxe, amende, caution…), un but (recevoir, débloquer, éviter…), un numéro destinataire ou une menace. Une facture, un reçu ou « sans frais » ne comptent pas |
| `MSG_MONEY_ASK` | faible | Faux proche | Demande d'argent familière (« aide-moi avec », « envoie-moi », « prête-moi », « fais un dépôt sur ce numéro ») dans une phrase qui parle d'argent ou d'une somme ; moyenne si le message raconte une difficulté |
| `MSG_PRIZE` | moyenne | Gain ou cadeau | « vous avez gagné » suivi d'un objet ou d'une somme, gagnant, tirage au sort, loterie, « doublez votre argent », somme « en attente »… |
| `MSG_ACCOUNT_THREAT` | moyenne | Menace de blocage | Compte, carte, ligne ou SIM qui « sera suspendu », « bloqué »… |
| `MSG_OFF_CHANNEL` | moyenne | Sortie du canal officiel | Inviter à écrire ou appeler sur WhatsApp, Telegram, en privé… |
| `MSG_LINK_BRAND_MISMATCH` | moyenne | Lien trompeur | Le message cite une marque de référence, le lien mène ailleurs que sur ses domaines officiels (un lien déguisé, qui ne se clique pas, est écarté) |
| `MSG_PHONE_BRAND_MISMATCH` | moyenne | Usurpation déclarée | Le message se réclame d'un opérateur (Orange, Moov Africa, Telecel) et invite à contacter ou à payer un numéro mobile d'un autre opérateur (« numéro Moov ordinaire, pas un service d'Orange ») ou un numéro étranger. Un numéro seulement cité (« reçu du … ») n'est pas un indice |
| `MSG_SELECTION` | faible | Gain ou cadeau | « vous avez été sélectionné », prêt ou subvention « accordé », offre d'emploi, recrutement |
| `MSG_IMPERSONATION` | faible | Usurpation déclarée | Service client, « votre banque », agent, administration, marque citée. Le nom cité n'est jamais tenu pour authentifié |
| `MSG_CALL_NUMBER` | faible | Sortie du canal officiel | Inviter à appeler ou contacter un numéro écrit dans le message |
| `MSG_LINK_ACTION` | faible | Lien trompeur | Demander d'agir sur un lien : cliquer, confirmer, réactiver, payer… |
| `MSG_NEW_NUMBER` | faible | Faux proche | « j'ai changé de numéro », « mon nouveau numéro », « mon téléphone est gâté », « je t'écris avec le numéro d'un ami » |
| `MSG_DISTRESS` | faible | Faux proche | Récit d'une difficulté (« je suis à l'hôpital », « j'ai eu un accident », « je suis bloqué ») ; relevé seulement si le message demande de l'argent |
| `MSG_URGENCY` | faible | Urgence ou pression | « urgent », « dernier délai », « sous 24 h », « aujourd'hui seulement »… |
| `MSG_DEFANGED_LINK` | information | Lien trompeur | Lien écrit sous forme déguisée ; il est analysé sous sa forme réelle |

Les liens repérés sont aussi analysés un par un selon
[URL_RULES.md](URL_RULES.md).

Menace (`MSG_ACCOUNT_THREAT`) : aussi un bien « vendu », « saisi »,
« détruit » ou « confisqué » faute de paiement (« sinon elle sera vendue aux
enchères »).

## Lecture phrase par phrase

Depuis `message-1.4.0`, le résultat donne aussi la lecture de chaque phrase
qui porte un indice (`MessageAnalysisResult.readings`, `MessageReader`) : la
phrase entière, ses sens (`SentenceMeaning`, du plus grave au plus léger),
sa gravité et les passages précis. Le sens d'une demande d'argent dépend du
reste du message : faux proche si la personne dit avoir changé de numéro,
frais à l'avance s'il y a un gain (ou des frais à payer pour recevoir ou
débloquer), paiement sous la menace si la phrase menace, demande d'argent
pour une difficulté si le message en raconte une. Quand le paiement fait un
message à haut risque (gain, organisme, urgence ou menace), sa phrase est
la plus grave. L'application encadre la phrase entière sur la capture et
dit son sens en mots simples (« Ici, on vous demande de l'argent… »).

## Numéros de téléphone

Chaque numéro repéré est décrit, sans jamais être montré ni lu en entier
(`70 •• •• 56`, `+225 •• •• 04`) :

- **Mobile du Burkina Faso** : opérateur qui a reçu la série, selon le plan
  national de numérotation notifié par l'ARCEP à l'UIT (dernière mise à
  jour du 4 mai 2023, [page de l'UIT](https://www.itu.int/oth/T0202000021/fr),
  consultée le 01/12/2026). Le plan garde les noms d'origine : ONATEL et
  Telemob sont Moov Africa (depuis le 1er janvier 2021), Airtel est Orange
  (rachat conclu le 22 juin 2016).

  | Opérateur | Préfixes |
  | --- | --- |
  | Moov Africa | 01, 02, 03, 50, 51, 52, 60 à 63, 70 à 73 |
  | Orange | 05, 06, 07, 54 à 57, 64 à 67, 74 à 77 |
  | Telecel | 58, 68, 69, 78, 79 |

- **Fixe** : 20 (zone occidentale), 24 (zone septentrionale et orientale),
  25 (zone centrale).
- **Étranger** : indicatif lu selon la liste UIT-T E.164 (situation au
  15 décembre 2016) ; pays nommé pour les indicatifs les plus proches ou les
  plus cités, sinon l'indicatif seul.
- **Hors plan** : huit chiffres qui ne commencent par aucun préfixe
  attribué, ou numéro du Burkina de mauvaise longueur.

Le préfixe dit quel opérateur a reçu la série, pas qui utilise le numéro :
n'importe qui peut avoir une puce Orange. Un numéro ordinaire n'est donc
jamais présenté comme un service officiel. Les numéros courts de service
ne figurent pas dans le plan publié et ne sont pas décrits.

## Verdict du message

| Verdict | Condition |
| --- | --- |
| `HIGH_RISK_MESSAGE` (« Forts indices d'arnaque ») | Un indice fort, ou une demande de paiement avec un gain, un organisme cité, une urgence ou une menace de blocage |
| `SUSPICIOUS_MESSAGE` (« Message suspect ») | Un indice moyen, ou deux indices faibles ; citer un organisme ne compte pas ici, car presque tous les messages légitimes le font |
| `NO_OBVIOUS_SIGNALS` (« Aucun indice évident relevé ») | Texte en français ou en anglais, d'au moins trois mots, sans indice |
| `INCONCLUSIVE_MESSAGE` (« Analyse insuffisante ») | Texte trop court ou majoritairement dans une autre langue, sans indice |
| `INVALID_MESSAGE` (« Message non analysable ») | Texte vide ou de plus de 10 000 caractères (réglable) |

Les indices relevés seulement dans un passage cité comptent comme faibles
et n'entrent dans aucune combinaison forte. SafeLink n'affiche jamais
« Message authentique » ni « Information vraie ».

## Messages en anglais

Mêmes indices, mêmes gravités et même verdict qu'en français ; seuls les
mots changent (dictionnaire `en-1.1.0`, `MessageGrammar.english`). Les
explications restent en français. Tournures propres aux arnaques en
anglais :

- codes : « send me the code », « share the OTP », « the code, send it to
  me », phrase de récupération ou clé privée d'un portefeuille crypto ;
  « we will send you a code » n'est pas une demande ;
- gains et héritages : « you have won », « your number won », « next of
  kin », « dormant account », « compensation fund », « consignment box » ;
- placements : « double your money », « guaranteed profits », « 30 %
  daily », « earn up to $300 » ;
- emploi : « work from home », « part-time job », « like videos and earn »,
  frais de formation, d'entretien ou de recrutement ;
- reçus : « Transfer of 10,000 F to … successful » n'est pas une demande.

Le résultat signale la limite `ENGLISH_RULES` : les règles anglaises, plus
récentes, connaissent moins de tournures que les règles françaises.

## Résultat combiné

Le texte et chaque lien (dix au plus) sont analysés séparément ; les deux
résultats restent visibles. Le niveau de synthèse est le plus sévère des
deux : un texte rassurant ne masque jamais un lien dangereux, et un lien sans
indice n'efface pas un texte suspect. Les gestes recommandés suivent les
indices relevés : ne communiquer aucun code, ne pas composer le code
indiqué, vérifier son solde dans l'application officielle, ne rien payer,
rester sur les canaux officiels, signaler et bloquer l'expéditeur.

## Évaluation

`data/corpus/messages.tsv` (français) et `data/corpus/messages_en.tsv`
(anglais), CC0, messages inventés, sont évalués à chaque pull request par
`packages/safelink_engine/tool/evaluate_messages.dart`, avec les mêmes
seuils. La CI échoue, pour l'un ou l'autre, si un message légitime est
classé « Forts indices », si moins de 90 % des arnaques sont signalées ou si
plus de 25 % des messages légitimes le sont. Le rapport détaille les
résultats par catégorie.

## Limites connues

- Français et anglais seulement ; les messages en langues nationales
  obtiennent « Analyse insuffisante » faute d'indice. Un message mêlant les
  deux langues est analysé dans celle qui domine.
- Règles anglaises plus récentes : elles ont été conçues avec leur corpus
  et n'ont pas encore été confrontées à des messages réels.
- Les mots déguisés (`c0de`, `p.i.n`) ne sont pas encore reconnus.
- Les règles repèrent des procédés courants ; une arnaque nouvelle peut
  n'en présenter aucun.
