# Sources de réputation

**État au 27 novembre 2026 : vérification en ligne du nom des sites,
avec l'accord de l'utilisateur** ([ADR 0010](adr/0010-verification-en-ligne.md)).
SafeLink n'embarque et ne redistribue aucune liste de menaces. Sans accord,
ou sans connexion, chaque résultat affiche « Vérification de réputation non
disponible » et l'analyse repose sur les règles locales.

## Services consultés en ligne

Seul le nom du site (`www.exemple.com`) est envoyé aux résolveurs, et seul
le domaine enregistré (`exemple.com`) au registre. Si la clé Google est
configurée, Safe Browsing ne reçoit que des préfixes d'empreintes, et
PageSpeed Insights reçoit le lien complet pour photographier la page. Un
lien raccourci est envoyé à son raccourcisseur, qui indique la destination
sans que celle-ci soit contactée. Le texte d'un message n'est jamais
envoyé. Toutes les requêtes partent du téléphone, en
HTTPS, sans serveur intermédiaire du projet.

| Service | Ce qui est demandé | Réponse utilisée | Conditions |
| --- | --- | --- | --- |
| [Quad9](https://quad9.net/service/threat-blocking/) `dns.quad9.net` (DNS sur HTTPS, HTTP/2) | Adresse du nom (type A) | Blocage : NXDOMAIN avec erreur étendue 17 « Filtered » | Service gratuit, sans inscription ni contrat ; adresses IP non conservées ([politique](https://quad9.net/privacy/policy)) |
| [Cloudflare 1.1.1.1 for Families](https://developers.cloudflare.com/1.1.1.1/setup/) `security.cloudflare-dns.com` | Adresse du nom | Blocage : réponse `0.0.0.0` | Service gratuit ouvert à tous |
| Cloudflare 1.1.1.1 `cloudflare-dns.com` | Adresse du nom | Le nom existe ou non (NXDOMAIN) | Idem |
| Serveur RDAP du registre (Verisign pour `.com`, CentralNic pour `.xyz`…) | Données publiques du domaine | Date de l'évènement « registration » | Protocole public RFC 9083 ; aucune clé |
| [Google Safe Browsing v5](https://developers.google.com/safe-browsing) `hashes:search` (si clé configurée, [ADR 0011](adr/0011-services-google.md)) | Préfixes de 4 octets des empreintes SHA-256 de l'adresse | Empreintes complètes des menaces, comparées sur le téléphone | Usage non commercial gratuit ; attribution « Avertissement fourni par Google » |
| Raccourcisseur du lien (bit.ly, tinyurl.com…, [ADR 0012](adr/0012-liens-raccourcis.md)) | Lien raccourci | Adresse de redirection, non suivie | Service public des raccourcisseurs |
| [PageSpeed Insights](https://developers.google.com/speed/docs/insights/v5/get-started) (si clé configurée) | **Lien complet** (sauf code personnel, sur demande) | Capture d'écran mobile et adresse finale | Gratuit, 25 000 requêtes par jour et par projet |

La table des serveurs RDAP vient du [registre d'amorçage de
l'IANA](https://data.iana.org/rdap/dns.json) (RFC 9224), embarqué dans
l'application et mis à jour par `python3 tools/update_rdap_bootstrap.py`
(par pull request). Les extensions sans serveur RDAP public (dont `.bf`)
n'ont pas de date de création.

Les réponses de Quad9 et Cloudflare jugent un **nom de site**, pas une
page : une fausse page publiée sur un site légitime peut leur échapper.

## Listes téléchargeables

Ce document résume des conditions publiées ; il ne constitue pas un avis
juridique. Une confirmation écrite de chaque fournisseur reste la seule base
solide.

## Matrice des droits

| Source | Accès constaté | Conditions publiées | Décision |
| --- | --- | --- | --- |
| [PhishTank](https://phishtank.org/faq.php) | Base téléchargeable sans clé (≈ 1,5 Mo en CSV gzip). Quota mesuré : 75 téléchargements par tranche de 3 jours et par adresse IP. Nouvelles inscriptions « temporairement désactivées ». | Conditions actuelles : renvoi au contrat de licence Cisco, non consultable. Version archivée : données utilisables gratuitement, y compris commercialement ; FAQ : usage commercial et non commercial admis. Redistribution non traitée. | Candidat n° 1, en téléchargement direct par l'appareil, **seulement après confirmation écrite** de Cisco Talos |
| [Google Safe Browsing v5](https://developers.google.com/safe-browsing/terms) | Clé API dans toutes les requêtes documentées | Usage non commercial gratuit ; avertissements et attribution obligatoires | Intégré (ADR 0011) : clé du porteur, injectée à la compilation |
| [OpenPhish Community](https://openphish.com/terms.html) | Fichier public, mis à jour toutes les 12 h | Usage personnel uniquement ; détection et développement de produit interdits sans accord écrit ; redistribution interdite | Exclu |
| [URLhaus](https://abuse.ch/terms-of-use/) | Clé d'authentification obligatoire ; ancien export anonyme : « 410 Gone » | Gratuit en usage équitable non lucratif ; pas de licence de données affichée ; œuvres dérivées interdites sans accord | Exclu du MVP ; vise les malwares, pas le phishing |
| Listes agrégées (Phishing Army, Phishing.Database…) | Publiques | Héritent des restrictions de leurs sources | Exclues |

## Mode d'intégration prévu pour une liste téléchargeable (conditionnel)

1. **Téléchargement direct par l'appareil.** Sur action de l'utilisateur et
   après un consentement dédié, le téléphone télécharge la base, la valide
   (format, taille bornée, date) et compare les liens localement. Aucune URL
   analysée ne quitte l'appareil ; le fournisseur voit l'adresse IP du
   téléphone. SafeLink ne redistribue rien.
2. **Liste dérivée publiée par le projet** : seulement avec une autorisation
   écrite de redistribution.
3. **Requête par URL** : rejetée (envoi de chaque lien à un tiers).

Une correspondance dans une liste périmée donne au plus « Lien suspect »,
avec la date du signalement. « Aucun danger connu détecté » n'est affiché
que si une source à jour a été consultée.

## Données embarquées pour l'analyse locale

Ces données ne sont pas des listes de menaces : elles servent à comprendre
la structure d'un lien, sur l'appareil.

| Donnée | Usage | Licence | Mise à jour |
| --- | --- | --- | --- |
| [Public Suffix List](https://publicsuffix.org/list/) | Trouver le domaine réellement enregistré d'un lien | MPL-2.0, notice dans l'application (Paramètres › À propos › Licences) | `tools/update_psl.py`, par pull request |
| [Unicode](https://www.unicode.org/) `confusables.txt` (UTS #39) et `Scripts.txt` | Caractères qui imitent des lettres latines ; mélange d'écritures | Licence Unicode v3, notice dans l'application | `tools/update_unicode_data.py`, par pull request |
| Marques de référence (`packages/safelink_engine/data/brands.json`) | Repérer les imitations de marques souvent visées | Données du projet ; chaque domaine renvoie à sa source | `tools/generate_brands.py`, par pull request |
| [Plan national de numérotation du Burkina Faso](https://www.itu.int/oth/T0202000021/fr) (ARCEP, notifié à l'UIT ; mise à jour du 4 mai 2023, consulté le 01/12/2026) | Opérateur qui a reçu une série de numéros mobiles ; préfixes du fixe | Document public de l'UIT ; seuls les préfixes sont repris (`lib/src/phone/phone_numbers.dart`, version `bf-2023-05-04`) | À la main, par pull request, à chaque nouvelle communication de l'ARCEP à l'UIT |
| [Modèle français `tessdata_fast`](https://github.com/tesseract-ocr/tessdata_fast) (Tesseract, commit `87416418`) | Lire le texte des captures d'écran sur le téléphone ([ADR 0017](adr/0017-lecture-captures.md)) | Apache-2.0, notice dans l'application | À la main, par pull request |
| [Indicatifs de pays UIT-T E.164](https://www.itu.int/dms_pub/itu-t/opb/sp/T-SP-E.164D-2016-PDF-F.pdf) (situation au 15 décembre 2016, consultée le 01/12/2026) | Lire l'indicatif d'un numéro étranger et nommer les pays les plus proches | Document public de l'UIT ; indicatifs à un et deux chiffres repris, noms courts écrits par le projet | À la main, par pull request |

## Marques de référence

La liste sert **uniquement à repérer les imitations**. Un lien vers un
domaine officiel n'est jamais déclaré sûr : la page peut être compromise,
et un domaine officiel peut héberger du contenu de tiers.

Règles d'ajout :

1. Chaque domaine officiel est justifié par une source publique et
   vérifiable, citée dans le fichier avec sa date de vérification :
   - Wikidata, propriété « site officiel » (P856) de l'entreprise ;
   - BRVM, fiche de la société cotée (rubrique « Site web »), pour les
     sociétés cotées de l'UEMOA ;
   - Google Play, fiche de l'appli officielle (rubrique « Assistance de
     l'appli » : site web du développeur, ou à défaut son adresse e-mail
     d'assistance), pour une marque sans élément Wikidata qui donne son
     site (Wave) ou pour un site propre à une appli (corismoney.com, site de
     Coris Money donné par la fiche de Coris Bank International).
   Un domaine trouvé par une simple recherche, une publicité ou un message
   n'est jamais ajouté.
2. Seuls des domaines enregistrables sont inscrits (`orange.bf`, pas
   `www.orange.bf`) ; un domaine n'appartient qu'à une marque.
3. Les mots-clés (`keywords`, cherchés à l'intérieur des noms) comptent au
   moins 5 caractères ; les noms courts ou courants (`tokens` : `orange`,
   `moov`, `dhl`) ne sont cherchés que comme mots isolés.
4. Les applis Android officielles (`android_apps`) sont les identifiants de
   fiches Google Play dont le développeur donne un site (ou une adresse
   d'assistance) de la marque ; chaque
   identifiant a sa fiche dans les sources, avec sa date de vérification.
   Une variante de l'identifiant (`org.telegram.messenger.web`, la version
   du site de Telegram) compte comme l'appli officielle. Une marque n'a ces
   identifiants que si ses applis courantes sont toutes connues : sinon, une
   vraie appli absente de la liste serait prise pour une fausse.
5. Les certificats des applis officielles (`android_certificates`,
   ADR 0026) : pour un identifiant de `android_apps`, l'empreinte SHA-256
   du certificat de signature (64 chiffres hexadécimaux minuscules), avec
   la page qui la montre (`source`) et sa date (`verified_on`). Sources
   admises : une page de téléchargement d'APKMirror (le site vérifie que
   chaque version est signée comme les précédentes) ou un relevé fait sur
   un téléphone, l'appli installée depuis Google Play (« Copier la fiche »
   dans « Mes applis » ; `source` = la fiche Google Play, `method` dit
   comment l'empreinte a été relevée). Quand une appli a changé de clé
   (rotation), garder l'ancienne et la nouvelle empreinte : un fichier APK
   récent ne montre que la nouvelle. Jamais une empreinte de mémoire ni d'un site qui
   ne vérifie pas les signatures. Pas d'empreinte pour une appli qui a
   plusieurs signatures officielles (Telegram : Play Store, site, F-Droid).
6. `python3 tools/generate_brands.py` valide ces règles et régénère le code ;
   la CI échoue si le code et le fichier divergent.

État au 3 décembre 2026 : 48 marques, 170 domaines officiels, 13 applis
Android officielles (Wave, WhatsApp, Telegram, Facebook ; Orange Max it,
Moov Money BF, MyMOOV et Coris Money V2, fiches données par le porteur du
projet le 03/12/2026 ; services Google Play et appli Google, après
l'alerte de la BCLCC du 02/12/2026 sur les fausses « Google Play
Service »). Les institutions burkinabè sans source de ce type
(LONAB, administrations en `.gov.bf`) n'y figurent pas encore.

Limite connue : des domaines techniques appartenant aux marques
(`googleusercontent.com`, `amazonaws.com`, `tiktokcdn.com`…) contiennent le
nom de la marque sans figurer dans la liste ; ils produisent un indice de
gravité moyenne, insuffisant à lui seul pour un verdict « Lien suspect ».
