import 'package:flutter/foundation.dart' show immutable;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:safelink/features/community/remote_catalog.dart';
import 'package:safelink/l10n/generated/app_localizations.dart';

/// Numéro officiel d'un service client, relevé sur une source de la
/// marque elle-même. SafeLink n'appelle jamais : il ouvre le clavier
/// d'appel avec le numéro, et la personne appelle elle-même.
@immutable
final class OfficialNumber {
  /// Crée le numéro.
  const new({
    required this.id,
    required this.name,
    required this.purpose,
    required this.display,
    required this.dial,
    required this.source,
    this.sort = 0,
    this.published = true,
    this.updatedAt,
  });

  /// Numéro d'une ligne de `official_numbers` (console) ; `null` s'il est
  /// invalide.
  static OfficialNumber? fromRow(Map<String, Object?> row) {
    final id = row['id'];
    final name = row['name'];
    final purpose = row['purpose'];
    final display = row['display'];
    final dial = row['dial'];
    final source = row['source'];
    if (id is! String ||
        name is! String ||
        purpose is! String ||
        display is! String ||
        dial is! String ||
        source is! String ||
        !validDial(dial) ||
        !source.startsWith('https://')) {
      return null;
    }
    return OfficialNumber(
      id: id,
      name: name,
      purpose: purpose,
      display: display,
      dial: dial,
      source: source,
      sort: switch (row['sort']) {
        final num n => n.toInt(),
        _ => 0,
      },
      published: row['published'] != false,
      updatedAt: DateTime.tryParse(row['updated_at'] as String? ?? ''),
    );
  }

  /// Dernière modification (console) ; nulle pour les numéros intégrés.
  final DateTime? updatedAt;

  /// Nom du site de [source] (« orange.bf »).
  String get sourceHost {
    final host = Uri.tryParse(source)?.host ?? '';
    return host.startsWith('www.') ? host.substring(4) : host;
  }

  /// Identifiant stable.
  final String id;

  /// Marque.
  final String name;

  /// À quoi sert le numéro (une ligne courte).
  final String purpose;

  /// Numéro tel qu'affiché.
  final String display;

  /// Numéro composé.
  final String dial;

  /// Page officielle où il a été relevé.
  final String source;

  /// Rang dans la liste.
  final int sort;

  /// Montré dans l'appli.
  final bool published;

  /// Champs envoyés à `admin_number_save`.
  Map<String, Object?> toSave() => {
    'p_id': id,
    'p_name': name,
    'p_purpose': purpose,
    'p_display': display,
    'p_dial': dial,
    'p_source': source,
    'p_published': published,
  };

  /// Vrai si [dial] a la forme d'un numéro à composer : chiffres
  /// seulement, « + » permis au début (ni « * » ni « # » : pas de code
  /// USSD).
  static bool validDial(String dial) =>
      RegExp(r'^\+?[0-9]{3,15}$').hasMatch(dial);
}

/// Numéros livrés avec l'appli, relevés le 05/12/2026 et validés par le
/// porteur : montrés tant que la console n'a rien envoyé (premier
/// lancement hors ligne).
List<OfficialNumber> builtInNumbers(AppLocalizations l10n) => [
  OfficialNumber(
    id: 'orange-money',
    name: 'Orange Money',
    purpose: l10n.officialNumberPurposeOrangeMoney,
    display: '127',
    dial: '127',
    source: 'https://www.orange.bf/fr/codes-utiles-new.html',
    sort: 10,
  ),
  OfficialNumber(
    id: 'orange',
    name: 'Orange',
    purpose: l10n.officialNumberPurposeOrange,
    display: '121',
    dial: '121',
    source: 'https://www.orange.bf/fr/codes-utiles-new.html',
    sort: 20,
  ),
  OfficialNumber(
    id: 'moov',
    name: 'Moov Africa (Moov Money)',
    purpose: l10n.officialNumberPurposeMoov,
    display: '25 33 40 01',
    dial: '+22625334001',
    source: 'https://www.moov-africa.bf',
    sort: 30,
  ),
  OfficialNumber(
    id: 'wave',
    name: 'Wave',
    purpose: l10n.officialNumberPurposeWave,
    display: '80 00 12 57',
    dial: '80001257',
    source: 'https://apps.apple.com/app/id1523884528',
    sort: 40,
  ),
  OfficialNumber(
    id: 'coris',
    name: 'Coris Bank (Coris Money)',
    purpose: l10n.officialNumberPurposeCoris,
    display: '25 49 10 00',
    dial: '+22625491000',
    source: 'https://coris.bank/en/contact-us/',
    sort: 50,
  ),
];

/// Lignes de `official_numbers`, gardées sur le téléphone (dernière liste
/// reçue de la console).
final NotifierProvider<TeamRowsController, List<Map<String, Object?>>>
teamNumberRowsProvider = NotifierProvider(
  () => TeamRowsController(TeamTables.numbers),
);

/// Numéros montrés dans la fiche d'urgence : ceux de la console s'il y en
/// a, sinon ceux de l'appli ; dans l'ordre choisi dans la console.
List<OfficialNumber> officialNumbers(AppLocalizations l10n, WidgetRef ref) {
  final team = [
    for (final row in ref.watch(teamNumberRowsProvider))
      if (OfficialNumber.fromRow(row) case final n? when n.published) n,
  ]..sort((a, b) => a.sort.compareTo(b.sort));
  return team.isEmpty ? builtInNumbers(l10n) : team;
}
