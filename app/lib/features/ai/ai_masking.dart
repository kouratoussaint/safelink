import 'package:safelink_engine/safelink_engine.dart';

// Masquage avant l'envoi à l'IA (ADR 0028) : numéros de téléphone, codes,
// adresses e-mail et valeurs privées des liens ne quittent pas le
// téléphone. Les montants restent : ils aident à reconnaître l'arnaque.

/// Numéro de téléphone : indicatif +226 / 00226 facultatif, puis 8 chiffres
/// (groupés ou non) ; ou toute suite de 9 à 15 chiffres.
final _phone = RegExp(
  r'(?<![\d*#])(?:(?:\+|00)\s?\d{1,3}[\s.-]?)?(?:\d{2}[\s.-]?){3}\d{2}(?![\d])'
  r'|(?<![\d*#])\d{9,15}(?!\d)',
);

/// Code : 4 à 8 chiffres seuls, qui ne sont pas un montant (« 5000 F »,
/// « 10000 FCFA »).
final _code = RegExp(
  r'(?<![\d.,])\d{4,8}(?![\d.,]|\s?(?:f\b|fcfa|cfa|xof|francs?)|\s?000)',
  caseSensitive: false,
);

/// Adresse e-mail : la partie avant « @ » est masquée, le domaine reste.
final _email = RegExp(r'[\w.+-]+@([\w-]+(?:\.[\w-]+)+)');

/// [text] prêt à être envoyé à l'IA : chaque lien de [links] remplacé par
/// sa forme aux valeurs privées masquées, puis numéros, codes et e-mails
/// masqués. Coupé à [maxLength] caractères.
String maskForAi(
  String text, {
  Iterable<LinkAssessment> links = const [],
  int maxLength = 3500,
}) {
  var masked = text.trim();
  // Les liens d'abord : leurs chiffres ne sont pas des numéros.
  final placeholders = <String, String>{};
  var index = 0;
  for (final link in links) {
    final written = link.link.written;
    final shown = link.result.technicalDetails?.displayUrl ?? written;
    if (written.isEmpty || !masked.contains(written)) continue;
    final key = '\u0000L${index++}\u0000';
    placeholders[key] = shown;
    masked = masked.replaceAll(written, key);
  }
  masked = masked
      .replaceAllMapped(_email, (m) => '[e-mail]@${m[1]}')
      .replaceAll(_phone, '[numéro]')
      .replaceAll(_code, '[code]');
  placeholders.forEach((key, shown) => masked = masked.replaceAll(key, shown));
  if (masked.length > maxLength) {
    masked = '${masked.substring(0, maxLength)}…';
  }
  return masked;
}
