# Règles d'examen des documents

Règles `document-1.0.0` (`DocumentAnalyzer`), lecture `DocumentReader` et
`PdfReader`, moteur `safelink_engine`. Le document n'est **jamais ouvert ni
affiché** : SafeLink lit ses octets en mémoire (30 Mo au plus), sur le
téléphone, puis les oublie. Rien n'est envoyé ni gardé.

## Ce qui est lu

| Vrai type (d'après le contenu) | Texte | Liens cachés | Éléments actifs |
| --- | --- | --- | --- |
| PDF | pages (60 au plus), polices simples et composites (`ToUnicode`), flux d'objets, formulaires réutilisables ; filtres Flate, ASCII85, hexadécimal | zones cliquables (`/URI`) | JavaScript, action à l'ouverture, lancement d'un programme, fichier joint, formulaire envoyé ; noms déguisés `#xx` décodés |
| Word, Excel, PowerPoint (OOXML) | paragraphes, cellules, diapositives, en-têtes, notes | relations `hyperlink` externes | macros (`vbaProject.bin`), modèle ou objet chargé depuis Internet, champ DDE, objets incorporés |
| OpenDocument (LibreOffice) | `content.xml` | `xlink:href` | macros Basic, objets |
| Ancien Office (.doc, .xls) | lecture approximative | — | macros (`_VBA_PROJECT`) |
| RTF | texte sans mise en forme | `HYPERLINK` | objets incorporés (`\object`, `\objdata`, `\objupdate`) |
| Page web (.html) | texte visible | `href`, `action`, `src` | mot de passe ou code demandé, formulaire envoyé ailleurs, redirection |
| Texte (.txt, .csv) | tout | — | — |
| Archive (.zip) | — | — | programme à l'intérieur |
| Appli Android, programme Windows, script, raccourci | — | — | c'est un programme |

Le texte lu et les liens cachés (`textToCheck`) sont ensuite vérifiés comme
un message (`MESSAGE_RULES.md`, lecture phrase par phrase comprise) et en
ligne comme les liens d'un message. Le verdict affiché est le plus sévère
entre le fichier, son texte et ses liens.

## Indices du fichier

| Code | Gravité | Condition |
| --- | --- | --- |
| `DOC_PROGRAM_DISGUISED` | forte | Le nom annonce un document, le contenu est un programme (APK, EXE, script) |
| `DOC_DOUBLE_EXTENSION` | forte | « facture.pdf.exe », ou caractère qui retourne le nom (U+202E…) |
| `DOC_PROGRAM` | moyenne | Programme reçu sous son vrai nom |
| `DOC_ARCHIVE_PROGRAM` | forte | Archive qui contient un programme |
| `DOC_PDF_LAUNCH` | forte | PDF qui lance un programme ou un fichier |
| `DOC_PDF_AUTO_ACTION` | forte | PDF qui lance du JavaScript ou un programme à l'ouverture |
| `DOC_REMOTE_TEMPLATE` | forte | Modèle, cadre ou objet chargé depuis Internet à l'ouverture |
| `DOC_DDE_FIELD` | forte | Champ DDE (commande) |
| `DOC_HTML_PASSWORD` | forte | Page web jointe qui demande un mot de passe ou un code |
| `DOC_MACROS` | moyenne | Macros |
| `DOC_PDF_JAVASCRIPT` | moyenne | JavaScript dans un PDF |
| `DOC_RTF_OBJECT` | moyenne | Objet incorporé dans un RTF |
| `DOC_HTML_ACTIVE` | moyenne | Page web qui envoie un formulaire ailleurs ou redirige |
| `DOC_EXTENSION_MISMATCH` | moyenne (forte pour une page web) | Le nom annonce un autre type de document |
| `DOC_EMBEDDED_FILE` | faible | Fichier caché dans le document |
| `DOC_SUBMIT_FORM` | faible | Formulaire qui envoie ce qu'on tape |

Verdicts : `DANGEROUS_DOCUMENT` (un indice fort), `SUSPICIOUS_DOCUMENT` (un
indice moyen), `NO_OBVIOUS_FILE_SIGNALS`, `UNSUPPORTED_DOCUMENT` (image ou
type inconnu : la photo se vérifie avec « Vérifier une photo »).

## Limites

PDF chiffrés (protégés par mot de passe) et PDF scannés : texte non lu, la
limite le dit (conseil : faire une capture et la vérifier comme une photo).
Polices composites sans table `ToUnicode` : texte illisible. Anciens formats
Office : lecture approximative. Un piège nouveau peut échapper aux règles.

Documents d'essai : `packages/safelink_engine/test/document/fixtures`,
fabriqués par `tool/document_fixtures.py` (tous les textes sont inventés).
