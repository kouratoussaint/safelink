import 'package:safelink_engine/safelink_engine.dart';
import 'package:test/test.dart';

/// Texte lu sur la capture d'une fausse alerte Google (essai du porteur,
/// 04/12/2026), tel que la reconnaissance le rend : sans point entre les
/// blocs.
const _googleAlert =
    'wxyucheng.com/note Alerte de sécurité : votre Android a été piraté '
    'Assistance sécurité Google support@google.com pour moi Il y a une '
    'heure, nous avons détecté que votre appareil Android a été piraté par '
    "quelqu'un depuis China. Emplacement : China / Huizhou, IP : "
    '170.98.162.130 Nous avons trouvé des traces de logiciel malveillant '
    "capable d'accéder à distance à votre écran, de prendre des captures "
    'et de voler vos données personnelles et vos mots de passe. Supprimez '
    'les virus immédiatement. Si vous ignorez cette alerte, vous risquez '
    'de perdre l’accès à tous vos comptes. Supprimer les virus maintenant';

void main() {
  final now = DateTime.utc(2026, 12, 4, 17);
  final context = AnalysisContext(clock: () => now);
  final analyzer = MessageAnalyzer();
  MessageAnalysisResult analyze(String text) => analyzer.analyze(text, context);
  List<MessageFinding> alerts(String text) => [
    for (final f in analyze(text).findings)
      if (f.signal.code == MessageSignalCodes.fakeAlert) f,
  ];

  group('fausse alerte de virus', () {
    test('la capture du porteur : danger', () {
      final result = analyze(_googleAlert);
      expect(result.verdict, MessageVerdict.highRiskMessage);
      final alert = alerts(_googleAlert).single;
      expect(alert.signal.severity, Severity.high);
      expect(alert.category, MessageSignalCategory.fakeAlert);
      // L'affirmation et les ordres sont tous des passages relevés.
      final passages = [
        for (final s in alert.spans) _googleAlert.substring(s.start, s.end),
      ];
      expect(passages.join(' | '), contains('Android a été piraté'));
      expect(passages.join(' | '), contains('Supprimez les virus'));
      expect(
        result.recommendedActions.map((a) => a.code),
        contains('IGNORE_FAKE_ALERT'),
      );
    });

    test('affirmation et ordre : indice fort', () {
      const antivirus =
          'Attention ! Votre téléphone est infecté par 4 virus. Installez '
          'notre antivirus gratuit pour le nettoyer.';
      const spy =
          'Nous avons détecté un logiciel espion sur votre appareil. Appelez '
          'le support technique au plus vite.';
      const english =
          'Your phone has been infected. Remove the virus now by downloading '
          'our cleaner.';
      for (final text in [
        antivirus,
        spy,
        english,
        'We detected 3 viruses on your device. Call Microsoft support now.',
      ]) {
        final found = alerts(text);
        expect(found, isNotEmpty, reason: text);
        expect(found.single.signal.severity, Severity.high, reason: text);
        expect(
          analyze(text).verdict,
          MessageVerdict.highRiskMessage,
          reason: text,
        );
      }
    });

    test('affirmation seule : indice moyen', () {
      const text = 'Votre téléphone a été piraté, nous vous recontactons.';
      expect(alerts(text).single.signal.severity, Severity.medium);
      expect(analyze(text).verdict, MessageVerdict.suspiciousMessage);
    });

    test('conseils, mises en garde et nouvelles : rien', () {
      const warning =
          'Méfiez-vous des fausses alertes qui disent que votre téléphone est '
          'infecté et qu’il faut supprimer les virus.';
      for (final text in [
        warning,
        'Arnaque : des pages affirment que votre appareil a été piraté.',
        'Comment supprimer un virus de son ordinateur ? Voici nos conseils.',
        'Votre téléphone n’a pas été piraté : le code reçu était une erreur.',
        'Les chercheurs ont trouvé un nouveau virus de la grippe.',
        'Mon téléphone est tombé, l’écran est cassé.',
        'Beware of fake alerts saying your phone has been hacked.',
      ]) {
        expect(alerts(text), isEmpty, reason: text);
      }
    });
  });
}
