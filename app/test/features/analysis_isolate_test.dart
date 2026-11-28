import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safelink/core/settings/preferences.dart';
import 'package:safelink/features/analysis/analysis_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/fake_online.dart';

/// L'analyse telle que l'application la lance : fournisseur, contrôleur
/// des étapes et vrais isolats. Les tests d'écran remplacent les isolats ;
/// sans ce test, une analyse qui échoue à chaque fois sur le téléphone
/// passait inaperçue (dev-31d27f4).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<ProviderContainer> container({required bool online}) async {
    SharedPreferences.setMockInitialValues({
      if (!online) 'online_checks_v2': 'disabled',
    });
    final preferences = await SharedPreferences.getInstance();
    final checker = fakeChecker(
      json: FakeJsonTransport(
        registeredOn: {'lefaso.net': DateTime.utc(2003, 8, 25)},
      ),
    );
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(preferences),
        analysisServiceProvider.overrideWithValue(
          DeviceAnalysisService(checker: checker),
        ),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  for (final online in [false, true]) {
    final where = online ? 'avec internet' : 'sans internet';
    for (final request in [
      AnalysisRequest(AnalysisKind.link, 'https://lefaso.net/'),
      AnalysisRequest(
        AnalysisKind.message,
        'Bonjour, voici le lien https://lefaso.net/ pour demain.',
      ),
    ]) {
      test('${request.kind.name}, $where : résultat obtenu', () async {
        final providers = await container(online: online);
        final progress = <AnalysisProgress>[];
        providers.listen(
          analysisProgressProvider(request),
          (_, next) => progress.add(next),
        );
        final outcome = await providers.read(analysisProvider(request).future);
        expect(
          outcome.online,
          online ? OnlineStatus.done : OnlineStatus.notRequested,
        );
        expect(progress, online ? isNotEmpty : isEmpty);
      });
    }
  }
}
