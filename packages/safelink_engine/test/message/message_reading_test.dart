import 'package:safelink_engine/safelink_engine.dart';
import 'package:test/test.dart';

void main() {
  final analyzer = MessageAnalyzer();
  final context = AnalysisContext(clock: () => DateTime.utc(2026, 12, 7));
  MessageAnalysisResult analyze(String text) => analyzer.analyze(text, context);
  String sentence(String text, SentenceReading r) =>
      text.substring(r.span.start, r.span.end);
  List<String> codes(MessageAnalysisResult r) => [
    for (final f in r.findings) f.signal.code,
  ];

  group('faux proche', () {
    test('changement de numéro + demande d’argent : indice fort', () {
      const text =
          'Mon frère c’est moi Ali, j’ai changé de numéro. Je suis à '
          'l’hôpital, aide-moi avec 15 000 F, je te rembourse demain.';
      final r = analyze(text);
      expect(r.verdict, MessageVerdict.highRiskMessage);
      expect(
        codes(r),
        containsAll([
          MessageSignalCodes.fakeRelative,
          MessageSignalCodes.newNumber,
          MessageSignalCodes.distress,
        ]),
      );
      expect(
        r.recommendedActions.map((a) => a.code),
        contains('CALL_USUAL_NUMBER'),
      );
    });

    test('téléphone emprunté et dépôt « sur ce numéro »', () {
      final r = analyze(
        'Bonsoir maman, mon téléphone est gâté, je t’écris avec le numéro '
        'd’un ami. Fais un dépôt de 10 000 sur ce numéro stp.',
      );
      expect(r.verdict, MessageVerdict.highRiskMessage);
      expect(codes(r), contains(MessageSignalCodes.fakeRelative));
    });

    test('demande d’argent avec une difficulté : indice moyen', () {
      final r = analyze(
        'Tonton, j’ai eu un accident. Dépanne-moi avec 20 000 pour '
        'l’ordonnance stp.',
      );
      expect(r.verdict, MessageVerdict.suspiciousMessage);
      final ask = r.findings.firstWhere(
        (f) => f.signal.code == MessageSignalCodes.moneyAsk,
      );
      expect(ask.signal.severity, Severity.medium);
    });

    test('demande d’argent seule, nouveau numéro seul : rien d’alarmant', () {
      expect(
        analyze('Papa, envoie-moi 5000 pour le transport stp.').verdict,
        MessageVerdict.noObviousSignals,
      );
      expect(
        analyze('Salut, c’est mon nouveau numéro, enregistre-le.').verdict,
        MessageVerdict.noObviousSignals,
      );
    });

    test('mise en garde et hypothèse ne comptent pas', () {
      const warning =
          'Attention : des escrocs écrivent « j’ai changé de numéro, '
          'envoie-moi 10 000 ». Appelez l’ancien numéro.';
      const hypothesis =
          'Si quelqu’un te dit qu’il a changé de numéro et te demande de '
          'l’argent, appelle-moi d’abord.';
      const warnings = [warning, hypothesis];
      for (final text in warnings) {
        final r = analyze(text);
        expect(r.verdict, MessageVerdict.noObviousSignals, reason: text);
        expect(codes(r), isNot(contains(MessageSignalCodes.fakeRelative)));
      }
    });

    test('un numéro de téléphone n’est pas une somme', () {
      final r = analyze('Envoie-moi un message au 70 21 43 65 ce soir.');
      expect(codes(r), isNot(contains(MessageSignalCodes.moneyAsk)));
    });

    test('anglais', () {
      final r = analyze(
        'Hi mum, it’s me, I lost my phone, this is my new number. Can you '
        'send me 50 dollars for a taxi?',
      );
      expect(r.verdict, MessageVerdict.highRiskMessage);
      expect(codes(r), contains(MessageSignalCodes.fakeRelative));
    });
  });

  group('lecture phrase par phrase', () {
    test('chaque phrase entière, avec son sens tiré de tout le message', () {
      const text =
          'Mon frère c’est moi Ali, j’ai changé de numéro. Je suis à '
          'l’hôpital, aide-moi avec 15 000 F, je te rembourse demain.';
      final readings = analyze(text).readings;
      expect(readings, hasLength(2));
      expect(
        sentence(text, readings[0]),
        'Mon frère c’est moi Ali, j’ai changé de numéro.',
      );
      expect(readings[0].meaning, SentenceMeaning.newNumber);
      expect(readings[0].severity, Severity.low);
      expect(
        sentence(text, readings[1]),
        'Je suis à l’hôpital, aide-moi avec 15 000 F, je te rembourse '
        'demain.',
      );
      expect(readings[1].meaning, SentenceMeaning.fakeRelative);
      expect(readings[1].meanings, contains(SentenceMeaning.distress));
      expect(readings[1].severity, Severity.high);
      expect(readings[1].excerpt, sentence(text, readings[1]));
      // Les passages précis restent dans la phrase.
      for (final r in readings) {
        for (final f in r.focus) {
          expect(r.span.contains(f), isTrue);
        }
      }
    });

    test('paiement aggravé : la phrase du paiement est la plus grave', () {
      const text =
          'Bonjour, ici le service des douanes. Votre moto est bloquée au '
          'port. Pour la libérer vous devez payer les frais de dédouanement '
          'de 25 000 F avant ce soir, sinon elle sera vendue aux enchères.';
      final r = analyze(text);
      expect(r.verdict, MessageVerdict.highRiskMessage);
      final readings = r.readings;
      expect(readings.first.meaning, SentenceMeaning.claimsOrganization);
      expect(readings.first.severity, Severity.low);
      final payment = readings.last;
      expect(sentence(text, payment), startsWith('Pour la libérer'));
      expect(payment.meaning, SentenceMeaning.paymentUnderThreat);
      expect(
        payment.meanings,
        containsAll([SentenceMeaning.threatens, SentenceMeaning.pressures]),
      );
      expect(payment.severity, Severity.high);
    });

    test('gain + frais : frais à l’avance', () {
      const text =
          'Félicitations, vous avez gagné une moto ! Payez 5 000 F de frais '
          'de dossier au 70 11 22 33 pour la recevoir.';
      final readings = analyze(text).readings;
      expect(readings.first.meaning, SentenceMeaning.promisesGain);
      expect(readings.last.meaning, SentenceMeaning.advanceFee);
      // Le numéro est masqué, la somme reste.
      expect(readings.last.excerpt, contains('5 000 F'));
      expect(readings.last.excerpt, isNot(contains('22 33')));
    });

    test('rien à lire sans indice ; lien déguisé (information) ignoré', () {
      expect(
        analyze('On se retrouve à 18 h devant le maquis ?').readings,
        isEmpty,
      );
      expect(
        analyze('Méfiez-vous de hxxp://bonus-gratuit[.]xyz.').readings,
        isEmpty,
      );
    });

    test('phrase citée marquée comme telle', () {
      const text = 'Il m’a écrit : "Envoyez-moi votre code secret."';
      final readings = analyze(text).readings;
      expect(readings, isNotEmpty);
      expect(readings.every((r) => r.quoted), isTrue);
    });

    test('chaque code d’indice a un sens', () {
      for (final code in MessageSignalCodes.all) {
        if (code == MessageSignalCodes.defangedLink) continue;
        expect(SentenceMeaning.ofCode, contains(code), reason: code);
      }
    });

    test('une lecture a toujours un sens', () {
      expect(
        () => SentenceReading(
          span: MessageSpan(0, 1),
          excerpt: 'x',
          meanings: const [],
          severity: Severity.low,
          focus: const [],
          quoted: false,
        ),
        throwsArgumentError,
      );
    });
  });
}
