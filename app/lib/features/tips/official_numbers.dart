import 'package:flutter/foundation.dart' show immutable;

/// Numéro officiel d'un service client, relevé sur une source de la
/// marque elle-même. SafeLink n'appelle jamais : il ouvre le clavier
/// d'appel avec le numéro, et la personne appelle elle-même.
@immutable
final class OfficialNumber {
  /// Crée le numéro.
  const new({
    required this.id,
    required this.name,
    required this.display,
    required this.dial,
    required this.source,
  });

  /// Identifiant stable (texte « à quoi il sert » dans les traductions).
  final String id;

  /// Marque.
  final String name;

  /// Numéro tel qu'affiché.
  final String display;

  /// Numéro composé.
  final String dial;

  /// Page officielle où il a été relevé (05/12/2026).
  final String source;
}

/// Numéros officiels des services clients d'argent mobile, relevés le
/// 05/12/2026 et validés par le porteur avant publication.
abstract final class OfficialNumbers {
  /// Liste affichée dans la fiche d'urgence.
  static const all = <OfficialNumber>[
    OfficialNumber(
      id: 'orangeMoney',
      name: 'Orange Money',
      display: '127',
      dial: '127',
      source: 'https://www.orange.bf/fr/codes-utiles-new.html',
    ),
    OfficialNumber(
      id: 'orange',
      name: 'Orange',
      display: '121',
      dial: '121',
      source: 'https://www.orange.bf/fr/codes-utiles-new.html',
    ),
    OfficialNumber(
      id: 'moov',
      name: 'Moov Africa (Moov Money)',
      display: '25 33 40 01',
      dial: '+22625334001',
      source: 'https://www.moov-africa.bf',
    ),
    OfficialNumber(
      id: 'wave',
      name: 'Wave',
      display: '80 00 12 57',
      dial: '80001257',
      source: 'https://apps.apple.com/app/id1523884528',
    ),
    OfficialNumber(
      id: 'coris',
      name: 'Coris Bank (Coris Money)',
      display: '25 49 10 00',
      dial: '+22625491000',
      source: 'https://coris.bank/en/contact-us/',
    ),
  ];

  /// Vrai si [dial] est l'un des numéros ci-dessus : le clavier d'appel ne
  /// s'ouvre pour aucun autre.
  static bool allows(String dial) => all.any((n) => n.dial == dial);
}
