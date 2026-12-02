// Évalue les corpus de messages et échoue si un seuil n'est pas atteint.
//
// Usage, depuis packages/safelink_engine :
//   dart run tool/evaluate_messages.dart [--corpus <fichier>] [--report <fichier>]
//
// Sans --corpus, évalue le corpus français puis le corpus anglais, avec les
// mêmes seuils bloquants.
import 'dart:io';

import 'package:safelink_engine/safelink_engine.dart';
import 'package:safelink_engine/src/evaluation/message_corpus.dart';

const _defaultCorpora = {
  'français': '../../data/corpus/messages.tsv',
  'anglais': '../../data/corpus/messages_en.tsv',
};

void main(List<String> args) {
  var corpora = _defaultCorpora;
  String? reportPath;
  for (var i = 0; i < args.length; i++) {
    if (args[i] == '--corpus' && i + 1 < args.length) {
      final path = args[++i];
      corpora = {path: path};
    }
    if (args[i] == '--report' && i + 1 < args.length) reportPath = args[++i];
  }
  final analyzer = MessageAnalyzer();
  for (final MapEntry(key: name, value: path) in corpora.entries) {
    final entries = parseMessageCorpus(File(path).readAsStringSync());
    final report = MessageCorpusReport.evaluate(entries, analyzer);
    final markdown = report.toMarkdown(
      title: 'Évaluation du corpus de messages ($name)',
    );
    stdout.writeln(markdown);
    if (reportPath != null) {
      File(reportPath).writeAsStringSync(markdown, mode: FileMode.append);
    }
    final failures = report.failures;
    if (failures.isNotEmpty) {
      stderr.writeln('Seuils non atteints ($name) :');
      for (final failure in failures) {
        stderr.writeln('- $failure');
      }
      exitCode = 1;
    }
  }
}
