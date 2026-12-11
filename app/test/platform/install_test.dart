import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safelink/core/platform/platform_features.dart';
import 'package:safelink/core/web/web_media.dart';
import 'package:safelink/features/install/install_offer.dart';

import '../helpers/pump_app.dart';

// SafeLink Web, lot W2 : proposer l'installation à chaque ouverture, tant
// que le site n'est pas installé (iPhone), ou l'appli du Play Store
// (Android).
const _iphoneSafari =
    'Mozilla/5.0 (iPhone; CPU iPhone OS 18_5 like Mac OS X) '
    'AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.5 Mobile/15E148 '
    'Safari/604.1';
const _iphoneChrome =
    'Mozilla/5.0 (iPhone; CPU iPhone OS 18_5 like Mac OS X) '
    'AppleWebKit/605.1.15 (KHTML, like Gecko) CriOS/131.0.6778.73 '
    'Mobile/15E148 Safari/604.1';
const _iphoneFacebook =
    'Mozilla/5.0 (iPhone; CPU iPhone OS 18_5 like Mac OS X) '
    'AppleWebKit/605.1.15 (KHTML, like Gecko) Mobile/15E148 '
    '[FBAN/FBIOS;FBAV/490.0.0.38.109;FBBV/680000000] Safari/604.1';
const _ipadDesktop =
    'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 '
    '(KHTML, like Gecko) Version/18.5 Safari/605.1.15';
const _androidChrome =
    'Mozilla/5.0 (Linux; Android 14; TECNO KI5) AppleWebKit/537.36 '
    '(KHTML, like Gecko) Chrome/131.0.0.0 Mobile Safari/537.36';
const _windowsChrome =
    'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 '
    '(KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36';

const _web = PlatformFeatures(TargetPlatform.iOS, web: true);

void main() {
  test('offre selon le navigateur', () {
    expect(
      const BrowserInfo(userAgent: _iphoneSafari).offer,
      InstallOffer.iphoneSafari,
    );
    expect(
      const BrowserInfo(userAgent: _iphoneChrome).offer,
      InstallOffer.iphoneOtherBrowser,
    );
    expect(
      const BrowserInfo(userAgent: _iphoneFacebook).offer,
      InstallOffer.iphoneOtherBrowser,
    );
    // iPad en mode « ordinateur » : un Mac tactile.
    expect(
      const BrowserInfo(userAgent: _ipadDesktop, touchPoints: 5).offer,
      InstallOffer.iphoneSafari,
    );
    expect(const BrowserInfo(userAgent: _ipadDesktop).offer, InstallOffer.none);
    expect(
      const BrowserInfo(userAgent: _androidChrome).offer,
      InstallOffer.androidApp,
    );
    expect(
      const BrowserInfo(userAgent: _windowsChrome).offer,
      InstallOffer.none,
    );
    // Déjà installé : rien à proposer.
    expect(
      const BrowserInfo(userAgent: _iphoneSafari, standalone: true).offer,
      InstallOffer.none,
    );
  });

  test('copies .m4a des voix et des sons pour le site', () {
    expect(
      webAudioUrl('assets/voix/fr/0371789eb8a4.webm'),
      'voix/fr/0371789eb8a4.m4a',
    );
    expect(
      webAudioUrl('assets/sons/verdict_danger.ogg'),
      'sons/verdict_danger.m4a',
    );
  });

  testWidgets('iPhone dans Safari : le guide à l’ouverture, puis dans les '
      'Paramètres', (tester) async {
    await pumpSafeLinkApp(
      tester,
      platformFeatures: _web,
      browser: const BrowserInfo(userAgent: _iphoneSafari),
    );
    expect(
      find.text('Mettez SafeLink sur votre écran d’accueil'),
      findsOneWidget,
    );
    expect(find.text('Touchez le bouton Partager'), findsOneWidget);
    expect(find.text('Choisissez « Sur l’écran d’accueil »'), findsOneWidget);
    expect(find.text('Touchez « Ajouter »'), findsOneWidget);
    await tester.tap(find.text('Plus tard'));
    await tester.pumpAndSettle();
    expect(find.text('Touchez le bouton Partager'), findsNothing);

    await openSettings(tester);
    await tester.tap(find.text('Mettre SafeLink sur l’écran d’accueil'));
    await tester.pumpAndSettle();
    expect(find.text('Touchez le bouton Partager'), findsOneWidget);
  });

  testWidgets('iPhone dans Chrome ou Facebook : ouvrir d’abord dans Safari', (
    tester,
  ) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String?;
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
    await pumpSafeLinkApp(
      tester,
      platformFeatures: _web,
      browser: const BrowserInfo(userAgent: _iphoneFacebook),
    );
    expect(find.text('Ouvrez SafeLink dans Safari'), findsOneWidget);
    await tester.tap(find.text('Copier l’adresse'));
    await tester.pumpAndSettle();
    expect(copied, 'https://fasosoft.com/projets/safelink/app/');
  });

  testWidgets('Android : l’appli du Play Store', (tester) async {
    Uri? opened;
    await pumpSafeLinkApp(
      tester,
      platformFeatures: const PlatformFeatures(
        TargetPlatform.android,
        web: true,
      ),
      browser: const BrowserInfo(userAgent: _androidChrome),
      installOpener: (uri) {
        opened = uri;
        return true;
      },
    );
    expect(find.text('SafeLink existe en appli Android'), findsOneWidget);
    await tester.tap(find.text('Installer depuis le Play Store'));
    await tester.pumpAndSettle();
    expect(opened, playStorePage);
    expect(find.text('SafeLink existe en appli Android'), findsNothing);
  });

  testWidgets('déjà installé, ou appli Android : rien n’est proposé', (
    tester,
  ) async {
    await pumpSafeLinkApp(
      tester,
      platformFeatures: _web,
      browser: const BrowserInfo(userAgent: _iphoneSafari, standalone: true),
    );
    expect(find.text('Touchez le bouton Partager'), findsNothing);
    await openSettings(tester);
    expect(find.text('Mettre SafeLink sur l’écran d’accueil'), findsNothing);
  });

  testWidgets('appli Android (pas le site) : rien n’est proposé', (
    tester,
  ) async {
    await pumpSafeLinkApp(
      tester,
      browser: const BrowserInfo(userAgent: _androidChrome),
    );
    expect(find.text('SafeLink existe en appli Android'), findsNothing);
  });
}
