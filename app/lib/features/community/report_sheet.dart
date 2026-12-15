import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/core/build_info.dart';
import 'package:safelink/core/icons/safe_icons.dart';
import 'package:safelink/core/theme/safelink_colors.dart';
import 'package:safelink/features/ai/ai_advice.dart';
import 'package:safelink/features/analysis/analysis_service.dart';
import 'package:safelink/features/capture/capture_layout.dart';
import 'package:safelink/features/community/account_session.dart';
import 'package:safelink/features/community/community_api.dart';
import 'package:safelink/features/community/photo_redaction.dart';
import 'package:safelink/features/community/remote_content.dart';
import 'package:safelink/features/community/report_analysis.dart';
import 'package:safelink/features/community/report_analysis_view.dart';
import 'package:safelink/features/results/sentence_readings.dart';
import 'package:safelink/l10n/generated/app_localizations.dart';
import 'package:safelink_engine/safelink_engine.dart';

/// Code du niveau pour le serveur ; `null` si le résultat ne se signale pas.
String? reportLevel(RiskLevel level) => switch (level) {
  RiskLevel.danger => 'danger',
  RiskLevel.attention => 'attention',
  _ => null,
};

/// Élément d'un signalement « photo » sans extrait.
const photoElement = 'Capture d’écran';

/// Éléments qu'on peut signaler pour [outcome] : la capture d'écran
/// vérifiée ([capture], chiffres floutés à l'envoi), liens dangereux ou
/// suspects, numéros du message, et le message lui-même (extrait masqué),
/// du plus utile au moins utile. Vide si le résultat ne présente pas de
/// risque.
List<ReportDraft> reportCandidates(
  AnalysisOutcome outcome, {
  CaptureAttachment? capture,
}) {
  final level = reportLevel(outcome.level);
  if (level == null) return const [];
  String link(ParsedUrl url) => '${url.scheme}://${url.host}${url.path}';
  List<String> codes(Iterable<RiskSignal> signals) => <String>{
    for (final s in signals)
      if (s.severity != Severity.info) s.code,
  }.toList();
  switch (outcome) {
    case LinkOutcome(:final result):
      final url = result.url;
      if (url == null) return const [];
      return [
        ReportDraft(
          kind: ReportKind.link,
          element: link(url),
          level: level,
          motive: ReportMotive.fakeSite,
          signals: codes([
            ...result.signals,
            for (final d in outcome.destinations.values) ...d.signals,
          ]),
        ),
      ];
    case MessageOutcome(:final result, :final document):
      final message = result.message;
      final readings = visibleReadings(message);
      final worst = readings.isEmpty
          ? null
          : (readings.toList()
                  ..sort((a, b) => b.severity.rank.compareTo(a.severity.rank)))
                .first;
      final excerpt = worst?.excerpt;
      final signals = codes([
        ...?document?.signals,
        ...message.signals,
        for (final l in result.links) ...l.result.signals,
      ]);
      final motive = _motiveOf(signals);
      return [
        // Sans les mots lus et leur place, rien ne peut être flouté : pas
        // de capture.
        if (capture?.layout != null)
          ReportDraft(
            kind: ReportKind.photo,
            element: excerpt ?? photoElement,
            level: level,
            motive: motive,
            excerpt: excerpt,
            signals: signals,
          ),
        for (final l in result.links)
          if (reportLevel(l.result.level) != null && l.result.url != null)
            ReportDraft(
              kind: ReportKind.link,
              element: link(l.result.url!),
              level: reportLevel(l.result.level)!,
              motive: motive,
              excerpt: excerpt,
              signals: signals,
            ),
        for (final phone
            in message.extraction?.phoneNumbers ??
                const <ExtractedPhoneNumber>[])
          ReportDraft(
            kind: ReportKind.phone,
            element: phone.digits,
            level: level,
            motive: motive,
            excerpt: excerpt,
            signals: signals,
          ),
        if (document != null && document.facts.fileName != null)
          ReportDraft(
            kind: ReportKind.document,
            element: document.facts.fileName!,
            level: level,
            motive: motive,
            excerpt: excerpt,
            signals: signals,
          ),
        if (excerpt != null)
          ReportDraft(
            kind: ReportKind.message,
            element: excerpt,
            level: level,
            motive: motive,
            signals: signals,
          ),
      ];
  }
}

ReportMotive _motiveOf(List<String> codes) {
  bool any(String prefix) => codes.any((c) => c.startsWith(prefix));
  if (any('MSG_FAKE_RELATIVE')) return ReportMotive.impersonation;
  if (any('MSG_PRIZE') || any('MSG_SELECTION')) return ReportMotive.gain;
  if (any('DOC_PROGRAM') || any('APK_')) return ReportMotive.fakeApp;
  if (any('MSG_PAYMENT') ||
      any('MSG_MONEY') ||
      any('MSG_USSD') ||
      any('MSG_SECRET') ||
      any('MSG_CREDENTIALS') ||
      any('MSG_MISTAKEN')) {
    return ReportMotive.mobileMoney;
  }
  if (any('MSG_IMPERSONATION')) return ReportMotive.impersonation;
  if (any('URL_') || any('DOC_HTML')) return ReportMotive.fakeSite;
  return ReportMotive.other;
}

/// Libellé d'un motif.
String reportMotiveLabel(ReportMotive motive, AppLocalizations l10n) =>
    switch (motive) {
      ReportMotive.mobileMoney => l10n.reportMotiveMobileMoney,
      ReportMotive.gain => l10n.reportMotiveGain,
      ReportMotive.fakeSite => l10n.reportMotiveFakeSite,
      ReportMotive.fakeApp => l10n.reportMotiveFakeApp,
      ReportMotive.impersonation => l10n.reportMotiveImpersonation,
      ReportMotive.other => l10n.reportMotiveOther,
    };

/// Élément signalé, tel qu'il est montré : lien sans « https:// », numéro
/// groupé, extrait entre guillemets.
String reportElementLabel(ReportDraft draft, AppLocalizations l10n) =>
    switch (draft.kind) {
      ReportKind.link => l10n.reportElementLink(
        draft.element.replaceFirst(RegExp('^https?://'), ''),
      ),
      ReportKind.phone => l10n.reportElementPhone(groupDigits(draft.element)),
      ReportKind.document => l10n.reportElementDocument(draft.element),
      ReportKind.app => draft.element,
      ReportKind.message => l10n.reportElementMessage,
      ReportKind.photo => l10n.reportElementPhoto,
    };

/// « 70123456 » → « 70 12 34 56 » ; « +22670123456 » → « +226 70 12 34
/// 56 ».
String groupDigits(String digits) {
  final plus = digits.startsWith('+');
  final body = digits.replaceAll(RegExp(r'\D'), '');
  final local = plus && body.length > 8
      ? body.substring(body.length - 8)
      : body;
  final prefix = plus
      ? '+${body.substring(0, body.length - local.length)} '
      : '';
  final head = local.length.isOdd ? local.substring(0, 1) : '';
  final pairs = [
    for (var i = head.length; i < local.length; i += 2)
      local.substring(i, i + 2),
  ];
  return '$prefix${[if (head.isNotEmpty) head, ...pairs].join(' ')}'.trim();
}

/// Bouton « Signaler aux autres utilisateurs », sous un résultat qui
/// présente un risque ; caché sinon.
class ReportButton extends ConsumerWidget {
  const new({required this.outcome, this.capture, this.request, super.key});

  final AnalysisOutcome outcome;

  /// Vérification d'origine : sert à joindre l'avis de l'IA déjà reçu.
  final AnalysisRequest? request;

  /// Capture d'écran vérifiée, qu'on peut joindre floutée.
  final CaptureAttachment? capture;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(communityEnabledProvider)) return const SizedBox.shrink();
    // Réglages à distance : signalements ou captures suspendus.
    final settings = ref.watch(remoteSettingsProvider);
    if (!settings.allows('signalements')) return const SizedBox.shrink();
    final candidates = reportCandidates(
      outcome,
      capture: settings.allows('photos') ? capture : null,
    );
    if (candidates.isEmpty) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: OutlinedButton.icon(
        icon: const Icon(SafeIcons.campaign),
        label: Text(l10n.reportButton),
        onPressed: () {
          // L'analyse montrée à la personne part avec le signalement
          // (maquettes « Signalement complet — 15/12 »), avec l'avis de
          // l'IA s'il a été reçu.
          final request = this.request;
          final ai =
              request != null && ref.read(aiAdviceProvider(request).exists)
              ? switch (ref.read(aiAdviceProvider(request)).value) {
                  final AiAdviceReady ready => ready,
                  _ => null,
                }
              : null;
          final analysis = ReportAnalysis.fromOutcome(
            outcome,
            l10n,
            ai: ai,
            version: gitRevision.isEmpty ? null : gitRevision,
          );
          showModalBottomSheet<void>(
            context: context,
            showDragHandle: true,
            isScrollControlled: true,
            useSafeArea: true,
            builder: (context) => ReportSheet(
              candidates: candidates,
              capture: capture,
              analysis: analysis,
            ),
          );
        },
      ),
    );
  }
}

/// Feuille « Signaler » : élément, motif, commentaire, puis envoi.
class ReportSheet extends ConsumerStatefulWidget {
  const new({required this.candidates, this.capture, this.analysis, super.key});

  final List<ReportDraft> candidates;

  /// Analyse montrée à la personne, jointe au signalement.
  final ReportAnalysis? analysis;

  /// Capture d'écran d'un signalement « photo ».
  final CaptureAttachment? capture;

  @override
  ConsumerState<ReportSheet> createState() => _ReportSheetState();
}

class _ReportSheetState extends ConsumerState<ReportSheet> {
  late ReportDraft _draft = widget.candidates.first;
  late ReportMotive _motive = _draft.motive;
  final _comment = TextEditingController();

  /// Texte lu sur l'image d'un signalement « photo », tel qu'il a été lu,
  /// et le texte que la personne corrige avant l'envoi.
  late final String _read = _readText();
  late final _text = TextEditingController(text: _read);
  bool _sending = false;
  ReportSendResult? _result;

  /// Capture floutée, préparée dès l'ouverture de la feuille.
  Future<Uint8List?>? _photo;

  @override
  void initState() {
    super.initState();
    final capture = widget.capture;
    final layout = capture?.layout;
    if (capture != null &&
        layout != null &&
        widget.candidates.any((c) => c.kind == ReportKind.photo)) {
      _photo = ref
          .read(photoRedactorProvider)(capture)
          .then<Uint8List?>((bytes) => bytes, onError: (Object _) => null);
    }
  }

  String _readText() {
    for (final c in widget.candidates) {
      if (c.kind == ReportKind.photo) {
        return clipReportText(c.excerpt ?? '', maxReportElement);
      }
    }
    return '';
  }

  @override
  void dispose() {
    _comment.dispose();
    _text.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    setState(() => _sending = true);
    // Avec un compte : le signalement apparaît dans « Mon compte ».
    final session = await ref.read(accountProvider.notifier).fresh();
    var draft = _draft
        .copyWith(motive: _motive, comment: _comment.text)
        .withAnalysis(widget.analysis);
    if (draft.kind == ReportKind.photo) {
      draft = draft.withText(_text.text);
      final image = await _photo;
      if (!mounted) return;
      if (image == null) {
        setState(() {
          _sending = false;
          _result = ReportSendResult.failed;
        });
        return;
      }
      draft = draft.withImage(image);
    }
    final result = await ref
        .read(communityApiProvider)
        .report(
          draft,
          installation: ref.read(installationIdProvider),
          appVersion: gitRevision,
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
            Text(l10n.reportSentBody, textAlign: TextAlign.center),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(l10n.reportClose),
            ),
          ],
        ),
      );
    }
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        0,
        16,
        16 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Text(
                l10n.reportCommunityTitle,
                style: theme.textTheme.titleLarge,
              ),
            ),
            const SizedBox(height: 4),
            Text(l10n.reportIntro, style: theme.textTheme.bodyMedium),
            const SizedBox(height: 16),
            Text(l10n.reportWhat, style: theme.textTheme.titleSmall),
            const SizedBox(height: 4),
            RadioGroup<ReportDraft>(
              groupValue: _draft,
              onChanged: (value) {
                if (value != null) setState(() => _draft = value);
              },
              child: Column(
                children: [
                  for (final c in widget.candidates)
                    RadioListTile<ReportDraft>(
                      contentPadding: EdgeInsets.zero,
                      value: c,
                      title: Text(reportElementLabel(c, l10n)),
                      subtitle: c.kind == ReportKind.photo
                          ? Text(l10n.reportPhotoHint)
                          : c.kind == ReportKind.message
                          ? Text(
                              '« ${keepSumsTogether(c.element)} »',
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                            )
                          : null,
                    ),
                ],
              ),
            ),
            if (_draft.kind == ReportKind.photo && _photo != null)
              _PhotoPreview(photo: _photo!),
            if (_draft.kind == ReportKind.photo) ...[
              const SizedBox(height: 12),
              _PhotoText(controller: _text, read: _read),
            ],
            const SizedBox(height: 12),
            DropdownButtonFormField<ReportMotive>(
              initialValue: _motive,
              decoration: InputDecoration(labelText: l10n.reportMotive),
              items: [
                for (final m in ReportMotive.values)
                  DropdownMenuItem(
                    value: m,
                    child: Text(reportMotiveLabel(m, l10n)),
                  ),
              ],
              onChanged: (value) {
                if (value != null) setState(() => _motive = value);
              },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _comment,
              maxLength: 300,
              maxLines: 3,
              minLines: 1,
              decoration: InputDecoration(
                labelText: l10n.reportComment,
                helperText: l10n.reportCommentHelp,
              ),
            ),
            if (widget.analysis case final analysis? when !analysis.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4, bottom: 8),
                child: ReportAnalysisCard(analysis: analysis),
              ),
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ExcludeSemantics(
                  child: Icon(
                    SafeIcons.lock,
                    size: 20,
                    color: colors.textSecondary,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    ref.watch(accountProvider).value == null
                        ? l10n.reportPrivacy
                        : '${l10n.reportPrivacy} ${l10n.reportWithAccount}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
            if (_result case final result?) ...[
              const SizedBox(height: 12),
              Text(
                result == ReportSendResult.limit
                    ? l10n.reportLimit
                    : l10n.reportCommunityFailed,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.danger,
                ),
              ),
            ],
            const SizedBox(height: 16),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
              ),
              icon: _sending
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(SafeIcons.outgoingMail),
              label: Text(l10n.reportSend),
              onPressed: _sending || _result == ReportSendResult.limit
                  ? null
                  : _send,
            ),
          ],
        ),
      ),
    );
  }
}

/// Aperçu de la capture telle qu'elle partira, chiffres floutés.
/// Texte lu sur l'image, à corriger : fond jaune pâle tant qu'il n'est
/// pas corrigé, « Remettre le texte lu sur l'image » ensuite.
class _PhotoText extends StatelessWidget {
  const new({required this.controller, required this.read});

  final TextEditingController controller;
  final String read;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = SafeLinkColors.of(context);
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) {
        final raw = read.isNotEmpty && value.text == read;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: controller,
              maxLength: maxReportElement,
              minLines: 3,
              maxLines: 8,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: l10n.reportPhotoText,
                helperText: l10n.reportPhotoTextHelp,
                helperMaxLines: 4,
                filled: raw,
                fillColor: raw ? colors.warning.withValues(alpha: 0.08) : null,
                counterText: [
                  if (read.isNotEmpty && raw) l10n.reportPhotoTextRead,
                  if (read.isNotEmpty && !raw) l10n.reportPhotoTextFixed,
                  '${value.text.length}/$maxReportElement',
                ].join(' · '),
              ),
            ),
            if (read.isNotEmpty && !raw)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  icon: const Icon(SafeIcons.refresh),
                  label: Text(l10n.reportPhotoTextReset),
                  onPressed: () => controller.text = read,
                ),
              ),
          ],
        );
      },
    );
  }
}

class _PhotoPreview extends StatelessWidget {
  const new({required this.photo});

  final Future<Uint8List?> photo;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = SafeLinkColors.of(context);
    return FutureBuilder<Uint8List?>(
      future: photo,
      builder: (context, snapshot) {
        final bytes = snapshot.data;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 4),
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Container(
                height: 240,
                color: colors.canvas,
                alignment: Alignment.center,
                child: switch (snapshot.connectionState) {
                  ConnectionState.done when bytes != null => Semantics(
                    image: true,
                    label: l10n.reportPhotoPreview,
                    child: Image.memory(
                      bytes,
                      fit: BoxFit.contain,
                      errorBuilder: (context, _, _) =>
                          Text(l10n.reportPhotoFailed),
                    ),
                  ),
                  ConnectionState.done => Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      l10n.reportPhotoFailed,
                      textAlign: TextAlign.center,
                    ),
                  ),
                  _ => const CircularProgressIndicator(),
                },
              ),
            ),
            const SizedBox(height: 6),
            Text(
              l10n.reportPhotoCheck,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.textSecondary,
              ),
            ),
          ],
        );
      },
    );
  }
}
