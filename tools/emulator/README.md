# Tests sur émulateur

Tests de bout en bout du vrai APK sur émulateurs Android 7.0 (API 24) et
Android 16 (API 36), lancés par `.github/workflows/emulator.yml` (issue #29).

`run_tests.py` pilote SafeLink par `adb` et lit l'écran par `uiautomator`.
Il couvre ce que les tests d'écran (`flutter test`) ne voient pas :

| Test | Ce qui est vérifié |
| --- | --- |
| installation | installation neuve, présentation jusqu'à l'accueil |
| partage à chaud | lien partagé à SafeLink déjà ouvert : analyse, Retour vers l'accueil |
| partage à froid | lien partagé à SafeLink fermé : démarrage par le partage |
| plusieurs liens | écran « Partage reçu », analyse du message entier |
| message | message sans lien partagé à froid : analysé comme un message |
| photo | image partagée inaccessible : « Image illisible », rien d'inventé |
| partage_image | résultat d'un lien partagé en image : aperçu, puis menu de partage d'Android ouvert (FileProvider, image dessinée sur l'appareil) |
| capture | capture d'un faux SMS (`capture-sms.png`, inventée) ajoutée à la galerie puis partagée : texte lu par Tesseract sur l'émulateur (lien recollé, code USSD), montré, puis vérifié ; durée de lecture affichée |
| sélection de texte | « Vérifier avec SafeLink » (`PROCESS_TEXT`), titre « Texte sélectionné » |
| panneau rapide | tuile du volet (Android 10 et suivants) ou ouverture directe ; presse-papiers vide expliqué ; « Fermer » |
| bulle | indisponible avant Android 8 ; sinon activée, service et notification présents, puis désactivée |
| scanner | caméra autorisée : consigne visible ; refusée : explication et photo proposées |
| aucun plantage | aucune exception fatale ni ANR de SafeLink dans le journal Android |

L'APK des tests est construit avec `--dart-define=SAFELINK_E2E=true` : l'arbre
d'accessibilité de Flutter reste construit, pour que `uiautomator` le lise.
Ce réglage n'existe pas dans les APK distribués.

Les résultats (tableau, captures d'écran et contenu de l'écran à la fin de
chaque test, journal Android) sont joints à chaque exécution :
artefacts `emulateur-api-24` et `emulateur-api-36`.

En local, avec un émulateur démarré et un APK x86_64 :

```sh
cd app
flutter build apk --release --target-platform android-x64 --dart-define=SAFELINK_E2E=true
cd ..
python3 tools/emulator/run_tests.py --apk app/build/app/outputs/flutter-apk/app-release.apk --api 36 --out /tmp/resultats
```
