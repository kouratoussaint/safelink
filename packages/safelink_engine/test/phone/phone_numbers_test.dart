import 'package:safelink_engine/safelink_engine.dart';
import 'package:test/test.dart';

void main() {
  const describer = PhoneNumberDescriber();

  group('plan de numérotation du Burkina Faso', () {
    test('chaque préfixe mobile a son opérateur, dans le bon ordre', () {
      final byOperator = <PhoneOperator, List<String>>{};
      for (final MapEntry(key: prefix, value: operator)
          in BurkinaNumberingPlan.mobile.entries) {
        byOperator.putIfAbsent(operator, () => []).add(prefix);
      }
      // Tableau de docs/MESSAGE_RULES.md (plan du 4 mai 2023).
      expect(byOperator[PhoneOperator.moov], [
        '01', '02', '03', '50', '51', '52', '60', '61', '62', '63', //
        '70', '71', '72', '73',
      ]);
      expect(byOperator[PhoneOperator.orange], [
        '05', '06', '07', '54', '55', '56', '57', '64', '65', '66', //
        '67', '74', '75', '76', '77',
      ]);
      expect(byOperator[PhoneOperator.telecel], ['58', '68', '69', '78', '79']);
      expect(
        BurkinaNumberingPlan.mobile.keys.toSet().intersection(
          BurkinaNumberingPlan.fixed,
        ),
        isEmpty,
      );
    });

    test('opérateurs et marques de référence', () {
      for (final operator in PhoneOperator.values) {
        expect(PhoneOperator.ofBrand(operator.brandId), operator);
        expect(
          BrandRegistry.embedded.brands.map((b) => b.id),
          contains(operator.brandId),
        );
      }
      expect(PhoneOperator.ofBrand('coris_bank'), isNull);
    });
  });

  group('description d’un numéro', () {
    test('mobiles : opérateur, masqués au milieu', () {
      expect(
        describer.describe('70123456'),
        const PhoneNumberInfo(
          kind: PhoneNumberKind.mobile,
          operator: PhoneOperator.moov,
          masked: '70 •• •• 56',
        ),
      );
      expect(
        describer.describe('+22607123499'),
        const PhoneNumberInfo(
          kind: PhoneNumberKind.mobile,
          operator: PhoneOperator.orange,
          masked: '+226 07 •• •• 99',
        ),
      );
      expect(describer.describe('78000001').operator, PhoneOperator.telecel);
      expect(describer.describe('55000001').operator, PhoneOperator.orange);
      expect(describer.describe('50000001').operator, PhoneOperator.moov);
    });

    test('fixe, hors plan, mauvaise longueur', () {
      expect(
        describer.describe('25301234'),
        const PhoneNumberInfo(
          kind: PhoneNumberKind.fixed,
          masked: '25 •• •• 34',
        ),
      );
      expect(describer.describe('20981234').kind, PhoneNumberKind.fixed);
      expect(describer.describe('24451234').kind, PhoneNumberKind.fixed);
      for (final digits in ['04123456', '53123456', '90123456', '12345678']) {
        final info = describer.describe(digits);
        expect(info.kind, PhoneNumberKind.unassigned, reason: digits);
        expect(info.operator, isNull);
      }
      expect(
        describer.describe('+2267012345'),
        const PhoneNumberInfo(
          kind: PhoneNumberKind.unassigned,
          masked: '+226 •• •• 45',
        ),
      );
      expect(describer.describe('+226701').masked, '+226 •• •• ••');
    });

    test('étrangers : indicatif et pays, jamais le numéro', () {
      expect(
        describer.describe('+2250701020304'),
        const PhoneNumberInfo(
          kind: PhoneNumberKind.foreign,
          countryCode: '225',
          country: 'Côte d’Ivoire',
          masked: '+225 •• •• 04',
        ),
      );
      final france = describer.describe('+33612345678');
      expect(france.countryCode, '33');
      expect(france.country, 'France');
      expect(france.masked, '+33 •• •• 78');
      expect(describer.describe('+14155550123').countryCode, '1');
      expect(
        describer.describe('+79161234567').country,
        'Russie ou Kazakhstan',
      );
      expect(describer.describe('+2348031234567').country, 'Nigéria');
      // Indicatif attribué mais sans nom dans SafeLink.
      final iceland = describer.describe('+3545551234');
      expect(iceland.countryCode, '354');
      expect(iceland.country, isNull);
      expect(iceland.toString(), isNot(contains('5551234')));
    });

    test('indicatifs : un, deux ou trois chiffres, sans chevauchement', () {
      expect(CountryCodes.of('14155550123'), '1');
      expect(CountryCodes.of('33612345678'), '33');
      expect(CountryCodes.of('2250701020304'), '225');
      expect(CountryCodes.of('3'), '3');
      expect(CountryCodes.of(''), '');
      expect(CountryCodes.of('22'), '22');
      for (final code in CountryCodes.names.keys) {
        expect(CountryCodes.of('${code}12345678'), code, reason: code);
      }
      for (final code in CountryCodes.twoDigits) {
        expect(CountryCodes.oneDigit, isNot(contains(code[0])), reason: code);
      }
    });
  });
}
