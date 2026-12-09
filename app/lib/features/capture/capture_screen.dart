import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/app/routes.dart';
import 'package:safelink/core/icons/safe_icons.dart';
import 'package:safelink/core/illustrations/illustration.dart';
import 'package:safelink/core/theme/safelink_colors.dart';
import 'package:safelink/core/widgets/surfaces.dart';
import 'package:safelink/features/analysis/analysis_screen.dart';
import 'package:safelink/features/analysis/analysis_service.dart';
import 'package:safelink/features/capture/capture_reader.dart';
import 'package:safelink/features/results/reason_tiles.dart';
import 'package:safelink/features/scanner/qr_payload.dart';
import 'package:safelink/features/share/shared_content.dart';
import 'package:safelink/l10n/generated/app_localizations.dart';

/// Vérification d'une capture d'écran : sans image, l'écran explique et
/// ouvre le sélecteur de photos du système ; avec une image (choisie ou
/// partagée), il en lit le texte sur le téléphone et le fait vérifier
/// directement comme un message : le résultat montre la capture annotée
/// (« Corriger le texte lu » reste possible). Une image sans texte mais
/// avec un QR code montre le QR code, à vérifier à part.
class CaptureScreen extends ConsumerStatefulWidget {
  const new({this.request, super.key});

  /// Image partagée vers SafeLink ; nulle depuis l'accueil.
  final CaptureRequest? request;

  @override
  ConsumerState<CaptureScreen> createState() => _CaptureScreenState();
}

class _CaptureScreenState extends ConsumerState<CaptureScreen> {
  late CaptureRequest? _request = widget.request;

  /// Image déjà envoyée à la vérification (une seule fois).
  CaptureRequest? _opened;

  /// Vrai si l'image lue a du texte à vérifier directement.
  static bool _checkable(CaptureOutcome value) =>
      value.reading is CaptureRead &&
      value.text.trim().isNotEmpty &&
      value.image != null;

  /// Vérifie directement le texte lu ; le résultat montre la capture
  /// annotée.
  void _openResult(CaptureRequest request, CaptureOutcome value) {
    if (_opened == request || !_checkable(value)) return;
    _opened = request;
    context.go(
      AppRoutes.analysis,
      extra: AnalysisRequest(
        AnalysisKind.message,
        value.text,
        capture: CaptureAttachment(
          image: value.image!,
          layout: value.layout,
          qr: value.qr,
          confidence: value.confidence,
        ),
      ),
    );
  }

  @override
  void didUpdateWidget(CaptureScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Une nouvelle image partagée pendant que l'écran est ouvert.
    if (widget.request != oldWidget.request && widget.request != null) {
      _request = widget.request;
    }
  }

  Future<void> _pick() async {
    final uri = await ref.read(capturePlatformProvider).pick();
    if (!mounted || uri == null) return;
    setState(() => _request = CaptureRequest(uri));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final request = _request;
    if (request != null) {
      ref.listen(captureCheckProvider(request), (_, next) {
        if (next case AsyncData(:final value)) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _openResult(request, value);
          });
        }
      });
    }
    Widget pickAnother() => FilledButton.icon(
      icon: const Icon(SafeIcons.photoLibrary),
      label: Text(l10n.capturePickAnother),
      onPressed: _pick,
    );
    return Scaffold(
      appBar: AppBar(title: Text(l10n.captureTitle)),
      body: SafeArea(
        child: request == null
            ? _CaptureIntro(onPick: _pick)
            : switch (ref.watch(captureCheckProvider(request))) {
                AsyncData(:final value) => switch (value.reading) {
                  CaptureTooLarge() => _CaptureMessage(
                    icon: SafeIcons.photoSize,
                    title: l10n.captureTooLargeTitle,
                    body: l10n.captureTooLargeBody,
                    action: pickAnother(),
                  ),
                  CaptureUnreadable() => _CaptureMessage(
                    icon: SafeIcons.brokenImage,
                    title: l10n.captureUnreadableTitle,
                    body: l10n.captureUnreadableBody,
                    action: pickAnother(),
                  ),
                  CaptureRead()
                      when value.text.trim().isEmpty && value.qr == null =>
                    _CaptureMessage(
                      icon: SafeIcons.textFields,
                      title: l10n.captureNoTextTitle,
                      body: l10n.captureNoTextBody,
                      action: pickAnother(),
                    ),
                  // Texte lu : la vérification s'ouvre (voir _openResult).
                  CaptureRead() when _checkable(value) =>
                    const _CaptureRunning(),
                  final CaptureRead read => CaptureTextView(
                    key: ValueKey(request),
                    outcome: value,
                    lowConfidence: read.confidence < lowConfidence,
                    onPickAnother: _pick,
                  ),
                },
                AsyncError() => _CaptureMessage(
                  icon: SafeIcons.error,
                  title: l10n.analysisErrorTitle,
                  body: l10n.analysisErrorBody,
                  action: FilledButton.icon(
                    icon: const Icon(SafeIcons.refresh),
                    label: Text(l10n.analysisRetry),
                    onPressed: () =>
                        ref.invalidate(captureCheckProvider(request)),
                  ),
                ),
                _ => const _CaptureRunning(),
              },
      ),
    );
  }

  /// Confiance de Tesseract en dessous de laquelle on invite à relire.
  static const lowConfidence = 60;
}

/// Ouvre la vérification d'un texte lu dans une image (texte de la capture
/// ou contenu d'un QR code), comme un partage : un lien seul est analysé
/// comme un lien, un texte comme un message, plusieurs liens laissent
/// choisir.
void checkReadText(BuildContext context, String text, ShareOrigin origin) {
  final router = GoRouter.of(context);
  switch (planShare(SharedText(text, origin: origin))) {
    case AnalyzeShared(:final request):
      router.go(AppRoutes.analysis, extra: request);
    case final plan:
      router.go(AppRoutes.share, extra: plan);
  }
}

/// Texte lu, corrigeable, avant toute vérification ; QR code trouvé à part.
class CaptureTextView extends StatefulWidget {
  const new({
    required this.outcome,
    this.lowConfidence = false,
    this.onPickAnother,
    super.key,
  });

  final CaptureOutcome outcome;

  /// Lecture peu sûre : inviter à relire.
  final bool lowConfidence;

  /// Ouvre le sélecteur pour lire une autre image.
  final VoidCallback? onPickAnother;

  @override
  State<CaptureTextView> createState() => _CaptureTextViewState();
}

class _CaptureTextViewState extends State<CaptureTextView> {
  late final _text = TextEditingController(text: widget.outcome.text);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = SafeLinkColors.of(context);
    final image = widget.outcome.image;
    final qr = widget.outcome.qr;
    final payload = qr == null ? null : QrPayload.of(qr);
    final hasText = widget.outcome.text.trim().isNotEmpty;
    // Tout est construit d'emblée, et « Vérifier ce texte » reste en bas de
    // l'écran : le champ de texte capte les gestes de défilement.
    final content = SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (image != null)
            Center(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 220),
                  child: Semantics(
                    image: true,
                    label: l10n.captureImageSemantics,
                    child: Image.memory(
                      image,
                      fit: BoxFit.contain,
                      gaplessPlayback: true,
                      errorBuilder: (_, _, _) => const SizedBox.shrink(),
                    ),
                  ),
                ),
              ),
            ),
          if (payload case final QrToCheck check) ...[
            const SizedBox(height: 16),
            SoftCard(
              child: Row(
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
            ),
          ] else if (payload is QrWifi) ...[
            const SizedBox(height: 16),
            SoftCard(
              child: Row(
                children: [
                  PictoBadge(icon: SafeIcons.wifi, color: colors.textSecondary),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      l10n.captureQrWifi,
                      style: theme.textTheme.bodyLarge,
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (hasText) ...[
            const SizedBox(height: 16),
            Semantics(
              header: true,
              child: Text(
                l10n.captureTextTitle,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              widget.lowConfidence
                  ? l10n.captureLowConfidence
                  : l10n.captureTextHint,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: widget.lowConfidence
                    ? colors.warning
                    : colors.textSecondary,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _text,
              minLines: 4,
              maxLines: 10,
              keyboardType: TextInputType.multiline,
              decoration: InputDecoration(labelText: l10n.captureTextTitle),
            ),
          ],
          if (widget.onPickAnother case final pick?) ...[
            const SizedBox(height: 12),
            Center(
              child: TextButton.icon(
                icon: const Icon(SafeIcons.photoLibrary),
                label: Text(l10n.capturePickAnother),
                onPressed: pick,
              ),
            ),
          ],
        ],
      ),
    );
    if (!hasText) return content;
    return Column(
      children: [
        Expanded(child: content),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: ListenableBuilder(
            listenable: _text,
            builder: (context, _) => FilledButton.icon(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
              ),
              icon: const Icon(SafeIcons.shield),
              label: Text(l10n.captureAnalyze),
              onPressed: _text.text.trim().isEmpty
                  ? null
                  : () =>
                        checkReadText(context, _text.text, ShareOrigin.capture),
            ),
          ),
        ),
      ],
    );
  }
}

/// Explication et bouton du sélecteur de photos.
class _CaptureIntro extends StatelessWidget {
  const new({required this.onPick});

  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = SafeLinkColors.of(context);
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        LayoutBuilder(
          builder: (context, constraints) => Center(
            child: Illustration(
              Illustrations.unknown,
              width: constraints.maxWidth.clamp(0, 260).toDouble(),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Semantics(
          header: true,
          child: Text(
            l10n.homeCaptureTitle,
            textAlign: TextAlign.center,
            style: theme.textTheme.titleLarge,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          l10n.captureIntroBody,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyLarge,
        ),
        const SizedBox(height: 24),
        Center(
          child: FilledButton.icon(
            icon: const Icon(SafeIcons.photoLibrary),
            label: Text(l10n.capturePickButton),
            onPressed: onPick,
          ),
        ),
        const SizedBox(height: 24),
        Text(
          l10n.captureIntroShare,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: colors.textSecondary,
          ),
        ),
      ],
    );
  }
}

/// Lecture en cours.
class _CaptureRunning extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const ExcludeSemantics(child: Scanner(online: false)),
          const SizedBox(height: 20),
          Semantics(
            liveRegion: true,
            child: Text(
              l10n.captureRunning,
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
        ],
      ),
    );
  }
}

/// Message plein écran : image refusée ou erreur.
class _CaptureMessage extends StatelessWidget {
  const new({
    required this.icon,
    required this.title,
    required this.body,
    required this.action,
  });

  final IconData icon;
  final String title;
  final String body;
  final Widget action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        ExcludeSemantics(
          child: Icon(icon, size: 48, color: theme.colorScheme.primary),
        ),
        const SizedBox(height: 16),
        Semantics(
          header: true,
          child: Text(
            title,
            textAlign: TextAlign.center,
            style: theme.textTheme.titleLarge,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          body,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium,
        ),
        const SizedBox(height: 24),
        Center(child: action),
      ],
    );
  }
}
