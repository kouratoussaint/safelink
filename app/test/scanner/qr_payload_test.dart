import 'package:flutter_test/flutter_test.dart';
import 'package:safelink/features/scanner/qr_payload.dart';
import 'package:safelink/features/share/shared_content.dart';
import 'package:safelink_engine/safelink_engine.dart';

void main() {
  group('QrPayload.of', () {
    test('lien et texte : vérifiés tels quels', () {
      expect(
        QrPayload.of('  https://lefaso.net/  '),
        const QrToCheck('https://lefaso.net/'),
      );
      expect(
        QrPayload.of('Bonjour, gagnez 50 000 F'),
        const QrToCheck('Bonjour, gagnez 50 000 F'),
      );
    });

    test('vide', () {
      expect(QrPayload.of(''), const QrEmpty());
      expect(QrPayload.of(' \n '), const QrEmpty());
      expect(QrPayload.of('tel:'), const QrEmpty());
      expect(QrPayload.of('SMSTO::'), const QrEmpty());
      expect(QrPayload.of('mailto:'), const QrEmpty());
    });

    test('numéro à appeler : le code USSD est rendu lisible', () {
      expect(
        QrPayload.of('tel:*144*2*1*70123456*5000%23'),
        const QrToCheck(
          'Appeler le *144*2*1*70123456*5000#',
          kind: QrKind.call,
        ),
      );
      expect(
        QrPayload.of('TEL:+22670123456'),
        const QrToCheck('Appeler le +22670123456', kind: QrKind.call),
      );
      // Pourcentage mal formé : texte gardé tel quel.
      expect(
        QrPayload.of('tel:*144%'),
        const QrToCheck('Appeler le *144%', kind: QrKind.call),
      );
    });

    test('SMS, deux écritures', () {
      expect(
        QrPayload.of('SMSTO:+22670123456:Envoyez le code recu'),
        const QrToCheck(
          'Envoyer un SMS au +22670123456 : Envoyez le code recu',
          kind: QrKind.sms,
        ),
      );
      expect(
        QrPayload.of('sms:+22670123456?body=Gagnant%20!'),
        const QrToCheck(
          'Envoyer un SMS au +22670123456 : Gagnant !',
          kind: QrKind.sms,
        ),
      );
    });

    test('e-mail', () {
      expect(
        QrPayload.of('mailto:info@exemple.bf?subject=Prix&body=Cliquez+ici'),
        const QrToCheck(
          'E-mail à info@exemple.bf : Prix : Cliquez ici',
          kind: QrKind.email,
        ),
      );
    });

    test('Wi-Fi : nom du réseau seulement, caractères protégés', () {
      expect(
        QrPayload.of('WIFI:T:WPA;S:Maquis_Wifi;P:motdepasse2026;;'),
        const QrWifi('Maquis_Wifi'),
      );
      expect(
        QrPayload.of(r'wifi:S:Chez\;Ali\:2;T:WPA;P:x;;'),
        const QrWifi('Chez;Ali:2'),
      );
      expect(QrPayload.of('WIFI:T:nopass;;'), const QrWifi(null));
      expect('${const QrWifi('x')}', isNot(contains('x')));
    });

    test('le texte n’apparaît pas dans les journaux', () {
      expect(
        '${QrPayload.of('https://secret.example/')}',
        isNot(contains('secret')),
      );
      expect('${const QrEmpty()}', 'QrEmpty');
    });
  });

  test('code USSD lu dans un QR code : repéré par l’analyse du message', () {
    final payload = QrPayload.of('tel:*144*2*1*70123456*5000%23') as QrToCheck;
    final plan = planShare(SharedText(payload.text, origin: ShareOrigin.qr));
    expect(plan, isA<AnalyzeShared>());
    final extraction = MessageExtractor().extract(
      MessagePreprocessor.prepare(payload.text),
    );
    expect(extraction.ussdCodes, isNotEmpty);
  });
}
