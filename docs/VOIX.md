# Voix en langues nationales

Phrases à enregistrer en mooré, dioula et fulfuldé par des locuteurs
natifs (issue #81, ADR 0022). Quand l'utilisateur choisit une langue dans
Paramètres › Voix de « Écouter », SafeLink lit ces enregistrements au lieu
de la voix française du téléphone : le mot d'alerte, la phrase du niveau,
les indices relevés et les gestes à faire. Les noms de sites, les numéros
et les montants ne sont jamais lus en langue nationale.

Une langue est proposée dès que ses **dix phrases du verdict** sont
enregistrées ; les autres phrases s'ajoutent au fur et à mesure (une phrase
manquante est simplement sautée).

## Comment enregistrer

- Une phrase par fichier, nommé par son identifiant : `hero_danger.m4a`,
  `act_do_not_pay.ogg`… Tous les formats courants conviennent (m4a, mp3,
  ogg, opus, wav, note vocale WhatsApp) ; le projet les convertit.
- Dire le **sens** de la phrase française, avec les mots de tous les jours,
  comme on l'expliquerait à un proche ; pas de traduction mot à mot.
- Voix calme et posée, un peu plus lente que dans une conversation ; pièce
  calme, téléphone à 20 cm de la bouche ; une seconde de silence avant et
  après (elle sera coupée).
- Une seule voix par langue, si possible, pour que les phrases
  s'enchaînent naturellement.
- Envoyer un dossier par langue : `mos` (mooré), `dyu` (dioula), `ful`
  (fulfuldé).

Le projet convertit et range les fichiers avec
`python3 tools/voix/importer.py <langue> <dossier>` (WebM Opus mono,
volume harmonisé, silences coupés).

## Accord des voix

Les enregistrements sont distribués avec l'application, sous licence libre.
Avant l'envoi, chaque personne enregistrée donne son accord écrit (un
message suffit) pour une diffusion sous licence
[CC BY 4.0](https://creativecommons.org/licenses/by/4.0/deed.fr) et dit si
elle veut être citée dans « À propos », et sous quel nom.


## Verdict (indispensable)

| N° | Fichier | Texte français |
| --- | --- | --- |
| 1 | `hero_danger` | Danger ! |
| 2 | `level_danger` | SafeLink a trouvé de forts signes de danger. |
| 3 | `hero_attention` | Attention ! |
| 4 | `level_attention` | SafeLink a trouvé des signes suspects. |
| 5 | `hero_uncertain` | Prudence |
| 6 | `level_uncertain` | SafeLink ne peut pas conclure. |
| 7 | `hero_nothing` | Rien de suspect |
| 8 | `level_nothing` | SafeLink n’a trouvé aucun signe d’arnaque. Restez attentif à ce qu’on vous demande. |
| 9 | `hero_unreadable` | Illisible |
| 10 | `level_unreadable` | SafeLink ne sait pas vérifier ceci. |

## Que faire

| N° | Fichier | Texte français |
| --- | --- | --- |
| 11 | `what_to_do` | Que faire : |
| 12 | `act_do_not_open` | Ne touchez pas le lien |
| 13 | `act_delete_message` | Supprimez le message |
| 14 | `act_if_already_opened` | Déjà ouvert ? Changez vos codes |
| 15 | `act_never_share_codes` | Ne donnez jamais vos codes |
| 16 | `act_verify_official` | Appelez le numéro officiel |
| 17 | `act_open_only_if_expected` | Ouvrez seulement si vous l’attendiez |
| 18 | `act_check_balance` | Vérifiez votre solde vous-même |
| 19 | `act_do_not_dial` | Ne composez pas le code |
| 20 | `act_do_not_pay` | Ne payez rien |
| 21 | `act_report_and_block` | Bloquez l’envoyeur |
| 22 | `act_stay_alert` | Restez attentif |
| 23 | `act_stay_official` | Restez sur l’application officielle |
| 24 | `act_paste_message` | Collez le message reçu |
| 25 | `act_apk_do_not_install` | N’installez pas |
| 26 | `act_apk_delete_file` | Supprimez le fichier |
| 27 | `act_apk_use_store` | Passez par le Play Store |
| 28 | `act_apk_if_installed` | Déjà installée ? Désinstallez |
| 29 | `act_apk_warn_sender` | Prévenez l’expéditeur |

## Indices des messages

| N° | Fichier | Texte français |
| --- | --- | --- |
| 30 | `sig_ask_code` | Demande votre code |
| 31 | `sig_secret_entry` | Vous fait taper un code secret |
| 32 | `sig_mistaken_transfer` | Faux envoi d’argent « par erreur » |
| 33 | `sig_ussd` | Vous fait composer un code |
| 34 | `sig_payment` | Demande de l’argent |
| 35 | `sig_prize` | Gain trop beau |
| 36 | `sig_account_threat` | Menace sur votre compte |
| 37 | `sig_off_channel` | Vous attire en privé |
| 38 | `sig_link_mismatch` | Le lien ne va pas chez la marque |
| 39 | `sig_phone_mismatch` | Pas le numéro de la marque |
| 40 | `sig_selection` | Offre trop belle |
| 41 | `sig_impersonation` | Se présente comme une société |
| 42 | `sig_call_number` | Vous fait appeler un numéro |
| 43 | `sig_urgency` | Vous presse |
| 44 | `sig_link_action` | Vous pousse à cliquer |

## Indices des liens

| N° | Fichier | Texte français |
| --- | --- | --- |
| 45 | `sig_reported` | Signalé comme dangereux |
| 46 | `sig_domain_new` | Site tout neuf |
| 47 | `sig_domain_not_found` | Site introuvable |
| 48 | `sig_user_content` | Page publiée par n’importe qui |
| 49 | `sig_shared_hosting` | Adresse partagée par beaucoup de sites |
| 50 | `sig_brand_lookalike` | Imite une marque |
| 51 | `sig_brand_typo` | Nom de marque mal écrit |
| 52 | `sig_brand_name` | Utilise le nom d’une marque |
| 53 | `sig_shortener` | Destination cachée |
| 54 | `sig_redirect` | Renvoie vers un autre site |
| 55 | `sig_apk` | Installe une application |
| 56 | `sig_bait_words` | Mots pièges |
| 57 | `sig_deceptive_address` | Adresse trompeuse |
| 58 | `sig_numeric_address` | Adresse en chiffres |
| 59 | `sig_trick_letters` | Lettres trompeuses |
| 60 | `sig_unencrypted` | Connexion non protégée |
| 61 | `sig_odd_address` | Adresse inhabituelle |
| 62 | `sig_too_long` | Lien très long |
| 63 | `sig_email` | Adresse e-mail, pas un site |
| 64 | `sig_not_web` | Pas un lien internet |

## Indices des applications

| N° | Fichier | Texte français |
| --- | --- | --- |
| 65 | `sig_apk_not_from_store` | Hors du Play Store |
| 66 | `sig_apk_brand` | Se fait passer pour une marque |
| 67 | `sig_apk_fake` | Fausse appli de marque |
| 68 | `sig_apk_reads_sms` | Lit vos SMS |
| 69 | `sig_apk_sends_sms` | Envoie des SMS |
| 70 | `sig_apk_accessibility` | Contrôle l’écran |
| 71 | `sig_apk_notifications` | Lit vos notifications |
| 72 | `sig_apk_overlay` | Fausses fenêtres |
| 73 | `sig_apk_device_admin` | Bloque le téléphone |
| 74 | `sig_apk_installs_apps` | Installe d’autres applis |
| 75 | `sig_apk_calls` | Compose des codes |
| 76 | `sig_apk_contacts` | Lit vos contacts |
| 77 | `sig_apk_debug` | Clé d’essai |
| 78 | `sig_apk_old_target` | Évite les autorisations |
| 79 | `sig_apk_stealer` | Vole l’argent mobile |

## Indices des messages

| N° | Fichier | Texte français |
| --- | --- | --- |
| 80 | `sig_fake_alert` | Fausse alerte de virus |

## Que faire

| N° | Fichier | Texte français |
| --- | --- | --- |
| 81 | `act_ignore_fake_alert` | N’installez rien, fermez la page |

## Indices des messages

| N° | Fichier | Texte français |
| --- | --- | --- |
| 82 | `sig_fake_relative` | Faux proche qui demande de l’argent |
| 83 | `sig_money_ask` | Demande de l’argent à un proche |
| 84 | `sig_new_number` | Dit avoir changé de numéro |
| 85 | `sig_distress` | Raconte un malheur |

## Que faire

| N° | Fichier | Texte français |
| --- | --- | --- |
| 86 | `act_call_usual_number` | Appelez la personne sur son numéro habituel |

## Langues

| Dossier | Langue |
| --- | --- |
| `mos` | Mooré |
| `dyu` | Dioula |
| `ful` | Fulfuldé |
