import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/core/icons/safe_icons.dart';
import 'package:safelink/features/online/online_controller.dart';
import 'package:safelink/features/online/transports.dart';
import 'package:safelink/features/update/update_controller.dart';
import 'package:safelink/features/update/update_offer.dart';

import '../helpers/fake_updates.dart';
import '../helpers/pump_app.dart';
import 'analysis_flow_test.dart' as flow;

Future<void> _openUpdate(WidgetTester tester) async {
  await openSettings(tester, SettingsSection.info);
  await flow.scrollTo(tester, find.text('Mise à jour de SafeLink'));
  await tester.tap(find.text('Mise à jour de SafeLink'));
  await tester.pumpAndSettle();
}

Future<void> _tapButton(WidgetTester tester, String label) async {
  await tester.ensureVisible(find.text(label));
  await tester.pumpAndSettle();
  await tester.tap(find.text(label));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('version sans canal : pas de mise à jour', (tester) async {
    await pumpSafeLinkApp(tester);
    await _openUpdate(tester);
    expect(
      find.text(
        'Cette version de SafeLink ne se met pas à jour depuis l’appli.',
      ),
      findsOneWidget,
    );
    expect(find.text('Rechercher une mise à jour'), findsNothing);
  });

  testWidgets('version du Play Store : aucune mise à jour dans l’appli', (
    tester,
  ) async {
    // Google Play interdit à une appli de se mettre à jour elle-même
    // (ADR 0025) : ni recherche, ni bandeau, ni réglage, ni texte qui en
    // parle, même avec une annonce publiée et la vérification en ligne.
    var requests = 0;
    await pumpSafeLinkApp(
      tester,
      online: OnlineChoice.enabled,
      github: (uri) {
        if (uri.path.contains('/maj/')) requests++;
        return githubWithManifest(uri);
      },
      dataPublicKey: testUpdateKey,
      installedBuild: const InstalledBuild(
        channel: UpdateChannel.play,
        revision: '1111111',
        commitTime: 1,
      ),
    );
    expect(requests, 0);
    expect(find.text('Nouvelle version de SafeLink'), findsNothing);

    await openSettings(tester, SettingsSection.info);
    await flow.scrollTo(tester, find.text('À propos de SafeLink'));
    expect(find.text('Mise à jour de SafeLink'), findsNothing);

    await flow.scrollTo(tester, find.text('Confidentialité'));
    await tester.tap(find.text('Confidentialité'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Installer des applis inconnues'), findsNothing);
    expect(find.textContaining('annonce des mises à jour'), findsNothing);
    await flow.scrollTo(tester, find.textContaining('signées par le projet'));
    expect(find.textContaining('signées par le projet'), findsOneWidget);
  });

  testWidgets('rechercher, télécharger, vérifier, installer', (tester) async {
    final platform = FakeUpdatePlatform();
    final downloader = FakeUpdateDownloader();
    final prefs = await pumpSafeLinkApp(
      tester,
      github: githubWithManifest,
      dataPublicKey: testUpdateKey,
      installedBuild: olderDevBuild,
      updatePlatform: platform,
      updateDownloader: downloader,
    );
    // Vérification en ligne désactivée : rien de cherché tout seul.
    expect(prefs.getInt(UpdateController.checkedKey), isNull);

    await _openUpdate(tester);
    expect(find.textContaining('Version installée'), findsOneWidget);
    await _tapButton(tester, 'Rechercher une mise à jour');
    expect(find.text('Nouvelle version disponible'), findsOneWidget);
    expect(find.textContaining('0,0 Mo'), findsOneWidget);

    await _tapButton(tester, 'Télécharger');
    expect(downloader.downloads.single.toString(), endsWith('-arm64-v8a.apk'));
    expect(find.text('Prête à installer'), findsOneWidget);

    await _tapButton(tester, 'Installer');
    expect(platform.installed.single, endsWith('-arm64-v8a.apk'));
    expect(platform.settingsOpened, 0);
  });

  testWidgets('autorisation d’installer demandée une fois', (tester) async {
    final platform = FakeUpdatePlatform(allowed: false);
    await pumpSafeLinkApp(
      tester,
      github: githubWithManifest,
      dataPublicKey: testUpdateKey,
      installedBuild: olderDevBuild,
      updatePlatform: platform,
    );
    await _openUpdate(tester);
    await _tapButton(tester, 'Rechercher une mise à jour');
    await _tapButton(tester, 'Télécharger');
    expect(
      find.text('Autorisez SafeLink à installer la mise à jour'),
      findsOneWidget,
    );
    await _tapButton(tester, 'Ouvrir le réglage');
    expect(platform.settingsOpened, 1);
    expect(platform.installed, isEmpty);

    // Retour dans SafeLink, autorisation donnée.
    platform.allowed = true;
    [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ].forEach(tester.binding.handleAppLifecycleStateChanged);
    await tester.pumpAndSettle();
    expect(find.text('Prête à installer'), findsOneWidget);
  });

  testWidgets('fichier modifié ou autre signature : refusé', (tester) async {
    await pumpSafeLinkApp(
      tester,
      github: githubWithManifest,
      dataPublicKey: testUpdateKey,
      installedBuild: olderDevBuild,
      updateHasher: (_) async => 'f' * 64,
    );
    await _openUpdate(tester);
    await _tapButton(tester, 'Rechercher une mise à jour');
    await _tapButton(tester, 'Télécharger');
    expect(
      find.text(
        'Le fichier reçu n’est pas le bon : il a été refusé, rien '
        'n’a été installé.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('autre certificat : refusé', (tester) async {
    final platform = FakeUpdatePlatform(sameSigner: false);
    await pumpSafeLinkApp(
      tester,
      github: githubWithManifest,
      dataPublicKey: testUpdateKey,
      installedBuild: olderDevBuild,
      updatePlatform: platform,
    );
    await _openUpdate(tester);
    await _tapButton(tester, 'Rechercher une mise à jour');
    await _tapButton(tester, 'Télécharger');
    expect(
      find.textContaining('pas signé comme votre SafeLink'),
      findsOneWidget,
    );
    expect(platform.installed, isEmpty);
  });

  testWidgets('annonce falsifiée : rien n’est proposé', (tester) async {
    final envelope = jsonDecode(utf8.decode(testManifestEnvelope())) as Map;
    final forged = Uint8List.fromList(
      utf8.encode(
        jsonEncode({
          ...envelope,
          'payload': base64.encode(
            utf8.encode(
              utf8
                  .decode(base64.decode(envelope['payload'] as String))
                  .replaceAll('abc1234', 'fff9999'),
            ),
          ),
        }),
      ),
    );
    await pumpSafeLinkApp(
      tester,
      github: (uri) => githubWithManifest(uri, envelope: forged),
      dataPublicKey: testUpdateKey,
      installedBuild: olderDevBuild,
    );
    await _openUpdate(tester);
    await _tapButton(tester, 'Rechercher une mise à jour');
    expect(find.textContaining('n’a pas pu être vérifiée'), findsOneWidget);
    expect(find.text('Télécharger'), findsNothing);
  });

  testWidgets('pas d’annonce publiée : à jour', (tester) async {
    await pumpSafeLinkApp(
      tester,
      dataPublicKey: testUpdateKey,
      installedBuild: olderDevBuild,
    );
    await _openUpdate(tester);
    await _tapButton(tester, 'Rechercher une mise à jour');
    expect(find.text('SafeLink est à jour'), findsOneWidget);
  });

  testWidgets('recherche automatique et bandeau de l’Accueil', (tester) async {
    final prefs = await pumpSafeLinkApp(
      tester,
      online: OnlineChoice.enabled,
      github: githubWithManifest,
      dataPublicKey: testUpdateKey,
      installedBuild: olderDevBuild,
    );
    expect(prefs.getInt(UpdateController.checkedKey), isNotNull);
    expect(prefs.getString(UpdateController.offerKey), isNotNull);
    expect(find.text('Nouvelle version de SafeLink'), findsOneWidget);
    await tester.tap(find.text('Nouvelle version de SafeLink'));
    await tester.pumpAndSettle();
    expect(find.text('Nouvelle version disponible'), findsOneWidget);
    // Même onglet : Retour ramène à l'Accueil.
    await tester.tap(find.byTooltip('Retour'));
    await tester.pumpAndSettle();
    expect(find.text('Nouvelle version de SafeLink'), findsOneWidget);
  });

  testWidgets('nouvelle version : pastille sur Paramètres, ligne d’état', (
    tester,
  ) async {
    await pumpSafeLinkApp(
      tester,
      online: OnlineChoice.enabled,
      github: githubWithManifest,
      dataPublicKey: testUpdateKey,
      installedBuild: olderDevBuild,
    );
    final badge = tester.widget<Badge>(
      find.ancestor(
        of: find.byIcon(SafeIcons.settings),
        matching: find.byType(Badge),
      ),
    );
    expect(badge.isLabelVisible, isTrue);
    await tapDestination(tester, 'Paramètres');
    await tester.tap(find.text('Touchez pour l’installer'));
    await tester.pumpAndSettle();
    expect(find.text('Nouvelle version disponible'), findsWidgets);
  });

  testWidgets('recherche à chaque ouverture ; au retour, pas avant 15 min', (
    tester,
  ) async {
    final now = DateTime.utc(2026, 12, 2, 15);
    var requests = 0;
    HttpReply github(Uri uri) {
      if (uri.path.endsWith('/maj/safelink-maj-dev.json')) requests++;
      return githubWithManifest(uri);
    }

    final prefs = await pumpSafeLinkApp(
      tester,
      online: OnlineChoice.enabled,
      now: now,
      // Recherche faite il y a une minute : refaite quand même à
      // l'ouverture.
      preferences: {
        UpdateController.checkedKey: now
            .subtract(const Duration(minutes: 1))
            .millisecondsSinceEpoch,
      },
      github: github,
      dataPublicKey: testUpdateKey,
      installedBuild: olderDevBuild,
    );
    expect(requests, 1);

    void resume() => [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ].forEach(tester.binding.handleAppLifecycleStateChanged);

    resume();
    await tester.pumpAndSettle();
    expect(requests, 1);

    await prefs.setInt(
      UpdateController.checkedKey,
      now.subtract(const Duration(minutes: 16)).millisecondsSinceEpoch,
    );
    resume();
    await tester.pumpAndSettle();
    expect(requests, 2);
  });

  testWidgets('vérification en ligne désactivée : rien de cherché tout seul', (
    tester,
  ) async {
    var requests = 0;
    await pumpSafeLinkApp(
      tester,
      github: (uri) {
        requests++;
        return githubWithManifest(uri);
      },
      dataPublicKey: testUpdateKey,
      installedBuild: olderDevBuild,
    );
    expect(requests, 0);
  });

  testWidgets('annonce gardée : bandeau hors ligne, oubliée une fois à jour', (
    tester,
  ) async {
    final envelope = jsonDecode(utf8.decode(testManifestEnvelope())) as Map;
    final stored = jsonEncode({
      'manifest': utf8.decode(base64.decode(envelope['payload'] as String)),
      'abi': 'arm64-v8a',
    });
    await pumpSafeLinkApp(
      tester,
      preferences: {UpdateController.offerKey: stored},
      installedBuild: olderDevBuild,
    );
    expect(find.text('Nouvelle version de SafeLink'), findsOneWidget);

    await pumpSafeLinkApp(
      tester,
      preferences: {UpdateController.offerKey: stored},
      installedBuild: const InstalledBuild(
        channel: UpdateChannel.dev,
        revision: 'abc1234',
        commitTime: testManifestCommitTime,
      ),
    );
    expect(find.text('Nouvelle version de SafeLink'), findsNothing);
  });
}
