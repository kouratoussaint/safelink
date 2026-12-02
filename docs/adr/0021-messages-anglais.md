# 0021 — Messages en anglais

- Statut : **accepté** le 02/12/2026 (issue #82, lot H).

## Contexte

Une part des arnaques reçues au Burkina Faso arrive en anglais : offres
d'emploi, placements en cryptomonnaie, héritages et fonds de compensation,
colis bloqués, faux gains de pays voisins. Jusqu'ici, un message en
anglais obtenait « Analyse insuffisante » faute d'indice (ADR 0009), même
quand il demandait clairement un code.

## Décision

- **Langue des règles** choisie pour chaque message, hors liens : l'anglais
  si le message compte au moins autant de mots anglais fréquents que de
  mots-outils français, et au moins 20 % de mots anglais ; le français
  sinon, y compris pour une langue non reconnue (comportement inchangé).
  Les mots anglais retenus n'existent ni en français (« on », « me »,
  « code ») ni en mooré ou en dioula (« an », « be », « so »).
- **Mêmes règles, autres mots** : les indices, gravités, combinaisons et
  verdicts sont communs. La langue n'apporte que le dictionnaire
  (`MessageDictionary.english`, `en-1.0.0`) et ses mots-outils
  (`MessageGrammar.english` : négations, pronoms, tournures hypothétiques
  et de mise en garde, mots de l'argent, but d'un paiement, opérateur dont
  le message se réclame).
- **Explications en français**, comme le reste de l'appli. Le résultat
  signale la limite « règles anglaises, plus récentes ».
- **Corpus anglais** `data/corpus/messages_en.tsv` (CC0, 155 messages
  inventés), évalué à chaque pull request avec les mêmes seuils bloquants
  que le corpus français : aucun message légitime en « Forts indices »,
  90 % des arnaques signalées au moins, 25 % des légitimes signalés au
  plus.
- Version des règles `message-1.2.0` ; le résultat cite le dictionnaire
  utilisé (`+dico.fr-1.0.0` ou `+dico.en-1.0.0`).
- Montants : les milliers séparés par une virgule (« 10,000 F ») sont
  reconnus, dans les deux langues ; une virgule suivie d'un ou deux
  chiffres reste des centimes.

## Conséquences

- Un message en anglais reçoit un verdict au lieu d'« Analyse
  insuffisante ».
- Les règles anglaises ont été écrites avec leur corpus : elles n'ont pas
  encore été confrontées à des messages réels. Les corrections passeront
  par le modèle « Résultat d'analyse contestable » et des ajouts au corpus.
- Un message mêlant les deux langues est analysé dans celle qui domine ; il
  peut manquer un indice écrit dans l'autre.
- Les langues nationales restent « Analyse insuffisante » (pas de corpus,
  pas de règles).
