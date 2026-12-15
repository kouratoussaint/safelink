import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:safelink/core/build_info.dart';
import 'package:safelink/core/icons/safe_icons.dart';
import 'package:safelink/core/platform/platform_features.dart';
import 'package:safelink/core/settings/preferences.dart';
import 'package:safelink/core/theme/lumiere_tokens.dart';
import 'package:safelink/core/theme/safelink_colors.dart';
import 'package:safelink/core/widgets/top_toast.dart';
import 'package:safelink/features/feedback/feedback_mail.dart';
import 'package:safelink/features/results/share_card.dart';
import 'package:safelink/features/share/shortcuts.dart';
import 'package:safelink/l10n/generated/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Rapport d'erreur (lot F des recommandations du 10/12/2026, maquette
// « Rapport d'erreur » validée) : quand SafeLink s'arrête ou rencontre une
// erreur, le détail technique est gardé sur le téléphone. Au lancement
// suivant, une feuille propose de l'envoyer par e-mail ; rien ne part sans
// l'accord de l'utilisateur, aucun outil de suivi. Jamais le contenu
// vérifié : seulement le type de l'erreur, un message masqué et la pile
// d'appels (noms du code).

/// D'où vient l'erreur.
enum CrashOrigin {
  /// Arrêt de l'appli par Android.
  android,

  /// Erreur de l'interface (Dart) : l'appli a pu continuer.
  dart,
}

/// Une erreur gardée pour le rapport.
@immutable
final class CrashRecord {
  const new({
    required this.at,
    required this.origin,
    required this.type,
    required this.message,
    required this.stack,
    this.screen,
    this.model,
  });

  /// Lu depuis le stockage ou le fichier d'Android ; `null` s'il est
  /// illisible.
  static CrashRecord? fromJson(String? text) {
    if (text == null || text.isEmpty) return null;
    try {
      final json = jsonDecode(text);
      if (json is! Map) return null;
      final at = json['at'];
      final type = json['type'];
      if (at is! int || type is! String) return null;
      final cause = json['cause'];
      return CrashRecord(
        at: DateTime.fromMillisecondsSinceEpoch(at),
        // Arrêt du système (Android, ou iPhone par MetricKit).
        origin: json['origin'] == 'android' || json['origin'] == 'ios'
            ? CrashOrigin.android
            : CrashOrigin.dart,
        type: cause is String && cause.isNotEmpty ? '$type ($cause)' : type,
        message: maskCrashText(json['message'] as String? ?? ''),
        stack: [
          for (final line in json['stack'] as List? ?? const [])
            if (line is String) line,
        ].take(CrashRecorder.maxFrames).toList(),
        screen: json['screen'] as String?,
        model: json['model'] as String?,
      );
    } on FormatException {
      return null;
    }
  }

  final DateTime at;
  final CrashOrigin origin;
  final String type;

  /// Message de l'erreur, déjà masqué ([maskCrashText]).
  final String message;
  final List<String> stack;

  /// Écran ouvert (chemin, identifiants remplacés par `:id`).
  final String? screen;

  /// Modèle du téléphone, donné par Android lors d'un arrêt.
  final String? model;

  /// Type et message, sur une ligne.
  String get summary => message.isEmpty ? type : '$type : $message';

  String toJson() => jsonEncode({
    'at': at.millisecondsSinceEpoch,
    'origin': origin.name,
    'type': type,
    'message': message,
    'stack': stack,
    'screen': ?screen,
    'model': ?model,
  });
}

/// Masque ce qui pourrait venir de l'utilisateur dans un message d'erreur :
/// texte entre guillemets, liens, adresses e-mail, nombres ; 300 caractères
/// au plus.
String maskCrashText(String text) {
  var out = text
      .replaceAll(RegExp("'[^']*'"), "'…'")
      .replaceAll(RegExp('"[^"]*"'), '"…"')
      .replaceAll(RegExp('«[^»]*»'), '«…»')
      .replaceAll(
        RegExp(r'[a-z][a-z0-9+.-]*://\S+', caseSensitive: false),
        '[lien]',
      )
      .replaceAll(RegExp(r'[\w.+-]+@[\w-]+\.[\w.-]+'), '[e-mail]')
      .replaceAll(
        RegExp(
          r'\b(?:www\.)?[a-z0-9-]+\.(?:[a-z]{2,})(?:/\S*)?',
          caseSensitive: false,
        ),
        '[site]',
      )
      .replaceAll(RegExp(r'(?:\+?\d[\s.-]?){6,}'), '••• ')
      .replaceAll(RegExp(r'\d{3,}'), '•••')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  if (out.length > 300) out = '${out.substring(0, 299)}…';
  return out;
}

/// Chemin de l'écran sans identifiants : `/alertes/3f2c…` → `/alertes/:id`.
String maskScreen(String path) => [
  for (final part in path.split('/'))
    if (part.length > 16 || RegExp(r'\d').hasMatch(part)) ':id' else part,
].join('/');

/// Garde les erreurs de l'interface (Dart) dans les préférences.
final class CrashRecorder {
  new(this._prefs);

  final SharedPreferences _prefs;

  /// Rapport à proposer au prochain lancement.
  static const pendingKey = 'crash_pending';

  /// Dernier rapport, ajouté à « Signaler un problème » pendant 7 jours.
  static const lastKey = 'crash_last';

  static const maxFrames = 30;

  /// Écran ouvert, tenu à jour par le routeur.
  static String? screen;

  bool _recorded = false;

  /// Installe le gardien des erreurs de l'interface (appli et panneau
  /// rapide). Une seule erreur par lancement : la première.
  static void install(SharedPreferences prefs) {
    final recorder = CrashRecorder(prefs);
    final previous = FlutterError.onError;
    FlutterError.onError = (details) {
      if (shouldRecord(details)) {
        recorder.record(details.exception, details.stack);
      }
      previous?.call(details);
    };
    final platform = PlatformDispatcher.instance;
    final before = platform.onError;
    platform.onError = (error, stack) {
      recorder.record(error, stack);
      return before?.call(error, stack) ?? false;
    };
  }

  /// Les erreurs d'affichage sans gravité (dépassement, image) ne font pas
  /// de rapport.
  static bool shouldRecord(FlutterErrorDetails details) =>
      !details.silent &&
      !const {
        'rendering library',
        'image resource service',
        'painting library',
      }.contains(details.library);

  /// Garde [error] pour le prochain lancement.
  void record(Object error, StackTrace? stack) {
    if (_recorded) return;
    _recorded = true;
    final record = CrashRecord(
      at: DateTime.now(),
      origin: CrashOrigin.dart,
      type: error.runtimeType.toString(),
      message: maskCrashText(
        error.toString().replaceFirst(
          RegExp('^${RegExp.escape(error.runtimeType.toString())}:? ?'),
          '',
        ),
      ),
      stack: (stack?.toString() ?? '')
          .split('\n')
          .where((l) => l.trim().isNotEmpty)
          .take(maxFrames)
          .toList(),
      screen: screen,
    );
    unawaited(_prefs.setString(pendingKey, record.toJson()));
  }
}

/// Rapport laissé par un arrêt d'Android (canal des raccourcis).
abstract interface class NativeCrashSource {
  /// Texte du rapport, effacé une fois lu ; `null` s'il n'y en a pas.
  Future<String?> take();
}

final class PlatformNativeCrashSource implements NativeCrashSource {
  new({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel(PlatformShortcuts.name);

  final MethodChannel _channel;

  @override
  Future<String?> take() async {
    try {
      return await _channel.invokeMethod<String>('takeCrash');
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }
}

/// Source des arrêts d'Android ; remplacée dans les tests.
final nativeCrashSourceProvider = Provider<NativeCrashSource>(
  (ref) => PlatformNativeCrashSource(),
);

/// Rapport à proposer : arrêt d'Android d'abord, sinon erreur de
/// l'interface. Lu une seule fois : il passe ensuite en « dernier rapport ».
final pendingCrashProvider = FutureProvider<CrashRecord?>((ref) async {
  final prefs = ref.read(sharedPreferencesProvider);
  final native = CrashRecord.fromJson(
    await ref.read(nativeCrashSourceProvider).take(),
  );
  final dart = CrashRecord.fromJson(prefs.getString(CrashRecorder.pendingKey));
  final record = native ?? dart;
  await prefs.remove(CrashRecorder.pendingKey);
  if (record != null) {
    await prefs.setString(CrashRecorder.lastKey, record.toJson());
  }
  return record;
});

/// Dernier rapport s'il date de moins de 7 jours (« Signaler un problème »).
CrashRecord? recentCrash(SharedPreferences prefs, DateTime now) {
  final record = CrashRecord.fromJson(prefs.getString(CrashRecorder.lastKey));
  if (record == null || now.difference(record.at) > const Duration(days: 7)) {
    return null;
  }
  return record;
}

/// Date courte du rapport : « 11/12/2026 à 01 h 45 ».
String crashDate(DateTime at) {
  String two(int v) => v.toString().padLeft(2, '0');
  return '${two(at.day)}/${two(at.month)}/${at.year} à ${two(at.hour)} h ${two(at.minute)}';
}

/// Texte complet de l'e-mail.
Future<String> crashReportText(
  WidgetRef ref,
  AppLocalizations l10n,
  CrashRecord record,
) async {
  PackageInfo? info;
  try {
    info = await ref.read(packageInfoProvider.future);
  } on Exception {
    info = null;
  }
  final outgoing = ref.read(outgoingShareProvider);
  final android = await outgoing.systemVersion();
  final model = record.model ?? await outgoing.deviceModel();
  return l10n.crashReportBody(
    info == null ? '?' : '${info.version} (${info.buildNumber})',
    android ?? '?',
    model ?? '?',
    record.screen ?? '?',
    crashDate(record.at),
    record.summary,
    record.stack.isEmpty ? '-' : record.stack.join('\n'),
  );
}

/// Propose le rapport au lancement qui suit une erreur (Android seulement,
/// une fois la présentation finie).
class CrashPrompt extends ConsumerStatefulWidget {
  const new({required this.child, super.key});

  final Widget child;

  @override
  ConsumerState<CrashPrompt> createState() => _CrashPromptState();
}

class _CrashPromptState extends ConsumerState<CrashPrompt> {
  /// Une seule proposition par lancement, même si l'écran est reconstruit.
  static bool _asked = false;

  @visibleForTesting
  static void reset() => _asked = false;

  @override
  void initState() {
    super.initState();
    if (!PlatformFeatures.current().systemShortcuts) return;
    if (_asked) return;
    _asked = true;
    if (ref.read(contactAddressProvider) == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final record = await ref.read(pendingCrashProvider.future);
      if (record == null || !mounted) return;
      await showCrashReportSheet(context, record);
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Pour les tests : chaque application lancée peut reproposer le rapport.
@visibleForTesting
void resetCrashPrompt() => _CrashPromptState.reset();

/// Feuille « SafeLink s'est arrêté la dernière fois ».
Future<void> showCrashReportSheet(BuildContext context, CrashRecord record) =>
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => CrashReportSheet(record: record),
    );

class CrashReportSheet extends ConsumerStatefulWidget {
  const new({required this.record, super.key});

  final CrashRecord record;

  @override
  ConsumerState<CrashReportSheet> createState() => _CrashReportSheetState();
}

class _CrashReportSheetState extends ConsumerState<CrashReportSheet> {
  String? _text;
  bool _full = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final text = await crashReportText(
        ref,
        AppLocalizations.of(context),
        widget.record,
      );
      if (mounted) setState(() => _text = text);
    });
  }

  Future<void> _send() async {
    final l10n = AppLocalizations.of(context);
    final to = ref.read(contactAddressProvider);
    final text = _text;
    if (to == null || text == null) return;
    final messenger = Toaster.of(context);
    final navigator = Navigator.of(context);
    final opened = await ref
        .read(outgoingShareProvider)
        .openMail(feedbackMail(to: to, subject: l10n.crashSubject, body: text));
    if (!opened) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(l10n.mailFailed)));
      return;
    }
    navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = SafeLinkColors.of(context);
    final t = LumiereTokens.of(context);
    final text = _text;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                ExcludeSemantics(
                  child: Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: t.attentionSoft,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(SafeIcons.bug, color: t.attention, size: 24),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(
                      widget.record.origin == CrashOrigin.android
                          ? l10n.crashTitleStopped
                          : l10n.crashTitleError,
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                        height: 1.25,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(l10n.crashBody, style: theme.textTheme.bodyLarge),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
              decoration: BoxDecoration(
                color: t.neutralSoft,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.crashContentsTitle,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    l10n.crashContents,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    l10n.crashNever,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: t.success,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  TextButton(
                    style: TextButton.styleFrom(padding: EdgeInsets.zero),
                    onPressed: text == null
                        ? null
                        : () => setState(() => _full = !_full),
                    child: Text(
                      _full ? l10n.crashHideFull : l10n.crashShowFull,
                    ),
                  ),
                  if (_full && text != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: SelectableText(
                        text,
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontFamily: 'monospace',
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
              ),
              icon: const Icon(SafeIcons.email),
              label: Text(l10n.crashSend),
              onPressed: text == null ? null : _send,
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
              ),
              onPressed: () => Navigator.of(context).pop(),
              child: Text(l10n.crashNo),
            ),
          ],
        ),
      ),
    );
  }
}
