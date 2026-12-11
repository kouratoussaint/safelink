import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/app/routes.dart';
import 'package:safelink/core/icons/duo_icon.dart';
import 'package:safelink/core/icons/safe_icons.dart';
import 'package:safelink/core/illustrations/illustration.dart';
import 'package:safelink/core/motion/appear.dart';
import 'package:safelink/core/platform/platform_features.dart';
import 'package:safelink/core/theme/app_theme.dart';
import 'package:safelink/core/theme/brand_palette.dart';
import 'package:safelink/core/theme/safelink_colors.dart';
import 'package:safelink/core/widgets/brand.dart';
import 'package:safelink/core/widgets/surfaces.dart';
import 'package:safelink/core/widgets/top_toast.dart';
import 'package:safelink/features/analysis/analysis_service.dart';
import 'package:safelink/features/community/remote_content.dart';
import 'package:safelink/features/history/monthly_stats_card.dart';
import 'package:safelink/features/home/copied_hint.dart';
import 'package:safelink/features/results/reason_tiles.dart';
import 'package:safelink/features/share/shared_content.dart';
import 'package:safelink/features/tips/scam_alerts.dart';
import 'package:safelink/features/update/update_screen.dart';
import 'package:safelink/l10n/generated/app_localizations.dart';
import 'package:safelink_engine/safelink_engine.dart';

/// Accueil : un seul champ pour un lien ou un message, coller, vérifier.
///
/// SafeLink décide seul : un lien seul est analysé comme lien, tout le
/// reste comme message, liens compris ([requestForInput]). Le résultat
/// s'obtient en deux actions (coller, vérifier). Le presse-papiers n'est lu
/// que lorsque l'utilisateur appuie sur « Coller » ou sur « Vérifier le lien
/// copié » ; le bandeau qui le propose ne regarde que sa description
/// ([copiedHintProvider]).
class HomeScreen extends ConsumerStatefulWidget {
  const new({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen>
    with WidgetsBindingObserver {
  static final _parser = UrlParser();

  final _controller = TextEditingController();
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _controller.addListener(_changed);
    WidgetsBinding.instance.addObserver(this);
    _refreshCopied();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Retour dans SafeLink : un lien a peut-être été copié ailleurs.
    if (state == AppLifecycleState.resumed) _refreshCopied();
  }

  void _refreshCopied() {
    if (!ref.read(platformFeaturesProvider).systemShortcuts) return;
    unawaited(ref.read(copiedHintProvider.notifier).refresh());
  }

  /// « Vérifier le lien copié » : lit le texte copié, puis l'analyse.
  Future<void> _verifyCopied() async {
    final hint = ref.read(copiedHintProvider.notifier);
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    await hint.handle();
    if (!mounted) return;
    final text = data?.text;
    if (text == null || text.trim().isEmpty) {
      Toaster.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context).homeClipboardEmpty),
          ),
        );
      return;
    }
    _focus.unfocus();
    unawaited(
      context.push(
        AppRoutes.analysis,
        extra: requestForInput(text, parser: _parser),
      ),
    );
  }

  void _changed() => setState(() {});

  bool get _canAnalyze => _controller.text.trim().isNotEmpty;

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (!mounted) return;
    final text = data?.text;
    if (text == null || text.trim().isEmpty) {
      Toaster.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context).homeClipboardEmpty),
          ),
        );
      return;
    }
    _controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  void _analyze() {
    if (!_canAnalyze) return;
    _focus.unfocus();
    unawaited(
      context.push(
        AppRoutes.analysis,
        extra: requestForInput(_controller.text, parser: _parser),
      ),
    );
  }

  /// Adresse effectivement analysée quand le texte est un lien seul dont le
  /// schéma est ajouté d'office.
  String? _schemePreview() {
    if (_controller.text.trim().isEmpty) return null;
    final request = requestForInput(_controller.text, parser: _parser);
    if (request.kind != AnalysisKind.link) return null;
    final parsed = _parser.parse(request.text);
    if (parsed is! ParsedUrl || parsed.hasExplicitScheme) return null;
    return UrlMasking.truncate(UrlMasking.maskedHref(parsed), 120);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = SafeLinkColors.of(context);
    final preview = _schemePreview();
    final field = TextField(
      controller: _controller,
      focusNode: _focus,
      keyboardType: TextInputType.multiline,
      textInputAction: TextInputAction.newline,
      // Un lien collé ne doit pas être « corrigé » par le clavier.
      autocorrect: false,
      enableSuggestions: false,
      minLines: 3,
      maxLines: 10,
      decoration: InputDecoration(
        labelText: l10n.homeFieldLabel,
        hintText: l10n.homeFieldHint,
        alignLabelWithHint: true,
        suffixIcon: _controller.text.isEmpty
            ? null
            : IconButton(
                icon: const Icon(SafeIcons.close),
                tooltip: l10n.homeClear,
                onPressed: _controller.clear,
              ),
      ),
    );
    final dark = theme.brightness == Brightness.dark;
    final paste = OutlinedButton.icon(
      style: OutlinedButton.styleFrom(minimumSize: const Size(0, 56)),
      icon: DuoIcon(
        SafeIcons.paste,
        size: 20,
        color: theme.colorScheme.onSurface,
        accent: BrandPalette.accentBlue.withValues(alpha: 0.35),
      ),
      label: Text(l10n.homePaste),
      onPressed: _paste,
    );
    // Bouton principal bleu nuit (turquoise en thème sombre), bouclier
    // turquoise.
    final analyze = FilledButton.icon(
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 56),
        backgroundColor: dark ? BrandPalette.turquoise : BrandPalette.navy,
        foregroundColor: dark ? BrandPalette.navy : BrandPalette.white,
        textStyle: theme.textTheme.titleMedium?.copyWith(
          fontFamily: AppTheme.headingFont,
          fontWeight: FontWeight.w800,
          fontSize: 17,
        ),
      ),
      icon: DuoIcon(
        SafeIcons.verifiedUser,
        color: dark ? BrandPalette.navy : BrandPalette.white,
        accent: dark ? BrandPalette.navy : BrandPalette.turquoise,
      ),
      label: Text(l10n.homeAnalyze),
      onPressed: _canAnalyze ? _analyze : null,
    );
    final features = ref.watch(platformFeaturesProvider);
    Widget quick(
      IconData icon,
      Color tint,
      String title,
      String subtitle,
      VoidCallback onTap,
    ) => TileButton(
      leading: PictoBadge(icon: icon, color: tint, size: 46),
      title: title,
      subtitle: subtitle,
      onTap: onTap,
    );
    return Scaffold(
      appBar: AppBar(
        title: const SafeLinkWordmark(),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: IconButton.outlined(
              style: IconButton.styleFrom(
                backgroundColor: theme.colorScheme.surface,
                foregroundColor: theme.colorScheme.onSurface,
                side: BorderSide(color: colors.divider),
                minimumSize: const Size.square(46),
                shape: const RoundedRectangleBorder(
                  borderRadius: BorderRadius.all(Radius.circular(10)),
                ),
              ),
              icon: DuoIcon(
                SafeIcons.help,
                color: theme.colorScheme.onSurface,
                accent: BrandPalette.turquoise.withValues(alpha: 0.4),
              ),
              tooltip: l10n.homeHelpTooltip,
              onPressed: () => context.go(AppRoutes.help),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          children: [
            const RemoteBanners(),
            if (ref.watch(copiedHintProvider) case final copied?)
              CopiedBanner(
                clip: copied,
                onVerify: _verifyCopied,
                onDismiss: () =>
                    unawaited(ref.read(copiedHintProvider.notifier).handle()),
              ),
            Appear(
              child: Column(
                children: [
                  LayoutBuilder(
                    builder: (context, constraints) => Illustration(
                      Illustrations.hero,
                      width: constraints.maxWidth.clamp(0, 300).toDouble(),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Semantics(
                    header: true,
                    child: Text(
                      l10n.tagline,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.headlineMedium?.copyWith(
                        fontSize: 27,
                        height: 1.15,
                        letterSpacing: -0.5,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    l10n.homeSubtitle,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: colors.textSecondary,
                      height: 1.45,
                    ),
                  ),
                  const HomeStatsLine(),
                  const UpdateBanner(),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Appear(
              index: 1,
              child: SoftCard(
                radius: 16,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    field,
                    if (preview != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        l10n.homeSchemePreview(preview),
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: colors.textSecondary,
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    // Côte à côte quand la place le permet (texte grossi
                    // compris), sinon l'un sous l'autre.
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final scale = MediaQuery.textScalerOf(context).scale(1);
                        final verify = AnimatedScale(
                          scale: _canAnalyze ? 1 : 0.98,
                          duration: const Duration(milliseconds: 200),
                          child: analyze,
                        );
                        if (constraints.maxWidth < 300 * scale) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              paste,
                              const SizedBox(height: 10),
                              verify,
                            ],
                          );
                        }
                        return Row(
                          children: [
                            Expanded(flex: 10, child: paste),
                            const SizedBox(width: 10),
                            Expanded(flex: 14, child: verify),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 12),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ExcludeSemantics(
                          child: Icon(
                            SafeIcons.phone,
                            size: 18,
                            color: colors.textSecondary,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            l10n.homeLocalNote,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colors.textSecondary,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
            Appear(
              index: 2,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SectionTitle(l10n.homeQuickTitle),
                  // Fonction phare : en tête, sur toute la largeur.
                  if (features.installedApps) ...[
                    const _AppsFeatureCard(),
                    const SizedBox(height: 10),
                  ],
                  TileGrid(
                    children: [
                      if (features.cameraScanner)
                        quick(
                          SafeIcons.qrCode,
                          BrandPalette.accentBlue,
                          l10n.homeQrTitle,
                          l10n.homeQrSubtitle,
                          () => context.push(AppRoutes.scanner),
                        ),
                      if (features.captureReading)
                        quick(
                          SafeIcons.photoLibrary,
                          BrandPalette.violet,
                          l10n.homeCaptureTitle,
                          features.desktop
                              ? l10n.homeDesktopCaptureSubtitle
                              : l10n.homeCaptureSubtitle,
                          () => context.go(AppRoutes.capture),
                        ),
                      if (features.apkCheck)
                        quick(
                          SafeIcons.android,
                          BrandPalette.amber,
                          l10n.homeApkTitle,
                          l10n.homeApkSubtitle,
                          () => context.go(AppRoutes.apk),
                        ),
                      if (features.documentCheck)
                        quick(
                          SafeIcons.description,
                          BrandPalette.accentBlue,
                          l10n.homeDocumentTitle,
                          l10n.homeDocumentSubtitle,
                          () => context.go(AppRoutes.document),
                        ),
                    ],
                  ),
                  // Vérifier sans ouvrir SafeLink n'est pas une fonction de
                  // plus, mais une autre façon de s'en servir : une astuce,
                  // qui ouvre l'aide.
                  const LatestScamAlert(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// « Vérifier mes applis », fonction phare : carte large et colorée.
class _AppsFeatureCard extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = SafeLinkColors.of(context);
    final dark = theme.brightness == Brightness.dark;
    final tint = BrandPalette.turquoise.withValues(alpha: dark ? 0.16 : 0.12);
    // Nœud à part (container) : TalkBack et les tests de l'émulateur le
    // touchent seul, sans le titre « Plus rapide » au-dessus.
    return Semantics(
      container: true,
      button: true,
      label: '${l10n.homeAppsTitle}. ${l10n.homeAppsSubtitle}',
      child: ExcludeSemantics(
        child: SoftCard(
          radius: 16,
          color: Color.alphaBlend(tint, theme.colorScheme.surface),
          padding: const EdgeInsets.fromLTRB(18, 18, 12, 18),
          onTap: () => context.go(AppRoutes.apps),
          child: Row(
            children: [
              const PictoBadge(
                icon: SafeIcons.apps,
                color: BrandPalette.turquoise,
                size: 58,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.homeAppsTitle,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      l10n.homeAppsSubtitle,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(SafeIcons.chevronRight, color: colors.textSecondary),
            ],
          ),
        ),
      ),
    );
  }
}

/// Bandeau « Vous venez de copier un lien » : vérifier avant d'ouvrir.
class CopiedBanner extends StatelessWidget {
  const new({
    required this.clip,
    required this.onVerify,
    required this.onDismiss,
    super.key,
  });

  final CopiedClip clip;
  final VoidCallback onVerify;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = SafeLinkColors.of(context);
    final link = clip.kind == CopiedKind.link;
    final primary = theme.colorScheme.primary;
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 12),
      child: Semantics(
        container: true,
        liveRegion: true,
        child: DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: primary, width: 2),
          ),
          child: SoftCard(
            radius: 16,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    ExcludeSemantics(
                      child: PictoBadge(
                        icon: link ? SafeIcons.link : SafeIcons.paste,
                        color: BrandPalette.turquoise,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            link
                                ? l10n.homeCopiedLinkTitle
                                : l10n.homeCopiedTextTitle,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            link
                                ? l10n.homeCopiedLinkBody
                                : l10n.homeCopiedTextBody,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: colors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton.filledTonal(
                      style: IconButton.styleFrom(
                        backgroundColor: colors.canvas,
                        foregroundColor: theme.colorScheme.onSurface,
                        minimumSize: const Size.square(40),
                      ),
                      tooltip: l10n.homeCopiedDismiss,
                      icon: const Icon(SafeIcons.close, size: 18),
                      onPressed: onDismiss,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                  ),
                  icon: const Icon(SafeIcons.verifiedUser),
                  label: Text(
                    link
                        ? l10n.homeCopiedLinkVerify
                        : l10n.homeCopiedTextVerify,
                  ),
                  onPressed: onVerify,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
