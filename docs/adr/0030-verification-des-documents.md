# ADR 0030 — Vérification des documents

Date : 08/12/2026. Statut : acceptée.

## Contexte

Le porteur demande d'« ajouter la vérification de documents ». Au Burkina
Faso, les arnaques circulent aussi en pièces jointes WhatsApp : faux reçus
PDF, « factures » qui sont des pages de connexion, fichiers .pdf qui sont des
applis espionnes, documents Word piégés.

## Décision

- Lecture **sur le téléphone, sans ouvrir ni afficher** le document : le
  système remet les octets (sélecteur ou partage, `DocumentFiles.kt`, canal
  Mac), le moteur Dart (`DocumentReader`, `PdfReader`, dépendance `archive`,
  MIT) lit le vrai type, le texte, les liens cachés et les éléments actifs ;
  `DocumentAnalyzer` juge le fichier (`DOCUMENT_RULES.md`).
- Le texte et les liens cachés sont vérifiés comme un message (même écran de
  résultat, lecture phrase par phrase, vérification en ligne des liens),
  avec la carte du fichier ; le verdict est le plus sévère des trois. Un
  document sans texte (programme, PDF scanné) est jugé sur son seul fichier.
- Pas de bibliothèque PDF native (PDFium) : quelques Mo de plus par
  architecture, et une surface d'attaque pour des fichiers piégés. Le
  lecteur Dart est tolérant et borné (60 pages, 64 Mo décompressés,
  40 000 caractères) ; les fichiers abîmés ne lèvent jamais d'erreur (test).
- Partage : SafeLink apparaît dans « Partager » pour les PDF, documents
  Office et OpenDocument, RTF, pages web et archives.

## Conséquences

- Confidentialité : rien de nouveau n'est envoyé ; comme pour un message,
  seuls les liens peuvent être vérifiés en ligne (masqués selon les règles
  existantes). Écran Confidentialité complété.
- Limites assumées : PDF chiffrés ou scannés (texte non lu), anciens formats
  Office approximatifs.
