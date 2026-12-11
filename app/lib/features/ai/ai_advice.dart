import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show immutable, kIsWeb, listEquals;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:safelink/core/settings/preferences.dart';
import 'package:safelink/features/ai/ai_masking.dart';
import 'package:safelink/features/ai/http_ai_transport.dart';
import 'package:safelink/features/analysis/analysis_service.dart';
import 'package:safelink/features/community/remote_content.dart';
import 'package:safelink/features/online/online_controller.dart';
import 'package:safelink_engine/safelink_engine.dart';

// « Avis de l'IA » (ADR 0028) : après le résultat du moteur, le lien ou le
// message (numéros, codes et valeurs privées masqués) est envoyé au relais
// de SafeLink sur Cloudflare, où le modèle Gemma donne un deuxième avis.
// Activé par défaut, mais rien n'est envoyé avant que l'utilisateur ait lu
// l'information (« D'accord ») ; coupé avec la vérification en ligne.
// L'avis n'est jamais plus doux que le moteur et n'est pas enregistré.

/// Adresse du relais, fournie à la compilation
/// (`--dart-define=SAFELINK_AI_URL=https://…/v1/avis`, variable GitHub du
/// même nom). Vide : pas d'avis de l'IA dans cette version.
const aiRelayUrl = String.fromEnvironment('SAFELINK_AI_URL');

/// Adresse du relais de cette version ; remplacée dans les tests.
final Provider<String> aiRelayUrlProvider = Provider((ref) => aiRelayUrl);

/// Choix de l'utilisateur pour l'avis de l'IA.
final NotifierProvider<AiChoiceController, bool> aiChoiceProvider =
    NotifierProvider(AiChoiceController.new);

/// Lit et enregistre le choix pour l'avis de l'IA (activé par défaut).
class AiChoiceController extends Notifier<bool> {
  /// Clé de stockage dans les préférences.
  static const storageKey = 'ai_advice_v1';

  @override
  bool build() =>
      ref.watch(sharedPreferencesProvider).getBool(storageKey) ?? true;

  /// Active ou désactive l'avis de l'IA.
  Future<void> select({required bool enabled}) async {
    state = enabled;
    await ref.read(sharedPreferencesProvider).setBool(storageKey, enabled);
  }
}

/// Vrai une fois l'information sur l'avis de l'IA lue (« D'accord »).
final NotifierProvider<AiNoticeController, bool> aiNoticeSeenProvider =
    NotifierProvider(AiNoticeController.new);

/// Mémorise que l'information a été lue.
class AiNoticeController extends Notifier<bool> {
  /// Clé de stockage dans les préférences.
  static const storageKey = 'ai_notice_seen_v1';

  @override
  bool build() =>
      ref.watch(sharedPreferencesProvider).getBool(storageKey) ?? false;

  /// Information lue.
  Future<void> accept() async {
    state = true;
    await ref.read(sharedPreferencesProvider).setBool(storageKey, true);
  }
}

/// Vrai si l'avis de l'IA peut être proposé : relais présent, avis et
/// vérification en ligne activés.
final Provider<bool> aiAvailableProvider = Provider(
  (ref) =>
      ref.watch(aiRelayUrlProvider).isNotEmpty &&
      ref.watch(aiChoiceProvider) &&
      ref.watch(onlineChoiceProvider) == OnlineChoice.enabled &&
      // Réglage à distance de la console (étape 4a).
      ref.watch(remoteSettingsProvider).allows('audit_ia'),
);

/// Avis de l'IA, déjà contrôlé par le relais.
@immutable
final class AiAdvice {
  /// Crée l'avis.
  const new({
    required this.level,
    this.summary,
    this.points = const [],
    this.advice = const [],
  });

  /// Avis relu depuis la réponse du relais ; `null` si elle est invalide.
  static AiAdvice? fromJson(Map<String, Object?> json) {
    final level = switch (json['niveau']) {
      'danger' => RiskLevel.danger,
      'attention' => RiskLevel.attention,
      'incertain' => RiskLevel.uncertain,
      'rien' => RiskLevel.nothingObvious,
      _ => null,
    };
    if (level == null) return null;
    List<String> strings(Object? value) => [
      if (value is List)
        for (final item in value.take(3))
          if (item is String && item.trim().isNotEmpty) item.trim(),
    ];
    final summary = json['resume'];
    final advice = AiAdvice(
      level: level,
      summary: summary is String && summary.trim().isNotEmpty
          ? summary.trim()
          : null,
      points: strings(json['points']),
      advice: strings(json['conseils']),
    );
    return advice.isEmpty ? null : advice;
  }

  /// Niveau donné par l'IA (jamais moins grave que le moteur).
  final RiskLevel level;

  /// Une phrase de résumé.
  final String? summary;

  /// Ce qui inquiète, ou ce qui manque pour juger.
  final List<String> points;

  /// Gestes conseillés.
  final List<String> advice;

  /// Vrai si l'avis ne dit rien.
  bool get isEmpty => summary == null && points.isEmpty && advice.isEmpty;
}

/// État de l'avis de l'IA pour une vérification.
sealed class AiAdviceState {
  const new();
}

/// Pas d'avis : fonction absente, désactivée ou sans objet.
final class AiAdviceOff extends AiAdviceState {
  const new();
}

/// L'information doit d'abord être lue : rien n'a été envoyé.
final class AiAdviceNeedsNotice extends AiAdviceState {
  const new();
}

/// Avis reçu.
final class AiAdviceReady extends AiAdviceState {
  const new(this.advice, {this.receivedAt, this.retried = false});

  final AiAdvice advice;

  /// Heure de la réponse, montrée sous l'avis.
  final DateTime? receivedAt;

  /// Vrai si l'avis répond à « Relancer l'audit ».
  final bool retried;
}

/// Vérifications (ou applis) dont l'audit a été relancé : la demande
/// suivante le dit au relais, qui refait un examen indépendant.
final NotifierProvider<AiRetries, Set<Object>> aiRetriesProvider =
    NotifierProvider(AiRetries.new);

/// Audits relancés pendant cette session.
class AiRetries extends Notifier<Set<Object>> {
  @override
  Set<Object> build() => const {};

  /// Note la relance de l'audit de [key].
  void mark(Object key) => state = {...state, key};
}

/// Heure des réponses ; remplacée dans les tests.
final Provider<DateTime Function()> aiClockProvider = Provider(
  (ref) => DateTime.now,
);

/// Pas de réponse (hors ligne, quota du jour épuisé, erreur).
final class AiAdviceUnavailable extends AiAdviceState {
  const new();
}

/// Envoie la demande au relais et lit sa réponse JSON.
abstract interface class AiTransport {
  /// Code HTTP et document JSON (ou `null`).
  Future<(int, Map<String, Object?>?)> post(Uri uri, Map<String, Object?> body);
}

/// Transport HTTPS réel : une connexion par demande, sans cookie ni
/// identifiant.
final class IoAiTransport implements AiTransport {
  const new({this.timeout = const Duration(seconds: 20)});

  /// Délai maximal d'une demande.
  final Duration timeout;

  @override
  Future<(int, Map<String, Object?>?)> post(
    Uri uri,
    Map<String, Object?> body,
  ) => _post(uri, body).timeout(timeout);

  Future<(int, Map<String, Object?>?)> _post(
    Uri uri,
    Map<String, Object?> body,
  ) async {
    if (uri.scheme != 'https') return (0, null);
    final client = HttpClient()
      ..connectionTimeout = timeout
      ..userAgent = 'SafeLink';
    try {
      final request = await client.postUrl(uri);
      request.followRedirects = false;
      request.headers
        ..set(HttpHeaders.contentTypeHeader, 'application/json; charset=utf-8')
        ..set('x-safelink', '1');
      request.add(utf8.encode(jsonEncode(body)));
      final response = await request.close();
      final bytes = <int>[];
      await for (final chunk in response) {
        bytes.addAll(chunk);
        if (bytes.length > 32 * 1024) return (response.statusCode, null);
      }
      final decoded = jsonDecode(utf8.decode(bytes));
      return (
        response.statusCode,
        decoded is Map<String, Object?> ? decoded : null,
      );
    } finally {
      client.close(force: true);
    }
  }
}

/// Transport de l'avis de l'IA ; remplacé dans les tests.
final Provider<AiTransport> aiTransportProvider = Provider(
  (ref) => kIsWeb ? const HttpAiTransport() : const IoAiTransport(),
);

/// Niveau du moteur tel que le relais l'attend.
String aiLevelName(RiskLevel level) => switch (level) {
  RiskLevel.danger => 'danger',
  RiskLevel.attention => 'attention',
  RiskLevel.uncertain => 'incertain',
  _ => 'rien',
};

/// Demande envoyée au relais pour [outcome] de [request] ; `null` si la
/// vérification ne s'y prête pas (lien invalide, message vide…).
Map<String, Object?>? aiRequestBody(
  AnalysisRequest request,
  AnalysisOutcome outcome,
) {
  if (outcome.level == RiskLevel.notAnalyzable) return null;
  final (
    String type,
    String text,
    List<RiskSignal> signals,
  ) = switch (outcome) {
    LinkOutcome(:final result) => (
      'lien',
      result.technicalDetails?.displayUrl ?? '',
      result.signals,
    ),
    MessageOutcome(:final result) => (
      'message',
      maskForAi(request.text, links: result.links),
      [
        for (final f in result.message.findings) f.signal,
        for (final link in result.links)
          if (link.result.level.rank >= RiskLevel.attention.rank)
            ...link.result.signals,
      ],
    ),
  };
  if (text.trim().isEmpty) return null;
  final reasons = <String>{
    for (final s in signals)
      if (s.severity.rank > Severity.info.rank && s.reason.length <= 160)
        s.reason,
  };
  return {
    'v': 1,
    'type': type,
    'texte': text,
    'moteur': {
      'niveau': aiLevelName(outcome.level),
      'indices': reasons.take(12).toList(),
    },
  };
}

/// Avis de l'IA pour une vérification : demandé une fois le résultat du
/// moteur connu.
// Le type de famille n'est pas exporté par Riverpod.
// ignore: specify_nonobvious_property_types
final aiAdviceProvider = FutureProvider.autoDispose
    .family<AiAdviceState, AnalysisRequest>((ref, request) async {
      if (!ref.watch(aiAvailableProvider)) return const AiAdviceOff();
      final outcome = await ref.watch(analysisProvider(request).future);
      final body = aiRequestBody(request, outcome);
      if (body == null) return const AiAdviceOff();
      final retried = ref.read(aiRetriesProvider).contains(request);
      return await _askRelay(
        ref,
        {...body, if (retried) 'relance': true},
        outcome.level,
        retried: retried,
      );
    });

/// Contenu décrit pour l'IA hors d'une vérification de lien ou de message :
/// une appli (fichier APK ou appli installée).
@immutable
final class AiSubject {
  /// Crée le sujet.
  const new({
    required this.type,
    required this.text,
    required this.level,
    this.reasons = const [],
  });

  /// Type attendu par le relais (`appli`).
  final String type;

  /// Description envoyée.
  final String text;

  /// Niveau du moteur.
  final RiskLevel level;

  /// Raisons du moteur.
  final List<String> reasons;

  /// Demande envoyée au relais.
  Map<String, Object?> get body => {
    'v': 1,
    'type': type,
    'texte': text,
    'moteur': {
      'niveau': aiLevelName(level),
      'indices': reasons.take(12).toList(),
    },
  };

  @override
  bool operator ==(Object other) =>
      other is AiSubject &&
      other.type == type &&
      other.text == text &&
      other.level == level &&
      listEquals(other.reasons, reasons);

  @override
  int get hashCode => Object.hash(type, text, level, Object.hashAll(reasons));
}

/// Avis de l'IA pour un [AiSubject].
// Le type de famille n'est pas exporté par Riverpod.
// ignore: specify_nonobvious_property_types
final aiSubjectAdviceProvider = FutureProvider.autoDispose
    .family<AiAdviceState, AiSubject>((ref, subject) async {
      if (!ref.watch(aiAvailableProvider)) return const AiAdviceOff();
      final retried = ref.read(aiRetriesProvider).contains(subject);
      return await _askRelay(
        ref,
        {...subject.body, if (retried) 'relance': true},
        subject.level,
        retried: retried,
      );
    });

/// Demande l'avis au relais, après l'information ; jamais plus doux que
/// [engineLevel].
Future<AiAdviceState> _askRelay(
  Ref ref,
  Map<String, Object?> body,
  RiskLevel engineLevel, {
  bool retried = false,
}) async {
  if (!ref.watch(aiNoticeSeenProvider)) return const AiAdviceNeedsNotice();
  try {
    final (status, json) = await ref
        .read(aiTransportProvider)
        .post(Uri.parse(ref.read(aiRelayUrlProvider)), body);
    if (status != 200 || json == null) return const AiAdviceUnavailable();
    final advice = AiAdvice.fromJson(json);
    if (advice == null) return const AiAdviceUnavailable();
    // Garde-fou de l'appli, en plus de celui du relais : jamais plus doux
    // que le moteur.
    if (advice.level.rank < engineLevel.rank) {
      return AiAdviceReady(
        AiAdvice(
          level: engineLevel,
          points: advice.points,
          advice: advice.advice,
        ),
        receivedAt: ref.read(aiClockProvider)(),
        retried: retried,
      );
    }
    return AiAdviceReady(
      advice,
      receivedAt: ref.read(aiClockProvider)(),
      retried: retried,
    );
  } on Object {
    return const AiAdviceUnavailable();
  }
}
