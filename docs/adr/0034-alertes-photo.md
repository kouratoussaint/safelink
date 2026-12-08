# ADR 0034 — Alertes « photo » (captures floutées)

Date : 08/12/2026. Statut : acceptée.

## Contexte

Le porteur veut que les alertes soient présentées « tel que ça a été
analysé » : une arnaque reçue en capture d'écran doit se voir comme une
capture. Parmi les choix proposés, il a retenu **A2** : la capture part avec
le signalement, chiffres floutés, et l'administrateur la revoit avant
publication.

## Décision

- **Sur le téléphone, avant l'envoi** (`photo_redaction.dart`) : à partir
  des mots lus et de leur place (Tesseract), SafeLink recouvre d'un flou
  large puis d'un voile presque opaque (88 %) :
  - les suites de chiffres d'au moins 4 chiffres sur une même ligne
    (numéros, codes, PIN, identifiants, heures, dates), sauf quand elles
    sont suivies d'une monnaie (« 500 000 FCFA » reste lisible : le
    montant dit l'arnaque, pas qui l'a reçue) ;
  - les mots qui mêlent au moins 4 chiffres à d'autres signes
    (« *144*2*1*70123456# », « code:4821 »), sauf un montant (« 5000F ») ;
  - les adresses e-mail.
  L'image est réduite à 1 400 pixels au plus et envoyée en PNG. Le voile
  presque opaque, et pas un simple flou, empêche de retrouver les
  chiffres par calcul.
- **La personne voit l'image floutée avant d'envoyer**, avec le conseil
  de choisir un autre élément si son nom, une photo de personne ou un
  autre détail privé reste visible. Sans mots placés (lecture sans
  positions), aucune capture n'est proposée.
- **Serveur** : `signaler` accepte une capture seulement pour le type
  `photo` (PNG ou JPEG, 2,5 Mo au plus), la range dans le dossier privé
  `signalements` (lecture réservée aux administrateurs par une règle sur
  `storage.objects`), et le texte lu (extrait) comme pour un message,
  chiffres masqués.
- **Console** : la capture est montrée avec le signalement (agrandie au
  toucher). À la validation, « Publier aussi la capture » est coché par
  défaut ; décoché, seul le texte est publié (`sans_image`). La capture
  publiée est copiée dans le dossier public `alertes`. Un signalement
  refusé voit sa capture effacée.
- **Alertes** : type « Photo », vignette (le haut de la capture), fiche
  avec la capture entière à agrandir et le texte lu expliqué comme un
  message. Pas d'alerte « photo » écrite à la main.

## Conséquences

- Les captures publiées sont publiques (dossier `alertes`) : la double
  revue (la personne, puis l'administrateur) est la protection.
- Données de sécurité Google Play et page de confidentialité : ajouter
  « capture d'écran, chiffres floutés, envoyée seulement si la personne le
  choisit ».
