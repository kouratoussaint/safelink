import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safelink/core/platform/platform_features.dart';

import '../features/analysis_flow_test.dart' as flow;
import '../helpers/pump_app.dart';

// Appli iPhone (ADR 0041) : photo lue par Vision, documents, caméra et
// partage par les canaux Swift d'`AppDelegate.swift` ; ce qui n'existe que
// sur Android reste caché.

void main() {
  const iphone = PlatformFeatures(TargetPlatform.iOS);

  test('sur iPhone : photo, QR code, documents ; rien de propre à Android', () {
    expect(iphone.iphone, isTrue);
    expect(iphone.web || iphone.desktop, isFalse);
    expect([
      iphone.cameraScanner,
      iphone.captureReading,
      iphone.documentCheck,
      iphone.profilePhoto,
    ], everyElement(isTrue));
    expect([
      iphone.apkCheck,
      iphone.installedApps,
      iphone.systemShortcuts,
      iphone.scamNotifications,
      iphone.inAppUpdates,
    ], everyElement(isFalse));
    // Safari sur iPhone n'est pas l'appli.
    expect(
      const PlatformFeatures(TargetPlatform.iOS, web: true).iphone,
      isFalse,
    );
    expect(const PlatformFeatures(TargetPlatform.android).iphone, isFalse);
  });

  testWidgets(
    'Accueil sur iPhone : QR code, photo, document ; ni APK ni Mes applis',
    (tester) async {
      await pumpSafeLinkApp(tester, platformFeatures: iphone);
      for (final shown in [
        'Scanner un QR code',
        'Vérifier une photo',
        'Vérifier un document',
      ]) {
        await flow.scrollTo(tester, find.text(shown));
        expect(find.text(shown), findsOneWidget, reason: shown);
      }
      for (final hidden in ['Vérifier un fichier APK', 'Vérifier mes applis']) {
        expect(find.text(hidden), findsNothing, reason: hidden);
      }
      await flow.enterText(tester, 'https://orange-verif.top/login');
      await flow.analyze(tester, 'Vérifier');
      await flow.scrollTo(tester, find.text('Le vrai site'));
      expect(find.text('Le vrai site'), findsOneWidget);
    },
  );

  test(
    'Info.plist et droits : textes d’autorisation, Apple, notifications',
    () {
      final plist = File('ios/Runner/Info.plist').readAsStringSync();
      // Exigés par les modules (sans eux, Apple refuse le build : 14/12/2026).
      for (final key in [
        'NSCameraUsageDescription',
        'NSMicrophoneUsageDescription',
        'NSPhotoLibraryUsageDescription',
        'NSFaceIDUsageDescription',
      ]) {
        expect(plist, contains('<key>$key</key>'));
      }
      // Chiffrement du système d'Apple seulement (CryptoKit, lot i2).
      expect(
        plist,
        contains('<key>ITSAppUsesNonExemptEncryption</key>\n\t<false/>'),
      );
      expect(plist, contains('<string>remote-notification</string>'));
      final rights = File('ios/Runner/Runner.entitlements').readAsStringSync();
      expect(rights, contains('com.apple.developer.applesignin'));
      expect(rights, contains('aps-environment'));
      final project = File('ios/Runner.xcodeproj/project.pbxproj')
          .readAsStringSync();
      expect(
        'CODE_SIGN_ENTITLEMENTS = Runner/Runner.entitlements;'
            .allMatches(project)
            .length,
        3,
      );
      // Voix et sons : copies .m4a d'app/web reprises telles quelles (i3).
      expect(project, contains('path = ../web/voix;'));
      expect(project, contains('path = ../web/sons;'));
      expect(project, contains('SafeLinkMedia.swift in Sources'));
      // Extensions du lot i3 : partage et widget, embarquées dans l'appli,
      // à la même version que l'appli.
      for (final name in ['Partage', 'Widget']) {
        expect(project, contains('$name.appex in Embed Foundation Extensions'));
        final info = File('ios/$name/Info.plist').readAsStringSync();
        expect(info, contains(r'<string>$(FLUTTER_BUILD_NAME)</string>'));
        expect(info, contains(r'<string>$(FLUTTER_BUILD_NUMBER)</string>'));
      }
      expect(project, contains('com.fasosoft.safelink.partage;'));
      expect(project, contains('com.fasosoft.safelink.widget;'));
      expect(
        project,
        contains(
          'XCLocalSwiftPackageReference '
          '"Flutter/ephemeral/Packages/FlutterGeneratedPluginSwiftPackage"',
        ),
      );
      // Liens safelink:// (partage, widget) gérés par SceneDelegate, pas par
      // le routeur de Flutter.
      expect(plist, contains('<string>safelink</string>'));
      expect(
        plist,
        contains('<key>FlutterDeepLinkingEnabled</key>\n\t<false/>'),
      );
    },
  );
}
