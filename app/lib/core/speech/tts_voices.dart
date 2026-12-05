import 'package:flutter/foundation.dart' show immutable;

/// Moteur de synthèse de Google (« Services vocaux Google »), dont les
/// voix récentes sont bien plus naturelles que celles de nombreux moteurs
/// installés d'office.
const googleTtsEngine = 'com.google.android.tts';

/// Voix de synthèse française proposée par le téléphone.
@immutable
final class TtsVoice {
  /// Crée la voix.
  const new({
    required this.name,
    required this.locale,
    this.quality = 0,
    this.networkRequired = false,
    this.installed = true,
  });

  /// Lit une voix telle que flutter_tts la décrit ; `null` si elle n'est
  /// pas française.
  static TtsVoice? fromPlatform(Object? raw) {
    if (raw is! Map) return null;
    final name = raw['name'];
    final locale = raw['locale'];
    if (name is! String || locale is! String) return null;
    if (!locale.toLowerCase().startsWith('fr')) return null;
    final features = '${raw['features'] ?? ''}';
    return TtsVoice(
      name: name,
      locale: locale,
      quality: switch (raw['quality']) {
        'very high' => 5,
        'high' => 4,
        'normal' => 3,
        'low' => 2,
        'very low' => 1,
        _ => 0,
      },
      networkRequired: '${raw['network_required']}' == '1',
      installed: !features.split('\t').contains('notInstalled'),
    );
  }

  /// Nom technique (pour `setVoice`).
  final String name;

  /// Langue et pays (`fr-FR`, `fr-CA`…).
  final String locale;

  /// Qualité annoncée, de 0 (inconnue) à 5 (très haute).
  final int quality;

  /// Vrai si la voix a besoin d'Internet.
  final bool networkRequired;

  /// Faux si la voix doit d'abord être téléchargée.
  final bool installed;

  /// Voix naturelle : qualité haute ou très haute.
  bool get natural => quality >= 4;

  /// Rang : qualité d'abord, puis sans Internet, puis français de France
  /// (le plus proche de l'accent entendu au Burkina Faso).
  int get score =>
      quality * 10 +
      (networkRequired ? 0 : 5) +
      (locale.toLowerCase() == 'fr-fr' ? 2 : 0);

  /// Description pour `setVoice`.
  Map<String, String> get platform => {'name': name, 'locale': locale};

  @override
  bool operator ==(Object other) =>
      other is TtsVoice && other.name == name && other.locale == locale;

  @override
  int get hashCode => Object.hash(name, locale);

  @override
  String toString() => 'TtsVoice($name, $locale, $quality)';
}

/// Voix françaises installées, la meilleure d'abord.
List<TtsVoice> frenchVoices(Object? raw) {
  if (raw is! List) return const [];
  final voices = {
    for (final item in raw)
      if (TtsVoice.fromPlatform(item) case final voice? when voice.installed)
        voice,
  }.toList()..sort((a, b) => b.score.compareTo(a.score));
  return voices;
}
