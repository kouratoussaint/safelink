import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_zxing/flutter_zxing.dart';
import 'package:safelink/features/scanner/qr_payload.dart';

/// Le lecteur natif zxing-cpp (flutter_zxing), tel que le scanner l'emploie,
/// sur des prises de vue difficiles de l'essai comparatif (ADR 0003).
void main() {
  const drive =
      'https://drive.google.com/file/d/1aBcDeFgHiJkLmNoPqRsTuVwXyZ0123456/'
      'view?usp=sharing';
  const reader = BarcodeReader(formats: {BarcodeFormat.qrCode});

  Future<String?> read(String name) async {
    final bytes = File('test/fixtures/qr/$name').readAsBytesSync();
    return (await reader.read(bytes))?.text;
  }

  test('codes difficiles lus', () async {
    expect(await read('loin-drive.jpg'), drive);
    expect(await read('nuit-drive.jpg'), drive);
    expect(await read('biais50-drive.jpg'), drive);
    expect(
      await read('pale-moyen.jpg'),
      'https://wa.me/22670123456?text=Bonjour',
    );
  });

  test('image sans code : rien d’inventé', () async {
    expect(await read('vide2.jpg'), isNull);
  });

  test('réseau Wi-Fi reconnu, mot de passe jamais lu', () async {
    final text = await read('net-wifi.jpg');
    expect(text, startsWith('WIFI:'));
    expect(QrPayload.of(text!), const QrWifi('Maquis_Wifi'));
  });
}
