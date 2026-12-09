# ADR 0040 — DA « SafeLink Lumière — Console »

Date : 09/12/2026. Statut : acceptée.

## Contexte

Le porteur a validé le 08/12/2026, dans la discussion « Laboratoire », une
direction artistique pour l'onglet Alertes et la console : pistes C
(Alertes : en-tête avec mise en garde et filtres, liste groupée à image
carrée à gauche ; Tableau de bord : tuiles blanches « bento » et toutes les
statistiques). Charte : https://claude.ai/artifact/1JqUPBSqK3kgdYcANgwFcE ;
maquettes : https://claude.ai/artifact/6Zs1Rq3K6AEDtEB1cJ3PWL. Elle prolonge le
style « Lumière illustrée » de l'appli.

## Décision

Intégration en quatre lots, une PR chacun :

1. **Jetons et composants** : `LumiereTokens` (extension du thème),
   `LumiereSpace`, `LumiereType`, composants de `core/widgets/lumiere.dart` ;
   le thème clair de toute l'appli passe aux valeurs de la charte (accent
   `#0F7A6C`, encre `#0E1A2B`, gravités, ombres, sélecteurs segmentés
   « creux »). Le contour des éléments est foncé à `#7D8A9D` pour garder
   3:1 sur tous les fonds (la charte donne `#8592A5`, 3:1 sur blanc
   seulement ; gardé pour les champs).
2. Onglet Alertes de l'appli (piste C).
3. Tableau de bord et écrans de la console (onglets en cartes, examen d'un
   signalement en plein écran, fiche d'un compte, filtres du journal).
4. Photos de profil côté console, serveur compris (les modérateurs les
   voient aussi, choix du porteur du 09/12/2026).

## Conséquences

- Le thème sombre n'existe pas dans la charte : proposition « Lumière —
  Nuit » faite au Laboratoire et validée par le porteur le 09/12/2026 (PR
  n° 173, `docs/UI_UX.md`).
- Les textes restent ceux de l'ARB ; les tests de contraste couvrent les
  nouveaux jetons (`test/core/lumiere_test.dart`).
