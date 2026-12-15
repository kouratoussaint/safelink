import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:safelink/core/settings/preferences.dart';
import 'package:safelink/core/speech/audio_copies.dart';
import 'package:safelink/core/web/web_media.dart';
import 'package:safelink/l10n/generated/app_localizations.dart';

/// Langue de la voix de « Écouter » (issue #81, ADR 0022).
enum VoiceLanguage {
  /// Voix du téléphone, en français : lit tout.
  french('fr'),

  /// Mooré : enregistrements de locuteurs natifs.
  moore('mos'),

  /// Dioula : enregistrements de locuteurs natifs.
  dioula('dyu'),

  /// Fulfuldé : enregistrements de locuteurs natifs.
  fulfulde('ful');

  new(this.code);

  /// Code ISO 639, nom du dossier des enregistrements.
  final String code;

  /// Vrai pour une langue lue par des enregistrements.
  bool get isRecorded => this != VoiceLanguage.french;
}

/// Ce que lit « Écouter » : le texte entier pour la voix du téléphone, et
/// les enregistrements qui en disent l'essentiel dans les langues
/// nationales (verdict, indices et gestes ; jamais un nom de site ni un
/// numéro, qui changent d'un message à l'autre).
@immutable
final class Speech {
  /// Crée un texte à lire.
  const new(this.text, {this.clips = const [], this.parts = const []});

  /// Texte en français, en phrases courtes.
  final String text;

  /// Phrases de [text], une par une : les phrases fixes sont lues par la
  /// voix française enregistrée, le reste par la voix du téléphone.
  final List<String> parts;

  /// Identifiants des enregistrements, dans l'ordre (voir [voiceCatalog]).
  final List<String> clips;
}

/// Rôle d'un enregistrement.
enum VoiceClipKind {
  /// Mot d'alerte et phrase du niveau : indispensables pour proposer une
  /// langue.
  verdict,

  /// « Que faire » et gestes recommandés.
  advice,

  /// Indice relevé dans un message.
  messageSignal,

  /// Indice relevé dans un lien.
  linkSignal,

  /// Indice relevé dans une application (APK).
  appSignal,
}

/// Phrase enregistrée en langue nationale ; [french] donne le texte à
/// traduire, tel qu'il est affiché.
@immutable
final class VoiceClip {
  /// Crée une phrase.
  const new(this.id, this.kind, this.french);

  /// Identifiant stable, nom du fichier (`hero_danger.webm`).
  final String id;

  /// Rôle de la phrase.
  final VoiceClipKind kind;

  /// Texte français correspondant.
  final String Function(AppLocalizations) french;
}

/// Phrases à enregistrer, dans l'ordre du document `docs/VOIX.md`.
final List<VoiceClip> voiceCatalog = [
  VoiceClip('hero_danger', .verdict, (l) => l.heroDanger),
  VoiceClip('level_danger', .verdict, (l) => l.voiceLevelDanger),
  VoiceClip('hero_attention', .verdict, (l) => l.heroAttention),
  VoiceClip('level_attention', .verdict, (l) => l.voiceLevelAttention),
  VoiceClip('hero_uncertain', .verdict, (l) => l.heroUncertain),
  VoiceClip('level_uncertain', .verdict, (l) => l.voiceLevelUncertain),
  VoiceClip('hero_nothing', .verdict, (l) => l.heroNothingObvious),
  VoiceClip('level_nothing', .verdict, (l) => l.voiceLevelNothing),
  VoiceClip('hero_unreadable', .verdict, (l) => l.heroNotAnalyzable),
  VoiceClip('level_unreadable', .verdict, (l) => l.voiceLevelUnreadable),
  VoiceClip('what_to_do', .advice, (l) => l.listenWhatToDo),
  VoiceClip('act_do_not_open', .advice, (l) => l.actDoNotOpen),
  VoiceClip('act_delete_message', .advice, (l) => l.actDeleteMessage),
  VoiceClip('act_if_already_opened', .advice, (l) => l.actIfAlreadyOpened),
  VoiceClip('act_never_share_codes', .advice, (l) => l.actNeverShareCodes),
  VoiceClip('act_verify_official', .advice, (l) => l.actVerifyOfficial),
  VoiceClip(
    'act_open_only_if_expected',
    .advice,
    (l) => l.actOpenOnlyIfExpected,
  ),
  VoiceClip('act_check_balance', .advice, (l) => l.actCheckBalance),
  VoiceClip('act_do_not_dial', .advice, (l) => l.actDoNotDial),
  VoiceClip('act_do_not_pay', .advice, (l) => l.actDoNotPay),
  VoiceClip('act_report_and_block', .advice, (l) => l.actReportAndBlock),
  VoiceClip('act_stay_alert', .advice, (l) => l.actStayAlert),
  VoiceClip('act_stay_official', .advice, (l) => l.actStayOfficial),
  VoiceClip('act_paste_message', .advice, (l) => l.actPasteMessage),
  VoiceClip('act_apk_do_not_install', .advice, (l) => l.actApkDoNotInstall),
  VoiceClip('act_apk_delete_file', .advice, (l) => l.actApkDeleteFile),
  VoiceClip('act_apk_use_store', .advice, (l) => l.actApkUseStore),
  VoiceClip('act_apk_if_installed', .advice, (l) => l.actApkIfInstalled),
  VoiceClip('act_apk_warn_sender', .advice, (l) => l.actApkWarnSender),
  VoiceClip('sig_ask_code', .messageSignal, (l) => l.sigAskCode),
  VoiceClip('sig_secret_entry', .messageSignal, (l) => l.sigSecretEntry),
  VoiceClip(
    'sig_mistaken_transfer',
    .messageSignal,
    (l) => l.sigMistakenTransfer,
  ),
  VoiceClip('sig_ussd', .messageSignal, (l) => l.sigUssd),
  VoiceClip('sig_payment', .messageSignal, (l) => l.sigPayment),
  VoiceClip('sig_prize', .messageSignal, (l) => l.sigPrize),
  VoiceClip('sig_account_threat', .messageSignal, (l) => l.sigAccountThreat),
  VoiceClip('sig_off_channel', .messageSignal, (l) => l.sigOffChannel),
  VoiceClip('sig_link_mismatch', .messageSignal, (l) => l.sigLinkMismatch),
  VoiceClip('sig_phone_mismatch', .messageSignal, (l) => l.sigPhoneMismatch),
  VoiceClip('sig_selection', .messageSignal, (l) => l.sigSelection),
  VoiceClip('sig_impersonation', .messageSignal, (l) => l.sigImpersonation),
  VoiceClip('sig_call_number', .messageSignal, (l) => l.sigCallNumber),
  VoiceClip('sig_urgency', .messageSignal, (l) => l.sigUrgency),
  VoiceClip('sig_link_action', .messageSignal, (l) => l.sigLinkAction),
  VoiceClip('sig_reported', .linkSignal, (l) => l.sigReported),
  VoiceClip('sig_domain_new', .linkSignal, (l) => l.sigDomainNew),
  VoiceClip('sig_domain_not_found', .linkSignal, (l) => l.sigDomainNotFound),
  VoiceClip('sig_user_content', .linkSignal, (l) => l.sigUserContent),
  VoiceClip('sig_shared_hosting', .linkSignal, (l) => l.sigSharedHosting),
  VoiceClip('sig_brand_lookalike', .linkSignal, (l) => l.sigBrandLookalike),
  VoiceClip('sig_brand_typo', .linkSignal, (l) => l.sigBrandTypo),
  VoiceClip('sig_brand_name', .linkSignal, (l) => l.sigBrandName),
  VoiceClip('sig_shortener', .linkSignal, (l) => l.sigShortener),
  VoiceClip('sig_redirect', .linkSignal, (l) => l.sigRedirect),
  VoiceClip('sig_apk', .linkSignal, (l) => l.sigApk),
  VoiceClip('sig_bait_words', .linkSignal, (l) => l.sigBaitWords),
  VoiceClip('sig_deceptive_address', .linkSignal, (l) => l.sigDeceptiveAddress),
  VoiceClip('sig_numeric_address', .linkSignal, (l) => l.sigNumericAddress),
  VoiceClip('sig_trick_letters', .linkSignal, (l) => l.sigTrickLetters),
  VoiceClip('sig_unencrypted', .linkSignal, (l) => l.sigUnencrypted),
  VoiceClip('sig_odd_address', .linkSignal, (l) => l.sigOddAddress),
  VoiceClip('sig_too_long', .linkSignal, (l) => l.sigTooLong),
  VoiceClip('sig_email', .linkSignal, (l) => l.sigEmail),
  VoiceClip('sig_not_web', .linkSignal, (l) => l.sigNotWeb),
  VoiceClip('sig_apk_not_from_store', .appSignal, (l) => l.sigApkNotFromStore),
  VoiceClip('sig_apk_brand', .appSignal, (l) => l.sigApkBrand),
  VoiceClip('sig_apk_fake', .appSignal, (l) => l.sigApkFake),
  VoiceClip('sig_apk_reads_sms', .appSignal, (l) => l.sigApkReadsSms),
  VoiceClip('sig_apk_sends_sms', .appSignal, (l) => l.sigApkSendsSms),
  VoiceClip('sig_apk_accessibility', .appSignal, (l) => l.sigApkAccessibility),
  VoiceClip('sig_apk_notifications', .appSignal, (l) => l.sigApkNotifications),
  VoiceClip('sig_apk_overlay', .appSignal, (l) => l.sigApkOverlay),
  VoiceClip('sig_apk_device_admin', .appSignal, (l) => l.sigApkDeviceAdmin),
  VoiceClip('sig_apk_installs_apps', .appSignal, (l) => l.sigApkInstallsApps),
  VoiceClip('sig_apk_calls', .appSignal, (l) => l.sigApkCalls),
  VoiceClip('sig_apk_contacts', .appSignal, (l) => l.sigApkContacts),
  VoiceClip('sig_apk_debug', .appSignal, (l) => l.sigApkDebug),
  VoiceClip('sig_apk_old_target', .appSignal, (l) => l.sigApkOldTarget),
  VoiceClip('sig_apk_stealer', .appSignal, (l) => l.sigApkStealer),
  // Ajoutées le 04/12/2026 à la fin, pour ne pas renuméroter la liste
  // déjà remise aux personnes qui enregistrent.
  VoiceClip('sig_fake_alert', .messageSignal, (l) => l.sigFakeAlert),
  VoiceClip('act_ignore_fake_alert', .advice, (l) => l.actIgnoreFakeAlert),
  // Ajoutées le 07/12/2026 (faux proche), à la fin elles aussi.
  VoiceClip('sig_fake_relative', .messageSignal, (l) => l.sigFakeRelative),
  VoiceClip('sig_money_ask', .messageSignal, (l) => l.sigMoneyAsk),
  VoiceClip('sig_new_number', .messageSignal, (l) => l.sigNewNumber),
  VoiceClip('sig_distress', .messageSignal, (l) => l.sigDistress),
  VoiceClip('act_call_usual_number', .advice, (l) => l.actCallUsualNumber),
];

/// Identifiant de l'enregistrement dont le texte français est [french]
/// (libellé d'un indice ou d'un geste), ou `null`.
String? voiceClipFor(AppLocalizations l10n, String french) {
  for (final clip in voiceCatalog) {
    if (clip.french(l10n) == french) return clip.id;
  }
  return null;
}

/// Extensions acceptées pour les enregistrements, par ordre de préférence.
const voiceExtensions = ['webm', 'm4a', 'ogg', 'mp3'];

/// Dossier des enregistrements dans l'APK.
const voiceAssetDir = 'assets/voix';

/// Enregistrements présents dans l'APK, par langue.
@immutable
final class VoiceRecordings {
  /// Crée l'inventaire ; [paths] associe un identifiant à son fichier.
  const new(this.paths);

  /// Lit l'inventaire dans la liste des fichiers de l'APK.
  factory fromAssets(Iterable<String> assets) {
    final paths = <VoiceLanguage, Map<String, String>>{};
    final pattern = RegExp(
      '^${RegExp.escape(voiceAssetDir)}/([a-z]+)/([a-z_]+)\\.'
      '(${voiceExtensions.join('|')})\$',
    );
    final known = {for (final clip in voiceCatalog) clip.id};
    for (final asset in assets) {
      final match = pattern.firstMatch(asset);
      if (match == null || !known.contains(match[2])) continue;
      final language = VoiceLanguage.values
          .where((l) => l.isRecorded && l.code == match[1])
          .firstOrNull;
      if (language == null) continue;
      final clips = paths.putIfAbsent(language, () => {});
      final current = clips[match[2]!];
      if (current == null ||
          voiceExtensions.indexOf(match[3]!) <
              voiceExtensions.indexOf(current.split('.').last)) {
        clips[match[2]!] = asset;
      }
    }
    return VoiceRecordings(paths);
  }

  /// Aucun enregistrement.
  static const empty = VoiceRecordings({});

  /// Fichiers par langue et par identifiant.
  final Map<VoiceLanguage, Map<String, String>> paths;

  /// Vrai si [language] a toutes les phrases du verdict : sans elles,
  /// « Écouter » ne dirait pas l'essentiel.
  bool isAvailable(VoiceLanguage language) {
    final clips = paths[language];
    if (clips == null) return false;
    return voiceCatalog
        .where((c) => c.kind == VoiceClipKind.verdict)
        .every((c) => clips.containsKey(c.id));
  }

  /// Nombre de phrases enregistrées en [language].
  int countFor(VoiceLanguage language) => paths[language]?.length ?? 0;

  /// Fichiers à lire pour [clips] en [language], ou `null` si la langue
  /// n'est pas disponible ou si [clips] est vide. Les phrases pas encore
  /// enregistrées sont sautées.
  List<String>? filesFor(VoiceLanguage language, List<String> clips) {
    if (!language.isRecorded || clips.isEmpty || !isAvailable(language)) {
      return null;
    }
    final files = paths[language]!;
    return [for (final id in clips) ?files[id]];
  }
}

/// Enregistrements présents dans l'APK.
final voiceRecordingsProvider = FutureProvider<VoiceRecordings>((ref) async {
  try {
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    return VoiceRecordings.fromAssets(manifest.listAssets());
  } on Object {
    return VoiceRecordings.empty;
  }
});

/// Langue choisie pour « Écouter », conservée sur le téléphone.
final voiceLanguageProvider =
    NotifierProvider<VoiceLanguageController, VoiceLanguage>(
      VoiceLanguageController.new,
    );

/// Lit et enregistre la langue de la voix.
class VoiceLanguageController extends Notifier<VoiceLanguage> {
  /// Clé de stockage dans les préférences.
  static const storageKey = 'voice_language';

  @override
  VoiceLanguage build() {
    final stored = ref.watch(sharedPreferencesProvider).getString(storageKey);
    return VoiceLanguage.values.firstWhere(
      (language) => language.code == stored,
      orElse: () => VoiceLanguage.french,
    );
  }

  /// Applique et enregistre [language].
  Future<void> select(VoiceLanguage language) async {
    state = language;
    await ref
        .read(sharedPreferencesProvider)
        .setString(storageKey, language.code);
  }
}

/// Lecture des enregistrements.
abstract interface class VoicePlayer {
  /// Lit [assets] l'un après l'autre et se termine à la fin. Faux en cas
  /// d'erreur ou d'arrêt.
  Future<bool> play(List<String> assets);

  /// Interrompt la lecture en cours.
  Future<void> stop();
}

/// Lecture par Android (`VoicePlayer.kt`), depuis la mémoire, ou par
/// l'iPhone (`SafeLinkVoice`), depuis les copies `.m4a` rangées dans l'appli.
final class PlatformVoicePlayer implements VoicePlayer {
  /// Crée le lecteur ; [bundle] fournit les fichiers ; [iphone] : lecture
  /// des copies `.m4a` (par défaut : sur iPhone).
  new({AssetBundle? bundle, MethodChannel? channel, bool? iphone})
    : _bundle = bundle ?? rootBundle,
      _channel = channel ?? const MethodChannel(name),
      _iphone = iphone ?? readsM4aCopies;

  /// Nom du canal.
  static const name = 'com.fasosoft.safelink/voix';

  final AssetBundle _bundle;
  final MethodChannel _channel;
  final bool _iphone;

  @override
  Future<bool> play(List<String> assets) async {
    try {
      if (_iphone) {
        return await _channel.invokeMethod<bool>('playFiles', {
              'files': [for (final asset in assets) m4aCopy(asset)],
            }) ??
            false;
      }
      final clips = [
        for (final asset in assets)
          (await _bundle.load(asset)).buffer.asUint8List(),
      ];
      return await _channel.invokeMethod<bool>('play', {'clips': clips}) ??
          false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
      // Fichier absent de l'APK : rootBundle lève une FlutterError.
      // ignore: avoid_catching_errors
    } on FlutterError {
      return false;
    }
  }

  @override
  Future<void> stop() async {
    try {
      await _channel.invokeMethod<bool>('stop');
    } on PlatformException {
      // Rien à interrompre.
    } on MissingPluginException {
      // Rien à interrompre.
    }
  }
}

/// Lecteur des enregistrements de l'application.
final voicePlayerProvider = Provider<VoicePlayer>((ref) {
  final player = kIsWeb ? const WebVoicePlayer() : PlatformVoicePlayer();
  ref.onDispose(player.stop);
  return player;
});

/// Dossier des phrases françaises enregistrées (voix « siwis », générées par
/// `tools/voix_fr/generer.py`).
const frenchVoiceDir = 'assets/voix/fr';

/// Phrases françaises enregistrées : texte exact → fichier.
final FutureProvider<Map<String, String>> frenchClipsProvider = FutureProvider((
  ref,
) async {
  try {
    final raw = await rootBundle.loadString('$frenchVoiceDir/index.json');
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, Object?>) return const {};
    return {
      for (final MapEntry(:key, :value) in decoded.entries)
        if (value is String) key: '$frenchVoiceDir/$value',
    };
  } on Object {
    return const {};
  }
});

/// Étape de lecture : des fichiers enregistrés, ou une phrase pour la voix
/// du téléphone.
@immutable
final class SpeechStep {
  /// Crée l'étape.
  const new({this.files = const [], this.text});

  /// Fichiers à lire l'un après l'autre.
  final List<String> files;

  /// Phrase pour la voix du téléphone.
  final String? text;

  @override
  bool operator ==(Object other) =>
      other is SpeechStep &&
      listEquals(other.files, files) &&
      other.text == text;

  @override
  int get hashCode => Object.hash(Object.hashAll(files), text);

  @override
  String toString() => 'SpeechStep($files, $text)';
}

/// Étapes de lecture de [parts] : les phrases enregistrées à la suite
/// forment une seule étape, les autres sont lues par la voix du téléphone.
List<SpeechStep> frenchSteps(List<String> parts, Map<String, String> clips) {
  final steps = <SpeechStep>[];
  var files = <String>[];
  for (final part in parts) {
    final text = part.trim();
    if (text.isEmpty) continue;
    final file = clips[text];
    if (file != null) {
      files.add(file);
      continue;
    }
    if (files.isNotEmpty) {
      steps.add(SpeechStep(files: files));
      files = [];
    }
    steps.add(SpeechStep(text: text));
  }
  if (files.isNotEmpty) steps.add(SpeechStep(files: files));
  return steps;
}

/// Vrai si les phrases fixes sont lues par la voix française enregistrée
/// (par défaut).
final NotifierProvider<NaturalVoiceController, bool> naturalVoiceProvider =
    NotifierProvider(NaturalVoiceController.new);

/// Lit et enregistre le choix de la voix enregistrée.
class NaturalVoiceController extends Notifier<bool> {
  /// Clé de stockage dans les préférences.
  static const storageKey = 'natural_voice_v1';

  @override
  bool build() =>
      ref.watch(sharedPreferencesProvider).getBool(storageKey) ?? true;

  /// Active ou coupe la voix enregistrée.
  Future<void> select({required bool enabled}) async {
    state = enabled;
    await ref.read(sharedPreferencesProvider).setBool(storageKey, enabled);
  }
}
