import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/app/routes.dart';
import 'package:safelink/core/icons/safe_icons.dart';
import 'package:safelink/core/theme/safelink_colors.dart';
import 'package:safelink/core/widgets/surfaces.dart';
import 'package:safelink/features/analysis/analysis_service.dart';
import 'package:safelink/features/capture/capture_layout.dart';
import 'package:safelink/features/capture/capture_screen.dart'
    show checkReadText;
import 'package:safelink/features/history/history_controller.dart';
import 'package:safelink/features/results/reason_tiles.dart';
import 'package:safelink/features/results/sentence_readings.dart';
import 'package:safelink/features/results/verdict_presentation.dart';
import 'package:safelink/features/scanner/qr_payload.dart';
import 'package:safelink/features/share/shared_content.dart';
import 'package:safelink/l10n/generated/app_localizations.dart';
import 'package:safelink_engine/safelink_engine.dart';

// Capture annotée (04/12/2026, demande du porteur) : le résultat d'une
// capture montre l'image elle-même, avec un cadre numéroté autour de
// chaque passage relevé (lien inquiétant, demande de code, faux numéro…).
// Les numéros renvoient aux explications sous l'image. L'image reste en
// mémoire : elle n'est ni enregistrée ni envoyée.

/// Passage marqué sur une capture.
@immutable
final class CaptureMark {
  /// Crée une marque.
  const new({
    required this.number,
    required this.level,
    required this.boxes,
    required this.labels,
    this.doubtful = false,
  });

  /// Numéro montré sur l'image, à partir de 1.
  final int number;

  /// Niveau le plus grave des indices du passage.
  final RiskLevel level;

  /// Cadres du passage (un par ligne), en fractions de l'image.
  final List<Rect> boxes;

  /// Explications courtes des indices du passage.
  final List<String> labels;

  /// Vrai si un mot du passage a peut-être été mal lu.
  final bool doubtful;
}

/// Image d'une capture et ses marques.
@immutable
final class AnnotatedCaptureData {
  /// Crée l'image annotée ; sans [aspectRatio], l'image est montrée sans
  /// marque.
  const new({required this.image, this.aspectRatio, this.marks = const []});

  /// Octets de l'image.
  final Uint8List image;

  /// Largeur divisée par hauteur ; `null` si inconnue.
  final double? aspectRatio;

  /// Passages marqués, dans l'ordre de lecture.
  final List<CaptureMark> marks;
}

/// Longueur au-delà de laquelle un passage précis n'est pas marqué sur
/// l'image.
const maxMarkLength = 140;

/// Longueur au-delà de laquelle une phrase n'est pas encadrée en entier :
/// seuls ses passages précis le sont (texte lu sans ponctuation).
const maxSentenceMarkLength = 360;

/// Capture de [capture] annotée d'après le résultat [outcome] du texte
/// [checked].
AnnotatedCaptureData annotateCapture(
  CaptureAttachment capture,
  String checked,
  MessageOutcome outcome,
  AppLocalizations l10n,
) {
  final layout = capture.layout;
  if (layout == null) return AnnotatedCaptureData(image: capture.image);
  final result = outcome.result;
  final candidates = <({int start, int end, RiskLevel level, String label})>[];
  // Lecture phrase par phrase : chaque phrase qui pose problème est
  // encadrée en entier, avec son sens en légende.
  for (final reading in visibleReadings(result.message)) {
    final level = readingLevel(reading);
    final label = sentenceMeaningText(reading.meaning, l10n);
    final span = reading.span;
    if (_isFramedWhole(checked, layout, span)) {
      candidates.add((
        start: span.start,
        end: span.end,
        level: level,
        label: label,
      ));
      continue;
    }
    // Une « phrase » sans ponctuation sur plusieurs lignes (page web, texte
    // lu sans point) ne montre rien de précis : seuls ses passages précis
    // sont encadrés, chacun avec son propre sens.
    for (final finding in result.message.findings) {
      final base = SentenceMeaning.ofCode[finding.signal.code];
      if (base == null) continue;
      final own = base == SentenceMeaning.asksMoney ? reading.meaning : base;
      for (final (i, focus) in finding.spans.indexed) {
        if (finding.spanSeverities[i] == Severity.info ||
            !span.contains(focus) ||
            focus.end - focus.start > maxMarkLength) {
          continue;
        }
        candidates.add((
          start: focus.start,
          end: focus.end,
          level: VerdictPresentation.levelOfSeverity(finding.spanSeverities[i]),
          label: sentenceMeaningText(own, l10n),
        ));
      }
    }
  }
  for (final link in result.links) {
    final destination = outcome.destinationOf(link.result);
    final level = RiskLevel.mostSevere([
      link.result.level,
      ?destination?.level,
    ]);
    // Un lien seulement incertain (« Analyse insuffisante ») n'est pas
    // marqué : ses indices précis le sont.
    if (level.rank < RiskLevel.attention.rank) continue;
    candidates.add((
      start: link.link.span.start,
      end: link.link.span.end,
      level: level,
      label: VerdictPresentation.forLinkWithDestination(
        link.result,
        destination,
        l10n,
      ).label,
    ));
  }
  candidates.sort((a, b) => a.start.compareTo(b.start));

  // Les passages qui se chevauchent forment une seule marque.
  final groups =
      <({int start, int end, RiskLevel level, List<String> labels})>[];
  for (final c in candidates) {
    final last = groups.isEmpty ? null : groups.last;
    if (last != null && c.start < last.end) {
      groups.last = (
        start: last.start,
        end: c.end > last.end ? c.end : last.end,
        level: RiskLevel.mostSevere([last.level, c.level]),
        labels: [...last.labels, if (!last.labels.contains(c.label)) c.label],
      );
    } else {
      groups.add((
        start: c.start,
        end: c.end,
        level: c.level,
        labels: [c.label],
      ));
    }
  }
  final marks = <CaptureMark>[];
  for (final g in groups) {
    final boxes = layout.boxesFor(checked, g.start, g.end);
    if (boxes.isEmpty) continue;
    marks.add(
      CaptureMark(
        number: marks.length + 1,
        level: g.level,
        boxes: boxes,
        labels: g.labels,
        doubtful: layout.isDoubtful(checked, g.start, g.end),
      ),
    );
  }
  return AnnotatedCaptureData(
    image: capture.image,
    aspectRatio: layout.aspectRatio,
    marks: marks,
  );
}

/// Vrai si la phrase [span] de [text] peut être encadrée en entier : pas
/// trop longue, et finie par une ponctuation ou tenant sur deux lignes au
/// plus (un texte lu sans point forme sinon une seule « phrase » qui
/// couvrirait toute la page).
bool _isFramedWhole(String text, CaptureLayout layout, MessageSpan span) {
  if (span.end - span.start > maxSentenceMarkLength) return false;
  if (_sentenceEnd.hasMatch(text.substring(span.start, span.end))) return true;
  return layout.boxesFor(text, span.start, span.end).length <= 2;
}

final _sentenceEnd = RegExp(r'[.!?…»"]$');

/// Capture avec ses cadres et leurs numéros.
class AnnotatedCapture extends StatelessWidget {
  const new({
    required this.data,
    this.compact = false,
    this.onTapMark,
    super.key,
  });

  final AnnotatedCaptureData data;

  /// Numéros plus petits (image à partager).
  final bool compact;

  /// Touche d'une marque.
  final ValueChanged<CaptureMark>? onTapMark;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final image = Image.memory(
      data.image,
      fit: BoxFit.fill,
      gaplessPlayback: true,
      errorBuilder: (_, _, _) => const SizedBox.shrink(),
    );
    final ratio = data.aspectRatio;
    if (ratio == null) {
      return Semantics(
        image: true,
        label: l10n.captureImageSemantics,
        child: Image.memory(
          data.image,
          fit: BoxFit.contain,
          gaplessPlayback: true,
          errorBuilder: (_, _, _) => const SizedBox.shrink(),
        ),
      );
    }
    final badge = compact ? 20.0 : 28.0;
    return Semantics(
      image: true,
      label: l10n.captureImageAnnotated,
      child: AspectRatio(
        aspectRatio: ratio,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final size = constraints.biggest;
            Rect scaled(Rect r) => Rect.fromLTRB(
              r.left * size.width,
              r.top * size.height,
              r.right * size.width,
              r.bottom * size.height,
            ).inflate(3);
            return Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(child: image),
                Positioned.fill(
                  child: CustomPaint(
                    painter: _MarksPainter(
                      boxes: [
                        for (final mark in data.marks)
                          for (final box in mark.boxes)
                            (
                              scaled(box),
                              VerdictPresentation.colorOf(context, mark.level),
                            ),
                      ],
                      stroke: compact ? 2 : 2.5,
                    ),
                  ),
                ),
                if (onTapMark case final onTap?)
                  for (final mark in data.marks)
                    for (final box in mark.boxes)
                      Positioned.fromRect(
                        rect: scaled(box),
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => onTap(mark),
                          child: const SizedBox.expand(),
                        ),
                      ),
                for (final mark in data.marks)
                  () {
                    final first = scaled(mark.boxes.first);
                    final maxLeft = size.width - badge;
                    final maxTop = size.height - badge;
                    return Positioned(
                      left: (first.left - badge * 0.6)
                          .clamp(0, maxLeft < 0 ? 0 : maxLeft)
                          .toDouble(),
                      top: (first.top - badge * 0.6)
                          .clamp(0, maxTop < 0 ? 0 : maxTop)
                          .toDouble(),
                      child: _MarkBadge(
                        mark: mark,
                        size: badge,
                        onTap: onTapMark == null
                            ? null
                            : () => onTapMark!(mark),
                      ),
                    );
                  }(),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Rond numéroté d'une marque.
class _MarkBadge extends StatelessWidget {
  const new({required this.mark, required this.size, this.onTap});

  final CaptureMark mark;
  final double size;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final color = VerdictPresentation.colorOf(context, mark.level);
    final badge = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 2),
        boxShadow: const [BoxShadow(color: Color(0x40000000), blurRadius: 3)],
      ),
      child: Text(
        '${mark.number}',
        textScaler: TextScaler.noScaling,
        style: TextStyle(
          color: PictoBadge.onColor(color),
          fontSize: size * 0.5,
          fontWeight: FontWeight.w800,
          height: 1,
        ),
      ),
    );
    return Semantics(
      button: onTap != null,
      label: l10n.captureMarkSemantics(mark.number, mark.labels.join(', ')),
      excludeSemantics: true,
      child: onTap == null
          ? badge
          : GestureDetector(onTap: onTap, child: badge),
    );
  }
}

class _MarksPainter extends CustomPainter {
  new({required this.boxes, required this.stroke});

  final List<(Rect, Color)> boxes;
  final double stroke;

  @override
  void paint(Canvas canvas, Size size) {
    for (final (rect, color) in boxes) {
      final rounded = RRect.fromRectAndRadius(rect, const Radius.circular(4));
      canvas
        ..drawRRect(rounded, Paint()..color = color.withValues(alpha: 0.16))
        ..drawRRect(
          rounded,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = stroke
            ..color = color,
        );
    }
  }

  @override
  bool shouldRepaint(_MarksPainter old) =>
      old.boxes != boxes || old.stroke != stroke;
}

/// Légende : chaque numéro et ce qu'il signale.
class CaptureMarkLegend extends StatelessWidget {
  const new({required this.marks, super.key});

  final List<CaptureMark> marks;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = SafeLinkColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final mark in marks)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ExcludeSemantics(child: _MarkBadge(mark: mark, size: 28)),
                const SizedBox(width: 12),
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(text: mark.labels.join(' · ')),
                        if (mark.doubtful)
                          TextSpan(
                            text: ' (${l10n.captureMarkDoubtful})',
                            style: TextStyle(color: colors.textSecondary),
                          ),
                      ],
                    ),
                    style: theme.textTheme.bodyLarge,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Carte « Sur la capture » en tête du résultat : l'image annotée, la
/// légende, « Agrandir » et « Corriger le texte lu », et le QR code de
/// l'image s'il y en a un.
class CaptureResultCard extends ConsumerWidget {
  const new({required this.request, required this.outcome, super.key});

  /// Demande vérifiée, avec sa capture.
  final AnalysisRequest request;

  /// Résultat du texte lu.
  final MessageOutcome outcome;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final capture = request.capture;
    if (capture == null) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = SafeLinkColors.of(context);
    final data = annotateCapture(capture, request.text, outcome, l10n);
    final payload = capture.qr == null ? null : QrPayload.of(capture.qr!);
    void showMark(CaptureMark mark) => _showMark(context, mark);
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: SoftCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Text(
                l10n.captureMarksTitle,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              data.marks.isEmpty
                  ? l10n.captureMarksNone
                  : l10n.captureMarksIntro,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.textSecondary,
              ),
            ),
            const SizedBox(height: 12),
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 520),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: AnnotatedCapture(data: data, onTapMark: showMark),
                ),
              ),
            ),
            CaptureMarkLegend(marks: data.marks),
            if (capture.isDoubtful) ...[
              const SizedBox(height: 12),
              Text(
                l10n.captureDoubtful,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.warning,
                ),
              ),
            ],
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  icon: const Icon(SafeIcons.openInFull),
                  label: Text(l10n.captureZoom),
                  onPressed: () => _zoom(context, data),
                ),
                OutlinedButton.icon(
                  icon: const Icon(SafeIcons.spellcheck),
                  label: Text(l10n.captureFix),
                  onPressed: () => _fix(context, ref),
                ),
              ],
            ),
            if (payload case final QrToCheck check) ...[
              const SizedBox(height: 16),
              Row(
                children: [
                  PictoBadge(
                    icon: SafeIcons.qrCode,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.captureQrTitle,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        OutlinedButton(
                          onPressed: () => checkReadText(
                            context,
                            check.text,
                            ShareOrigin.qr,
                          ),
                          child: Text(l10n.captureQrCheck),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ] else if (payload is QrWifi) ...[
              const SizedBox(height: 16),
              Text(l10n.captureQrWifi, style: theme.textTheme.bodyLarge),
            ],
          ],
        ),
      ),
    );
  }

  void _showMark(BuildContext context, CaptureMark mark) {
    final l10n = AppLocalizations.of(context);
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              CaptureMarkLegend(marks: [mark]),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(l10n.captureZoomClose),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _zoom(BuildContext context, AnnotatedCaptureData data) {
    final l10n = AppLocalizations.of(context);
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (context) => Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(
            backgroundColor: Colors.black,
            foregroundColor: Colors.white,
            title: Text(l10n.captureMarksTitle),
            leading: IconButton(
              tooltip: l10n.captureZoomClose,
              icon: const Icon(SafeIcons.close),
              onPressed: () => Navigator.of(context).pop(),
            ),
          ),
          body: SafeArea(
            child: InteractiveViewer(
              maxScale: 6,
              child: Center(
                child: AnnotatedCapture(
                  data: data,
                  onTapMark: (mark) => _showMark(context, mark),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _fix(BuildContext context, WidgetRef ref) async {
    final text = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => _FixSheet(initial: request.text),
    );
    if (text == null || text.trim().isEmpty || !context.mounted) return;
    if (text.trim() == request.text.trim()) return;
    // La vérification corrigée remplace celle de l'historique.
    final recorded = ref.read(historyRecordProvider(request)).value;
    context.go(
      AppRoutes.analysis,
      extra: AnalysisRequest(
        AnalysisKind.message,
        text,
        capture: request.capture,
        historyId: recorded?.id,
      ),
    );
  }
}

/// Feuille « Texte lu sur la capture » : le texte corrigeable, puis
/// « Vérifier ce texte ».
class _FixSheet extends StatefulWidget {
  const new({required this.initial});

  final String initial;

  @override
  State<_FixSheet> createState() => _FixSheetState();
}

class _FixSheetState extends State<_FixSheet> {
  late final _text = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        0,
        16,
        16 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(
              l10n.captureFixTitle,
              style: theme.textTheme.titleLarge,
            ),
          ),
          const SizedBox(height: 4),
          Text(l10n.captureTextHint, style: theme.textTheme.bodyMedium),
          const SizedBox(height: 12),
          Flexible(
            child: TextField(
              controller: _text,
              minLines: 4,
              maxLines: 12,
              keyboardType: TextInputType.multiline,
              decoration: InputDecoration(labelText: l10n.captureTextTitle),
            ),
          ),
          const SizedBox(height: 12),
          ListenableBuilder(
            listenable: _text,
            builder: (context, _) => FilledButton.icon(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
              ),
              icon: const Icon(SafeIcons.shield),
              label: Text(l10n.captureAnalyze),
              onPressed: _text.text.trim().isEmpty
                  ? null
                  : () => Navigator.of(context).pop(_text.text),
            ),
          ),
        ],
      ),
    );
  }
}
