import 'dart:convert';

import 'package:flutter/foundation.dart' show immutable;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:safelink/core/settings/preferences.dart';
import 'package:safelink/features/community/remote_catalog.dart';
import 'package:safelink/l10n/generated/app_localizations.dart';

// Quiz « Repérer l'arnaque » : une question par semaine dans les Conseils,
// tirée de la liste de l'appli et des questions ajoutées par l'équipe
// depuis la console (étape 4c). Les réponses restent sur le téléphone.

/// Question du quiz.
@immutable
final class QuizQuestion {
  const new(
    this.id, {
    required this.scam,
    this.customText,
    this.customExplain,
    this.imagePath,
    this.imageAlt,
  });

  /// Identifiant stable.
  final String id;

  /// Vrai si la bonne réponse est « C'est une arnaque ».
  final bool scam;

  /// Situation et explication d'une question ajoutée par l'équipe.
  final String? customText;
  final String? customExplain;

  /// Image d'une question écrite dans la console (dossier `contenus`) et
  /// sa description lue à voix haute.
  final String? imagePath;
  final String? imageAlt;

  /// Situation à juger.
  String text(AppLocalizations l10n) =>
      customText ??
      switch (id) {
        'transfert' => l10n.quizTransfertText,
        'gain' => l10n.quizGainText,
        'proche' => l10n.quizProcheText,
        'code' => l10n.quizCodeText,
        'lien' => l10n.quizLienText,
        'emploi' => l10n.quizEmploiText,
        'virus' => l10n.quizVirusText,
        'apk' => l10n.quizApkText,
        'pret' => l10n.quizPretText,
        'banque' => l10n.quizBanqueText,
        'ami' => l10n.quizAmiText,
        _ => l10n.quizUssdText,
      };

  /// Explication montrée après la réponse.
  String explain(AppLocalizations l10n) =>
      customExplain ??
      switch (id) {
        'transfert' => l10n.quizTransfertExplain,
        'gain' => l10n.quizGainExplain,
        'proche' => l10n.quizProcheExplain,
        'code' => l10n.quizCodeExplain,
        'lien' => l10n.quizLienExplain,
        'emploi' => l10n.quizEmploiExplain,
        'virus' => l10n.quizVirusExplain,
        'apk' => l10n.quizApkExplain,
        'pret' => l10n.quizPretExplain,
        'banque' => l10n.quizBanqueExplain,
        'ami' => l10n.quizAmiExplain,
        _ => l10n.quizUssdExplain,
      };
}

/// Questions, dans l'ordre des semaines.
const quizQuestions = <QuizQuestion>[
  QuizQuestion('transfert', scam: true),
  QuizQuestion('ami', scam: false),
  QuizQuestion('gain', scam: true),
  QuizQuestion('proche', scam: true),
  QuizQuestion('code', scam: true),
  QuizQuestion('banque', scam: false),
  QuizQuestion('lien', scam: true),
  QuizQuestion('emploi', scam: true),
  QuizQuestion('virus', scam: true),
  QuizQuestion('apk', scam: true),
  QuizQuestion('pret', scam: true),
  QuizQuestion('ussd', scam: true),
];

/// Semaine de [time] : nombre de semaines (du lundi) depuis le lundi
/// 5 janvier 1970, à l'heure du téléphone.
int quizWeek(DateTime time) {
  final local = time.toLocal();
  final day = DateTime.utc(local.year, local.month, local.day);
  final firstMonday = DateTime.utc(1970, 1, 5);
  return day.difference(firstMonday).inDays ~/ 7;
}

/// Question de la semaine de [time], parmi [questions].
QuizQuestion quizQuestionFor(
  DateTime time, [
  List<QuizQuestion> questions = quizQuestions,
]) => questions[quizWeek(time) % questions.length];

/// Questions du quiz : celles de l'appli, puis celles de l'équipe.
final Provider<List<QuizQuestion>> quizQuestionsProvider = Provider(
  (ref) => [...quizQuestions, ...ref.watch(teamQuizProvider)],
);

/// Horloge du quiz ; remplacée dans les tests.
final Provider<DateTime Function()> quizClockProvider = Provider(
  (ref) => DateTime.now,
);

/// Réponses données : semaine → bonne réponse ou non.
final NotifierProvider<QuizController, Map<int, bool>> quizProvider =
    NotifierProvider(QuizController.new);

/// Garde les réponses sur le téléphone.
class QuizController extends Notifier<Map<int, bool>> {
  /// Clé de stockage dans les préférences.
  static const storageKey = 'quiz_v1';

  @override
  Map<int, bool> build() {
    final raw = ref.watch(sharedPreferencesProvider).getString(storageKey);
    if (raw == null) return const {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, Object?>) return const {};
      return {
        for (final MapEntry(:key, :value) in decoded.entries)
          if (int.tryParse(key) case final week? when value is bool)
            week: value,
      };
    } on FormatException {
      return const {};
    }
  }

  /// Répond à la question de la semaine ; une seule réponse par semaine.
  Future<void> answer({required bool scam}) async {
    final now = ref.read(quizClockProvider)();
    final week = quizWeek(now);
    if (state.containsKey(week)) return;
    final right =
        quizQuestionFor(now, ref.read(quizQuestionsProvider)).scam == scam;
    state = {...state, week: right};
    await ref
        .read(sharedPreferencesProvider)
        .setString(
          storageKey,
          jsonEncode({
            for (final MapEntry(:key, :value) in state.entries) '$key': value,
          }),
        );
  }
}
