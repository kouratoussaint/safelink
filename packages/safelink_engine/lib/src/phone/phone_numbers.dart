import 'package:meta/meta.dart';

/// Opérateur mobile du Burkina Faso, nommé par sa marque actuelle.
///
/// Le plan de numérotation garde les noms d'origine : « ONATEL S.A. » et
/// « Telemob (ONATEL S.A.) » sont Moov Africa (nouvelle marque d'Onatel
/// depuis le 1er janvier 2021) ; « Airtel Burkina S.A. » est Orange
/// Burkina Faso (rachat d'Airtel conclu le 22 juin 2016).
enum PhoneOperator {
  /// Moov Africa Burkina Faso (ex-Onatel, Telmob).
  moov('moov_africa', 'Moov', 'Moov Africa'),

  /// Orange Burkina Faso (ex-Airtel).
  orange('orange', 'Orange', 'Orange'),

  /// Telecel Faso.
  telecel('telecel_faso', 'Telecel', 'Telecel Faso');

  new(this.brandId, this.shortName, this.name);

  /// Identifiant de la marque dans `data/brands.json`.
  final String brandId;

  /// Nom court (« numéro Moov »).
  final String shortName;

  /// Nom de la marque (« un service de Moov Africa »).
  final String name;

  /// Opérateur de la marque [brandId], ou `null` si ce n'est pas un
  /// opérateur.
  static PhoneOperator? ofBrand(String brandId) {
    for (final operator in values) {
      if (operator.brandId == brandId) return operator;
    }
    return null;
  }
}

/// Plan national de numérotation du Burkina Faso : numéros à 8 chiffres,
/// sans préfixe national.
///
/// Source : plan notifié par l'ARCEP à l'UIT, dernière mise à jour du
/// 4 mai 2023 (attribution du préfixe 50), publié le 20 juin 2023
/// (https://www.itu.int/oth/T0202000021/fr), consulté le 01/12/2026.
abstract final class BurkinaNumberingPlan {
  /// Version citée dans les résultats.
  static const version = 'bf-2023-05-04';

  /// Page de l'UIT qui publie le plan.
  static const source = 'https://www.itu.int/oth/T0202000021/fr';

  /// Indicatif du pays.
  static const countryCode = '226';

  /// Longueur d'un numéro national.
  static const length = 8;

  /// Préfixes mobiles (2 premiers chiffres) et opérateur attributaire.
  static const mobile = <String, PhoneOperator>{
    '01': PhoneOperator.moov,
    '02': PhoneOperator.moov,
    '03': PhoneOperator.moov,
    '05': PhoneOperator.orange,
    '06': PhoneOperator.orange,
    '07': PhoneOperator.orange,
    '50': PhoneOperator.moov,
    '51': PhoneOperator.moov,
    '52': PhoneOperator.moov,
    '54': PhoneOperator.orange,
    '55': PhoneOperator.orange,
    '56': PhoneOperator.orange,
    '57': PhoneOperator.orange,
    '58': PhoneOperator.telecel,
    '60': PhoneOperator.moov,
    '61': PhoneOperator.moov,
    '62': PhoneOperator.moov,
    '63': PhoneOperator.moov,
    '64': PhoneOperator.orange,
    '65': PhoneOperator.orange,
    '66': PhoneOperator.orange,
    '67': PhoneOperator.orange,
    '68': PhoneOperator.telecel,
    '69': PhoneOperator.telecel,
    '70': PhoneOperator.moov,
    '71': PhoneOperator.moov,
    '72': PhoneOperator.moov,
    '73': PhoneOperator.moov,
    '74': PhoneOperator.orange,
    '75': PhoneOperator.orange,
    '76': PhoneOperator.orange,
    '77': PhoneOperator.orange,
    '78': PhoneOperator.telecel,
    '79': PhoneOperator.telecel,
  };

  /// Préfixes du téléphone fixe : zones occidentale (20), septentrionale
  /// et orientale (24), centrale (25).
  static const fixed = {'20', '24', '25'};
}

/// Indicatifs de pays (Recommandation UIT-T E.164).
///
/// Source : « Liste des indicatifs de pays de la Recommandation UIT-T
/// E.164 attribués », situation au 15 décembre 2016, annexe au Bulletin
/// d'exploitation de l'UIT n° 1114
/// (https://www.itu.int/dms_pub/itu-t/opb/sp/T-SP-E.164D-2016-PDF-F.pdf),
/// consultée le 01/12/2026. Les indicatifs ne se chevauchent pas : ceux
/// qui ne sont ni à un ni à deux chiffres en ont trois.
abstract final class CountryCodes {
  /// Liste de l'UIT.
  static const source =
      'https://www.itu.int/dms_pub/itu-t/opb/sp/T-SP-E.164D-2016-PDF-F.pdf';

  /// Indicatifs à un chiffre.
  static const oneDigit = {'1', '7'};

  /// Indicatifs à deux chiffres.
  static const twoDigits = {
    '20', '27', '30', '31', '32', '33', '34', '36', '39', '40', '41', //
    '43', '44', '45', '46', '47', '48', '49', '51', '52', '53', '54', '55',
    '56', '57', '58', '60', '61', '62', '63', '64', '65', '66', '81', '82',
    '84', '86', '90', '91', '92', '93', '94', '95', '98',
  };

  /// Nom court, en français, des pays les plus proches ou les plus cités ;
  /// les autres indicatifs sont montrés sans nom.
  static const names = <String, String>{
    '1': 'États-Unis, Canada ou Caraïbes',
    '7': 'Russie ou Kazakhstan',
    '20': 'Égypte',
    '27': 'Afrique du Sud',
    '30': 'Grèce',
    '31': 'Pays-Bas',
    '32': 'Belgique',
    '33': 'France',
    '34': 'Espagne',
    '39': 'Italie',
    '41': 'Suisse',
    '44': 'Royaume-Uni',
    '49': 'Allemagne',
    '55': 'Brésil',
    '61': 'Australie',
    '81': 'Japon',
    '86': 'Chine',
    '90': 'Turquie',
    '91': 'Inde',
    '92': 'Pakistan',
    '212': 'Maroc',
    '213': 'Algérie',
    '216': 'Tunisie',
    '218': 'Libye',
    '220': 'Gambie',
    '221': 'Sénégal',
    '222': 'Mauritanie',
    '223': 'Mali',
    '224': 'Guinée',
    '225': 'Côte d’Ivoire',
    '226': 'Burkina Faso',
    '227': 'Niger',
    '228': 'Togo',
    '229': 'Bénin',
    '230': 'Maurice',
    '231': 'Libéria',
    '232': 'Sierra Leone',
    '233': 'Ghana',
    '234': 'Nigéria',
    '235': 'Tchad',
    '236': 'Centrafrique',
    '237': 'Cameroun',
    '238': 'Cap-Vert',
    '239': 'Sao Tomé-et-Principe',
    '240': 'Guinée équatoriale',
    '241': 'Gabon',
    '242': 'Congo',
    '243': 'République démocratique du Congo',
    '244': 'Angola',
    '245': 'Guinée-Bissau',
    '248': 'Seychelles',
    '249': 'Soudan',
    '250': 'Rwanda',
    '251': 'Éthiopie',
    '252': 'Somalie',
    '253': 'Djibouti',
    '254': 'Kenya',
    '255': 'Tanzanie',
    '256': 'Ouganda',
    '257': 'Burundi',
    '258': 'Mozambique',
    '260': 'Zambie',
    '261': 'Madagascar',
    '262': 'La Réunion ou Mayotte',
    '263': 'Zimbabwe',
    '264': 'Namibie',
    '265': 'Malawi',
    '266': 'Lesotho',
    '267': 'Botswana',
    '268': 'Eswatini',
    '269': 'Comores',
    '351': 'Portugal',
    '352': 'Luxembourg',
    '961': 'Liban',
    '966': 'Arabie saoudite',
    '971': 'Émirats arabes unis',
    '972': 'Israël',
    '974': 'Qatar',
  };

  /// Indicatif au début de [digits] (chiffres seuls, sans `+`).
  static String of(String digits) {
    if (digits.isEmpty) return '';
    if (oneDigit.contains(digits.substring(0, 1))) {
      return digits.substring(0, 1);
    }
    if (digits.length < 2) return digits;
    if (twoDigits.contains(digits.substring(0, 2))) {
      return digits.substring(0, 2);
    }
    return digits.length < 3 ? digits : digits.substring(0, 3);
  }
}

/// Nature d'un numéro de téléphone.
enum PhoneNumberKind {
  /// Mobile du Burkina Faso, opérateur connu par le plan.
  mobile,

  /// Fixe du Burkina Faso.
  fixed,

  /// Numéro du Burkina Faso hors de toute série attribuée (ou mal formé).
  unassigned,

  /// Numéro d'un autre pays.
  foreign,
}

/// Description d'un numéro, sans le numéro en clair.
@immutable
final class PhoneNumberInfo {
  /// Crée une description.
  const new({
    required this.kind,
    required this.masked,
    this.operator,
    this.countryCode,
    this.country,
  });

  /// Nature du numéro.
  final PhoneNumberKind kind;

  /// Opérateur attributaire de la série (mobile du Burkina Faso).
  final PhoneOperator? operator;

  /// Indicatif d'un numéro étranger (`225`), sans `+`.
  final String? countryCode;

  /// Nom du pays d'un numéro étranger, s'il est connu.
  final String? country;

  /// Numéro masqué au milieu : `70 •• •• 56`, `+225 •• •• 04`.
  final String masked;

  @override
  bool operator ==(Object other) =>
      other is PhoneNumberInfo &&
      other.kind == kind &&
      other.operator == operator &&
      other.countryCode == countryCode &&
      other.country == country &&
      other.masked == masked;

  @override
  int get hashCode => Object.hash(kind, operator, countryCode, country, masked);

  // Le numéro masqué seulement.
  @override
  String toString() => 'PhoneNumberInfo(${kind.name}, $masked)';
}

/// Décrit un numéro repéré dans un message : opérateur selon le plan de
/// numérotation, fixe, étranger ou hors plan. Le numéro n'est jamais
/// rendu en clair.
///
/// L'opérateur est celui qui a reçu la série : n'importe qui peut avoir une
/// puce de cet opérateur. Un numéro ordinaire n'est donc jamais la preuve
/// d'un service officiel.
final class PhoneNumberDescriber {
  /// Crée le descripteur.
  const new();

  /// Deux chiffres masqués.
  static const hidden = '••';

  /// Décrit [digits] : chiffres seuls, précédés de `+` pour un numéro au
  /// format international (forme de `ExtractedPhoneNumber.digits`).
  PhoneNumberInfo describe(String digits) {
    final international = digits.startsWith('+');
    final bare = digits.replaceAll(RegExp('[^0-9]'), '');
    if (!international) return _national(bare, prefix: '');
    final code = CountryCodes.of(bare);
    final rest = bare.substring(code.length);
    if (code == BurkinaNumberingPlan.countryCode) {
      return _national(rest, prefix: '+$code ');
    }
    return PhoneNumberInfo(
      kind: PhoneNumberKind.foreign,
      countryCode: code,
      country: CountryCodes.names[code],
      masked: '+$code $hidden $hidden ${_tail(rest)}',
    );
  }

  PhoneNumberInfo _national(String number, {required String prefix}) {
    if (number.length != BurkinaNumberingPlan.length) {
      return PhoneNumberInfo(
        kind: PhoneNumberKind.unassigned,
        masked: '$prefix$hidden $hidden ${_tail(number)}'.trimLeft(),
      );
    }
    final head = number.substring(0, 2);
    final masked = '$prefix$head $hidden $hidden ${number.substring(6)}';
    final operator = BurkinaNumberingPlan.mobile[head];
    if (operator != null) {
      return PhoneNumberInfo(
        kind: PhoneNumberKind.mobile,
        operator: operator,
        masked: masked,
      );
    }
    return PhoneNumberInfo(
      kind: BurkinaNumberingPlan.fixed.contains(head)
          ? PhoneNumberKind.fixed
          : PhoneNumberKind.unassigned,
      masked: masked,
    );
  }

  /// Deux derniers chiffres, ou rien pour un numéro trop court.
  static String _tail(String number) =>
      number.length >= 6 ? number.substring(number.length - 2) : hidden;
}
