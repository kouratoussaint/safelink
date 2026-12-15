import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/app/routes.dart';
import 'package:safelink/core/icons/safe_icons.dart';
import 'package:safelink/core/platform/iphone_store.dart';
import 'package:safelink/core/settings/expert_mode_controller.dart';
import 'package:safelink/core/theme/brand_palette.dart';
import 'package:safelink/core/theme/safelink_colors.dart';
import 'package:safelink/core/widgets/surfaces.dart';
import 'package:safelink/features/analysis/analysis_service.dart';
import 'package:safelink/features/document/document_check.dart';
import 'package:safelink/features/results/reason_tiles.dart';
import 'package:safelink/features/results/result_views.dart';
import 'package:safelink/features/results/result_widgets.dart';
import 'package:safelink/features/results/verdict_hero.dart';
import 'package:safelink/features/results/verdict_presentation.dart';
import 'package:safelink/l10n/generated/app_localizations.dart';
import 'package:safelink_engine/safelink_engine.dart';

/// Vérification d'un document reçu : sans fichier, l'écran explique et
/// ouvre le sélecteur du système ; avec un fichier (choisi ou partagé), il
/// le lit sans l'ouvrir. S'il contient du texte ou des liens, ils sont
/// vérifiés comme un message, avec le verdict du fichier ; sinon, seul le
/// fichier est jugé, ici.
class DocumentScreen extends ConsumerStatefulWidget {
  const new({this.request, super.key});

  /// Document partagé vers SafeLink ; nul depuis l'accueil.
  final DocumentRequest? request;

  @override
  ConsumerState<DocumentScreen> createState() => _DocumentScreenState();
}

class _DocumentScreenState extends ConsumerState<DocumentScreen> {
  late DocumentRequest? _request = widget.request;

  /// Demande dont le texte a déjà été envoyé à la vérification.
  DocumentRequest? _sent;

  @override
  void didUpdateWidget(DocumentScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.request != oldWidget.request && widget.request != null) {
      _request = widget.request;
    }
  }

  Future<void> _pick() async {
    final uri = await ref.read(documentPlatformProvider).pick();
    if (!mounted || uri == null) return;
    setState(() => _request = DocumentRequest(uri));
  }

  /// Le texte du document est vérifié comme un message, sur l'écran du
  /// résultat, avec l'examen du fichier.
  void _checkText(DocumentRequest request, DocumentAnalysisResult result) {
    if (_sent == request) return;
    _sent = request;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.go(
        AppRoutes.analysis,
        extra: AnalysisRequest(
          AnalysisKind.message,
          result.textToCheck,
          document: DocumentAttachment(result),
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final request = _request;
    Widget message(IconData icon, String title, String body) =>
        _DocumentMessage(
          icon: icon,
          title: title,
          body: body,
          action: FilledButton.icon(
            icon: const Icon(SafeIcons.folderOpen),
            label: Text(l10n.documentPickAnother),
            onPressed: _pick,
          ),
        );
    return Scaffold(
      appBar: AppBar(title: Text(l10n.documentTitle)),
      body: SafeArea(
        child: request == null
            ? _DocumentIntro(onPick: _pick)
            : switch (ref.watch(documentCheckProvider(request))) {
                AsyncData(value: DocumentTooLarge()) => message(
                  SafeIcons.sdCardAlert,
                  l10n.documentTooLargeTitle,
                  l10n.documentTooLargeBody,
                ),
                AsyncData(value: DocumentUnreadable()) => message(
                  SafeIcons.brokenImage,
                  l10n.documentUnreadableTitle,
                  l10n.documentUnreadableBody,
                ),
                AsyncData(value: DocumentChecked(:final result))
                    when result.textToCheck.trim().isNotEmpty =>
                  () {
                    _checkText(request, result);
                    return const _DocumentRunning();
                  }(),
                AsyncData(value: DocumentChecked(:final result)) =>
                  DocumentFileResultView(result: result, onPickAnother: _pick),
                AsyncError() => _DocumentMessage(
                  icon: SafeIcons.error,
                  title: l10n.analysisErrorTitle,
                  body: l10n.analysisErrorBody,
                  action: FilledButton.icon(
                    icon: const Icon(SafeIcons.refresh),
                    label: Text(l10n.analysisRetry),
                    onPressed: () =>
                        ref.invalidate(documentCheckProvider(request)),
                  ),
                ),
                _ => const _DocumentRunning(),
              },
      ),
    );
  }
}

class _DocumentIntro extends StatelessWidget {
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
        const Center(
          child: PictoBadge(
            icon: SafeIcons.description,
            color: BrandPalette.accentBlue,
            size: 96,
          ),
        ),
        const SizedBox(height: 16),
        Semantics(
          header: true,
          child: Text(
            l10n.homeDocumentTitle,
            textAlign: TextAlign.center,
            style: theme.textTheme.titleLarge,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          l10n.documentIntroBody,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyLarge,
        ),
        const SizedBox(height: 8),
        Text(
          l10n.documentIntroTypes,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: colors.textSecondary,
          ),
        ),
        const SizedBox(height: 24),
        FilledButton.icon(
          icon: const Icon(SafeIcons.folderOpen),
          label: Text(l10n.documentPickButton),
          onPressed: onPick,
        ),
        const SizedBox(height: 16),
        Text(
          l10n.documentIntroShare,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: colors.textSecondary,
          ),
        ),
      ],
    );
  }
}

class _DocumentRunning extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Center(
      child: Semantics(
        liveRegion: true,
        label: l10n.documentRunning,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 16),
            ExcludeSemantics(child: Text(l10n.documentRunning)),
          ],
        ),
      ),
    );
  }
}

class _DocumentMessage extends StatelessWidget {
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
        Icon(icon, size: 56, color: theme.colorScheme.primary),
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
        Text(body, textAlign: TextAlign.center),
        const SizedBox(height: 24),
        action,
      ],
    );
  }
}

/// Résultat d'un document sans texte à vérifier (programme, PDF scanné,
/// image, archive) : seul le fichier est jugé.
class DocumentFileResultView extends ConsumerWidget {
  const new({required this.result, this.onPickAnother, super.key});

  final DocumentAnalysisResult result;

  /// Ouvre le sélecteur pour un autre document.
  final VoidCallback? onPickAnother;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final expert = ref.watch(expertModeProvider);
    final presentation = VerdictPresentation.forDocument(result, l10n);
    final limits = ResultSection(
      title: l10n.sectionNotChecked,
      children: [
        BulletList(
          icon: SafeIcons.info,
          items: [for (final l in result.limitations) l.description],
        ),
      ],
    );
    return ResultList(
      children: [
        VerdictHero(
          presentation: presentation,
          expert: expert,
          speech: verdictSpeech(
            l10n,
            presentation,
            signals: result.signals,
            actions: result.recommendedActions,
            about: result.facts.fileName,
          ),
        ),
        DocumentFileCard(result: result, showSignals: false),
        SectionBlock(
          title: l10n.sectionWhy,
          children: [
            ReasonList(
              signals: result.signals,
              expert: expert,
              emptyText: l10n.documentFileOk,
            ),
          ],
        ),
        SectionBlock(
          title: l10n.sectionWhatToDo,
          children: [
            ActionGrid(actions: result.recommendedActions, expert: expert),
          ],
        ),
        if (expert) limits else MoreSection(children: [limits]),
        if (onPickAnother case final pick?)
          Center(
            child: OutlinedButton.icon(
              icon: const Icon(SafeIcons.folderOpen),
              label: Text(l10n.documentPickAnother),
              onPressed: pick,
            ),
          ),
      ],
    );
  }
}

/// Carte du fichier : nom, type réel, pages et taille ; avec
/// [showSignals], les éléments dangereux relevés dans le fichier (sur
/// l'écran du résultat d'un texte lu dans un document).
class DocumentFileCard extends ConsumerWidget {
  const new({required this.result, this.showSignals = true, super.key});

  final DocumentAnalysisResult result;
  final bool showSignals;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = SafeLinkColors.of(context);
    final expert = ref.watch(expertModeProvider);
    final facts = result.facts;
    final level = result.level == RiskLevel.notAnalyzable
        ? RiskLevel.uncertain
        : result.level;
    final color = VerdictPresentation.colorOf(context, level);
    final name = facts.fileName ?? l10n.documentUnnamed;
    final details = [
      documentKindLabel(facts.kind, l10n),
      if (facts.pageCount case final pages? when pages > 0)
        l10n.documentPages(pages),
      documentSize(facts.sizeBytes, l10n),
    ].join(' · ');
    final card = SoftCard(
      child: Semantics(
        container: true,
        label: [
          l10n.documentCardTitle,
          name,
          details,
          l10n.documentNeverOpened,
        ].join('. '),
        child: ExcludeSemantics(
          child: Row(
            children: [
              PictoBadge(icon: documentKindIcon(facts.kind), color: color),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(details, style: theme.textTheme.bodyMedium),
                    const SizedBox(height: 4),
                    Text(
                      l10n.documentNeverOpened,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (!showSignals) return card;
    return SectionBlock(
      title: l10n.documentCardTitle,
      children: [
        card,
        const SizedBox(height: 10),
        ReasonList(
          signals: result.signals,
          expert: expert,
          emptyText: l10n.documentFileOk,
        ),
      ],
    );
  }
}

/// Nom du type d'un document.
String documentKindLabel(DocumentKind kind, AppLocalizations l10n) =>
    switch (kind) {
      DocumentKind.pdf => l10n.documentKindPdf,
      DocumentKind.word => l10n.documentKindWord,
      DocumentKind.excel => l10n.documentKindExcel,
      DocumentKind.powerPoint => l10n.documentKindPowerPoint,
      DocumentKind.openDocument => l10n.documentKindOpenDocument,
      DocumentKind.oldOffice => l10n.documentKindOldOffice,
      DocumentKind.rtf => l10n.documentKindRtf,
      DocumentKind.html => l10n.documentKindHtml,
      DocumentKind.text => l10n.documentKindText,
      DocumentKind.archive => l10n.documentKindArchive,
      DocumentKind.androidApp => l10n.documentKindAndroidApp,
      DocumentKind.windowsProgram => l10n.documentKindWindowsProgram,
      DocumentKind.script => l10n.documentKindScript,
      DocumentKind.image => l10n.documentKindImage,
      DocumentKind.unknown => l10n.documentKindUnknown,
    };

/// Pictogramme du type d'un document.
IconData documentKindIcon(DocumentKind kind) => switch (kind) {
  DocumentKind.pdf ||
  DocumentKind.word ||
  DocumentKind.openDocument ||
  DocumentKind.oldOffice ||
  DocumentKind.rtf ||
  DocumentKind.text => SafeIcons.description,
  DocumentKind.excel => SafeIcons.list,
  DocumentKind.powerPoint => SafeIcons.layers,
  DocumentKind.html => SafeIcons.web,
  DocumentKind.archive => SafeIcons.folderOpen,
  DocumentKind.androidApp => iphoneApp ? SafeIcons.apps : SafeIcons.android,
  DocumentKind.windowsProgram || DocumentKind.script => SafeIcons.code,
  DocumentKind.image => SafeIcons.photoLibrary,
  DocumentKind.unknown => SafeIcons.file,
};

/// Taille lisible : « 850 Ko », « 2,4 Mo ».
String documentSize(int bytes, AppLocalizations l10n) => bytes < 1024 * 1024
    ? l10n.documentSizeKb(((bytes + 1023) ~/ 1024).toString())
    : l10n.documentSizeMb(
        (bytes / (1024 * 1024)).toStringAsFixed(1).replaceAll('.', ','),
      );
