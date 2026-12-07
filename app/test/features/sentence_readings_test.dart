import 'package:flutter_test/flutter_test.dart';
import 'package:safelink/features/results/sentence_readings.dart';

void main() {
  test('une somme n’est jamais coupée', () {
    expect(
      keepSumsTogether('aide-moi avec 1 500 000 F ou 15 000 FCFA, à 10 h'),
      'aide-moi avec 1 500 000 F ou 15 000 FCFA, '
      'à 10 h',
    );
    expect(keepSumsTogether('70 12 34 56'), '70 12 34 56');
  });
}
