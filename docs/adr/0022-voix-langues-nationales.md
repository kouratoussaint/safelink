# 0022 — Voix en langues nationales

- Statut : **accepté** le 02/12/2026 (issue #81, lot H).

## Contexte

« Écouter » lit le verdict avec la voix française du téléphone. Une partie
du public visé comprend mal le français à l'oral et ne trouve aucune voix
de synthèse en mooré, en dioula ou en fulfuldé. L'issue #81 demande des
enregistrements de locuteurs natifs, fournis par le porteur, et le choix
de la langue dans les paramètres.

## Décision

- **Phrases fixes, jamais de contenu variable.** 78 phrases courtes
  (`voiceCatalog`, `app/lib/core/speech/voice.dart`) : 10 pour le verdict
  (mot d'alerte et phrase de chacun des cinq niveaux), 19 pour « Que faire »
  et les gestes, 49 pour les indices des messages, des liens et des
  applications. Le texte français vient des traductions de l'appli ;
  `docs/VOIX.md`, la liste remise aux locuteurs, est produite par
  `tools/voix/document.py` et vérifiée par un test. Un nom de site, un
  numéro ou un montant n'est jamais lu en langue nationale.
- **Lecture** : mot d'alerte, phrase du niveau, quatre indices au plus,
  « Que faire », gestes, comme la voix française. Une phrase pas encore
  enregistrée est sautée ; un enregistrement illisible fait reprendre la
  voix du téléphone. Les autres « Écouter » (conseils, aide, accueil)
  restent en français.
- **Langue proposée** dans Paramètres › Voix de « Écouter » dès que ses dix
  phrases du verdict sont dans l'APK ; avant, elle est grisée
  (« Enregistrements à venir »).
- **Format** : WebM Opus mono 24 kbit/s, lu par Android 7 et plus, environ
  5 Ko par phrase (1,2 Mo pour 78 phrases dans trois langues).
  `tools/voix/importer.py` convertit n'importe quel enregistrement courant
  avec ffmpeg (silences coupés, volume harmonisé à −16 LUFS) et l'ajoute aux
  ressources.
- **Lecteur Android** (`VoicePlayer.kt`) : `MediaPlayer` depuis la mémoire
  (`MediaDataSource`), canal `com.fasosoft.safelink/voix` dans l'activité
  principale et le panneau rapide. Aucune dépendance, aucune permission,
  aucun fichier écrit, rien d'envoyé.
- **Droits** : chaque voix donne son accord écrit pour une diffusion sous
  licence CC BY 4.0 et choisit d'être citée ou non.

## Conséquences

- Tant qu'aucun enregistrement n'est fourni, rien ne change pour
  l'utilisateur hormis le choix grisé.
- Le lecteur Android est testé côté Dart avec un lecteur simulé ; la
  lecture réelle sera vérifiée sur émulateur avec les premiers
  enregistrements, avant publication.
- Chaque nouvelle phrase française à dire (nouvel indice, nouveau geste)
  doit être ajoutée au catalogue, puis enregistrée dans les trois langues.
