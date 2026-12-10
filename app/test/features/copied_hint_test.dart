import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/core/feedback/taps.dart';
import 'package:safelink/features/home/copied_hint.dart';

import '../helpers/pump_app.dart';
import 'analysis_flow_test.dart' show scrollTo;

const linkTitle = 'Vous venez de copier un lien';

/// Presse-papiers simulé : compte les lectures du texte.
void installClipboard(WidgetTester tester, String? content, List<int> reads) {
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (call) async {
      if (call.method == 'Clipboard.getData') {
        reads.add(1);
        return content == null ? null : {'text': content};
      }
      return null;
    },
  );
  addTearDown(
    () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      null,
    ),
  );
}

CopiedClip clip({
  CopiedKind kind = CopiedKind.link,
  int stamp = 1765400000000,
  Duration age = const Duration(seconds: 20),
}) => CopiedClip(kind: kind, stamp: stamp, age: age);

/// L'utilisateur quitte SafeLink puis y revient.
Future<void> leaveAndReturn(WidgetTester tester) async {
  const [
    AppLifecycleState.inactive,
    AppLifecycleState.hidden,
    AppLifecycleState.paused,
    AppLifecycleState.hidden,
    AppLifecycleState.inactive,
    AppLifecycleState.resumed,
  ].forEach(tester.binding.handleAppLifecycleStateChanged);
  await tester.pumpAndSettle();
}

Finder verifyButton(String label) => find.ancestor(
  of: find.text(label),
  matching: find.bySubtype<ButtonStyleButton>(),
);

void main() {
  setUp(() => lastOwnCopy = null);

  testWidgets('lien copié : le texte n’est lu qu’en touchant « Vérifier »', (
    tester,
  ) async {
    final reads = <int>[];
    installClipboard(tester, 'https://orange-verif.top/login', reads);
    final prefs = await pumpSafeLinkApp(
      tester,
      copiedClips: FakeCopiedClips(clip()),
    );
    expect(find.text(linkTitle), findsOneWidget);
    expect(find.text('Le vérifier avant de l’ouvrir ?'), findsOneWidget);
    expect(reads, isEmpty);

    await tester.tap(verifyButton('Vérifier le lien copié'));
    await tester.pumpAndSettle();
    expect(reads, hasLength(1));
    await scrollTo(tester, find.text('Le vrai site'));
    expect(find.text('Le vrai site'), findsOneWidget);
    expect(prefs.getInt(CopiedHintController.storageKey), 1765400000000);

    // De retour à l'accueil, la même copie n'est plus proposée.
    await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      'flutter/navigation',
      const JSONMethodCodec().encodeMethodCall(const MethodCall('popRoute')),
      (_) {},
    );
    await tester.pumpAndSettle();
    expect(find.text('Lien ou message'), findsOneWidget);
    expect(find.text(linkTitle), findsNothing);
  });

  testWidgets('la croix écarte cette copie, pas la suivante', (tester) async {
    final source = FakeCopiedClips(clip());
    final prefs = await pumpSafeLinkApp(tester, copiedClips: source);
    await tester.tap(find.byTooltip('Ne pas vérifier'));
    await tester.pumpAndSettle();
    expect(find.text(linkTitle), findsNothing);
    expect(prefs.getInt(CopiedHintController.storageKey), 1765400000000);

    await leaveAndReturn(tester);
    expect(find.text(linkTitle), findsNothing);

    // Nouvelle copie faite ailleurs, puis retour dans SafeLink.
    source.clip = clip(stamp: 1765400060000);
    await leaveAndReturn(tester);
    expect(find.text(linkTitle), findsOneWidget);
  });

  testWidgets('Android 11 et moins : « du texte »', (tester) async {
    await pumpSafeLinkApp(
      tester,
      copiedClips: FakeCopiedClips(clip(kind: CopiedKind.text)),
    );
    expect(find.text('Vous venez de copier du texte'), findsOneWidget);
    expect(verifyButton('Vérifier le texte copié'), findsOneWidget);
  });

  testWidgets('pas de bandeau pour une vieille copie', (tester) async {
    await pumpSafeLinkApp(
      tester,
      copiedClips: FakeCopiedClips(clip(age: const Duration(hours: 2))),
    );
    expect(find.text(linkTitle), findsNothing);
  });

  testWidgets('pas de bandeau pour ce que SafeLink vient de copier', (
    tester,
  ) async {
    final now = DateTime.now();
    lastOwnCopy = now;
    await pumpSafeLinkApp(
      tester,
      copiedClips: FakeCopiedClips(
        clip(stamp: now.millisecondsSinceEpoch + 800),
      ),
    );
    expect(find.text(linkTitle), findsNothing);
  });

  test('lecture de la réponse d’Android', () {
    expect(
      CopiedClip.fromPlatform({'kind': 'link', 'stamp': 5, 'age': 1000}),
      clip(stamp: 5),
    );
    expect(
      CopiedClip.fromPlatform({'kind': 'text', 'stamp': 5, 'age': 1000})?.kind,
      CopiedKind.text,
    );
    expect(CopiedClip.fromPlatform(null), isNull);
    expect(
      CopiedClip.fromPlatform({'kind': 'image', 'stamp': 5, 'age': 0}),
      isNull,
    );
    expect(
      CopiedClip.fromPlatform({'kind': 'link', 'stamp': 0, 'age': 0}),
      isNull,
    );
  });
}
