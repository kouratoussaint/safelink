import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:safelink/app/app.dart';
import 'package:safelink/core/crypto/system_crypto.dart';
import 'package:safelink/core/licenses.dart';
import 'package:safelink/core/settings/preferences.dart';
import 'package:safelink/core/web/browser.dart';
import 'package:safelink/features/feedback/crash_report.dart';
import 'package:safelink/features/quick/quick_app.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// APK des tests sur émulateur seulement (`--dart-define=SAFELINK_E2E=true`,
/// `.github/workflows/emulator.yml`) : arbre d'accessibilité toujours
/// construit, pour que `uiautomator` lise les écrans. Constante : absente
/// des APK distribués.
const _e2e = bool.fromEnvironment('SAFELINK_E2E');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (_e2e) SemanticsBinding.instance.ensureSemantics();
  registerAssetLicenses();
  chooseCryptography();
  // SafeLink Web : sons et voix débloqués au premier toucher (iPhone).
  if (kIsWeb) browserPrimeAudio();
  final preferences = await SharedPreferences.getInstance();
  CrashRecorder.install(preferences);
  runApp(
    ProviderScope(
      overrides: [sharedPreferencesProvider.overrideWithValue(preferences)],
      child: const SafeLinkApp(),
    ),
  );
}

/// Point d'entrée du panneau rapide (`QuickCheckActivity`, ADR 0015) : un
/// second moteur Flutter, ouvert par la bulle, la tuile du volet ou la
/// notification de la bulle.
@pragma('vm:entry-point')
Future<void> quickCheckMain() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (_e2e) SemanticsBinding.instance.ensureSemantics();
  chooseCryptography();
  final preferences = await SharedPreferences.getInstance();
  CrashRecorder.install(preferences);
  runApp(
    ProviderScope(
      overrides: [sharedPreferencesProvider.overrideWithValue(preferences)],
      child: const QuickCheckApp(),
    ),
  );
}
