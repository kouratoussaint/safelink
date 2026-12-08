import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/core/build_info.dart';
import 'package:safelink/core/icons/safe_icons.dart';
import 'package:safelink/core/theme/safelink_colors.dart';
import 'package:safelink/features/analysis/analysis_service.dart';
import 'package:safelink/features/community/account_session.dart';
import 'package:safelink/features/community/community_api.dart';
import 'package:safelink/features/feedback/feedback_mail.dart';
import 'package:safelink/features/results/share_card.dart';
import 'package:safelink/l10n/generated/app_localizations.dart';
import 'package:safelink_engine/safelink_engine.dart';

// « Ce résultat est faux ? » (issue #76, étape 4b) : le retour part
// directement à l'équipe, dans la console (fonction `retour`) ; sans
// serveur, l'utilisateur écrit lui-même un e-mail préparé. Dans les deux
// cas, il ne contient que le type d'analyse, le verdict, les noms de
// sites, les codes des indices et les versions : jamais l'adresse complète
// d'un lien, le texte d'un message ni un numéro. Le commentaire facultatif
// est masqué par le serveur (numéros, e-mails).

/// Contenu d'un signalement de résultat faux.
final class FalseResultReport {
  const new({
    required this.kind,
    required this.level,
    required this.sites,
    required this.codes,
    required this.rules,
  });

  /// Résultat d'un lien ou d'un message.
  factory ofOutcome(AnalysisOutcome outcome) {
    final links = switch (outcome) {
      LinkOutcome(:final result) => [result],
      MessageOutcome(:final result) => [for (final l in result.links) l.result],
    };
    final all = [...links, ...outcome.destinations.values];
    return FalseResultReport(
      kind: outcome is LinkOutcome ? 'lien' : 'message',
      level: outcome.level,
      sites: {for (final l in all) ?ShareCardData.domainOf(l)}.toList(),
      codes: {
        if (outcome case MessageOutcome(:final result))
          for (final s in result.message.signals) s.code,
        for (final l in all)
          for (final s in l.signals) s.code,
      }.toList(),
      rules: {
        if (outcome case MessageOutcome(:final result))
          result.message.rulesVersion,
        for (final l in all) l.rulesVersion,
      }.toList(),
    );
  }

  /// Résultat d'un fichier APK : l'identifiant de l'appli tient lieu de site.
  factory ofApk(ApkAnalysisResult result) => FalseResultReport(
    kind: 'apk',
    level: result.level,
    sites: [?result.facts?.packageName],
    codes: [for (final s in result.signals) s.code],
    rules: [result.rulesVersion],
  );

  final String kind;
  final RiskLevel level;
  final List<String> sites;
  final List<String> codes;
  final List<String> rules;

  /// Ce que pense l'utilisateur par défaut : un résultat inquiétant lui
  /// semble faux parce qu'il s'inquiète pour rien, et inversement.
  FalseResultDirection get likelyDirection =>
      level == RiskLevel.danger || level == RiskLevel.attention
      ? FalseResultDirection.tooWorried
      : FalseResultDirection.missed;

  /// Corps envoyé à la fonction `retour`.
  Map<String, Object?> toJson({
    required FalseResultDirection direction,
    required String appVersion,
    String? comment,
  }) => {
    'kind': kind,
    'level': level.name,
    'direction': direction.code,
    'sites': sites.take(10).toList(),
    'codes': codes.take(40).toList(),
    'rules': rules.take(5).toList(),
    if (comment != null && comment.trim().isNotEmpty) 'comment': comment.trim(),
    'app_version': appVersion,
  };

  /// Texte de l'e-mail, montré tel quel avant l'envoi.
  String body(AppLocalizations l10n, String appVersion) => l10n.falseResultBody(
    kind,
    level.name,
    sites.isEmpty ? '-' : sites.join(', '),
    codes.isEmpty ? '-' : codes.join(', '),
    rules.join(', '),
    appVersion,
  );
}

/// Ce qui semble faux à l'utilisateur.
enum FalseResultDirection {
  /// SafeLink s'inquiète pour rien.
  tooWorried('faux_positif'),

  /// SafeLink n'a pas vu le danger.
  missed('faux_negatif'),

  /// Autre chose.
  other('autre');

  new(this.code);

  /// Code pour le serveur.
  final String code;

  /// Libellé montré à l'utilisateur et dans la console.
  String label(AppLocalizations l10n) => switch (this) {
    tooWorried => l10n.falseResultTooWorried,
    missed => l10n.falseResultMissed,
    other => l10n.falseResultOther,
  };

  /// Direction d'après son code ; « autre » si inconnu.
  static FalseResultDirection ofCode(String code) => values.firstWhere(
    (d) => d.code == code,
    orElse: () => FalseResultDirection.other,
  );
}

/// Bouton « Ce résultat est faux ? » : envoie le retour à l'équipe si le
/// serveur est configuré, sinon prépare un e-mail ; caché sans l'un ni
/// l'autre.
class FalseResultButton extends ConsumerWidget {
  const new({required this.report, super.key});

  final FalseResultReport report;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final to = ref.watch(contactAddressProvider);
    final online = ref.watch(communityEnabledProvider);
    if (to == null && !online) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    return TextButton.icon(
      icon: const Icon(SafeIcons.feedback),
      label: Text(l10n.falseResultButton),
      onPressed: () async {
        if (!online) {
          await writeFalseResultMail(context, ref, report, to!);
          return;
        }
        // La feuille rend `true` si l'utilisateur préfère l'e-mail.
        final byMail = await showModalBottomSheet<bool>(
          context: context,
          showDragHandle: true,
          isScrollControlled: true,
          useSafeArea: true,
          builder: (context) => FalseResultSheet(report: report),
        );
        if (byMail == true && to != null && context.mounted) {
          await writeFalseResultMail(context, ref, report, to);
        }
      },
    );
  }
}

/// Prépare l'e-mail « résultat à revoir ».
Future<void> writeFalseResultMail(
  BuildContext context,
  WidgetRef ref,
  FalseResultReport report,
  String to,
) async {
  final l10n = AppLocalizations.of(context);
  final version = await _version(ref);
  if (!context.mounted) return;
  await writeFeedbackMail(
    context,
    ref,
    to: to,
    title: l10n.falseResultTitle,
    intro: l10n.falseResultIntro,
    subject: l10n.falseResultSubject,
    body: report.body(l10n, version),
  );
}

Future<String> _version(WidgetRef ref) async {
  try {
    return (await ref.read(packageInfoProvider.future)).version;
  } on Exception {
    return '?';
  }
}

/// Feuille « Ce résultat est faux ? » : ce qui part, ce qui semble faux,
/// un commentaire facultatif.
class FalseResultSheet extends ConsumerStatefulWidget {
  const new({required this.report, super.key});

  final FalseResultReport report;

  @override
  ConsumerState<FalseResultSheet> createState() => _FalseResultSheetState();
}

class _FalseResultSheetState extends ConsumerState<FalseResultSheet> {
  late FalseResultDirection _direction = widget.report.likelyDirection;
  final _comment = TextEditingController();
  bool _sending = false;
  ReportSendResult? _result;

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    setState(() => _sending = true);
    final session = await ref.read(accountProvider.notifier).fresh();
    final version = await _version(ref);
    final result = await ref
        .read(communityApiProvider)
        .feedback(
          widget.report.toJson(
            direction: _direction,
            comment: _comment.text,
            appVersion: [
              version,
              if (gitRevision.isNotEmpty) gitRevision,
            ].join(' ').characters.take(40).toString(),
          ),
          installation: ref.read(installationIdProvider),
          session: session,
        );
    if (!mounted) return;
    setState(() {
      _sending = false;
      _result = result;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = SafeLinkColors.of(context);
    final report = widget.report;
    if (_result == ReportSendResult.sent) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(SafeIcons.checkCircle, size: 56, color: colors.success),
            const SizedBox(height: 12),
            Semantics(
              header: true,
              child: Text(
                l10n.reportSentTitle,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleLarge,
              ),
            ),
            const SizedBox(height: 8),
            Text(l10n.falseResultSentBody, textAlign: TextAlign.center),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(l10n.reportClose),
            ),
          ],
        ),
      );
    }
    final to = ref.watch(contactAddressProvider);
    final summary = [
      l10n.falseResultSummaryKind(report.kind, report.level.name),
      if (report.sites.isNotEmpty)
        l10n.falseResultSummarySites(report.sites.join(', ')),
      if (report.codes.isNotEmpty)
        l10n.falseResultSummaryCodes(report.codes.join(', ')),
    ].join('\n');
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(
            header: true,
            child: Text(
              l10n.falseResultTitle,
              style: theme.textTheme.titleLarge,
            ),
          ),
          const SizedBox(height: 8),
          Text(l10n.falseResultSendIntro),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              summary,
              style: theme.textTheme.bodySmall?.copyWith(
                fontFamily: 'monospace',
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(l10n.falseResultWhat, style: theme.textTheme.titleSmall),
          const SizedBox(height: 4),
          RadioGroup<FalseResultDirection>(
            groupValue: _direction,
            onChanged: (value) {
              if (value != null) setState(() => _direction = value);
            },
            child: Column(
              children: [
                for (final d in FalseResultDirection.values)
                  RadioListTile<FalseResultDirection>(
                    value: d,
                    contentPadding: EdgeInsets.zero,
                    title: Text(d.label(l10n)),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _comment,
            maxLength: 500,
            minLines: 2,
            maxLines: 4,
            decoration: InputDecoration(
              labelText: l10n.reportComment,
              helperText: l10n.reportCommentHelp,
              border: const OutlineInputBorder(),
            ),
          ),
          if (_result case final result?) ...[
            const SizedBox(height: 8),
            Text(
              result == ReportSendResult.limit
                  ? l10n.falseResultLimit
                  : l10n.falseResultFailed,
              style: TextStyle(color: colors.danger),
            ),
          ],
          const SizedBox(height: 12),
          FilledButton.icon(
            icon: _sending
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(SafeIcons.outgoingMail),
            label: Text(l10n.falseResultSend),
            onPressed: _sending || _result == ReportSendResult.limit
                ? null
                : _send,
          ),
          if (to != null && _result != null)
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(l10n.falseResultByMail),
            ),
        ],
      ),
    );
  }
}
