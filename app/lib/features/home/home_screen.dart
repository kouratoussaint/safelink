import 'dart:async';

import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/app/routes.dart';
import 'package:safelink/core/motion/appear.dart';
import 'package:safelink/core/theme/app_theme.dart';
import 'package:safelink/core/theme/safelink_colors.dart';
import 'package:safelink/core/widgets/brand.dart';
import 'package:safelink/core/widgets/surfaces.dart';
import 'package:safelink/features/analysis/analysis_service.dart';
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
/// que lorsque l'utilisateur appuie sur « Coller ».
class HomeScreen extends StatefulWidget {
  const new({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static final _parser = UrlParser();

  final _controller = TextEditingController();
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _controller.addListener(_changed);
  }

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _changed() => setState(() {});

  bool get _canAnalyze => _controller.text.trim().isNotEmpty;

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (!mounted) return;
    final text = data?.text;
    if (text == null || text.trim().isEmpty) {
      ScaffoldMessenger.of(context)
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
                icon: const Icon(Icons.close_rounded),
                tooltip: l10n.homeClear,
                onPressed: _controller.clear,
              ),
      ),
    );
    final paste = FilledButton.tonalIcon(
      style: FilledButton.styleFrom(minimumSize: const Size(0, 56)),
      icon: const Icon(Icons.content_paste_rounded, size: 20),
      label: Text(l10n.homePaste),
      onPressed: _paste,
    );
    return Scaffold(
      appBar: AppBar(
        title: const SafeLinkWordmark(),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: IconButton.filledTonal(
              style: IconButton.styleFrom(
                backgroundColor: theme.colorScheme.surface,
                foregroundColor: theme.colorScheme.onSurface,
              ),
              icon: const Icon(Icons.help_outline_rounded),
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
            Appear(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    header: true,
                    child: Text(
                      l10n.tagline,
                      style: theme.textTheme.headlineMedium?.copyWith(
                        fontSize: 28,
                        letterSpacing: -0.4,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    l10n.homeSubtitle,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: colors.textSecondary,
                    ),
                  ),
                  const UpdateBanner(),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Appear(
              index: 1,
              child: SoftCard(
                radius: 24,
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
                    const SizedBox(height: 10),
                    paste,
                    const SizedBox(height: 14),
                    AnimatedScale(
                      scale: _canAnalyze ? 1 : 0.98,
                      duration: const Duration(milliseconds: 200),
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(56),
                          textStyle: theme.textTheme.titleMedium?.copyWith(
                            fontFamily: AppTheme.headingFont,
                            fontSize: 17,
                          ),
                        ),
                        icon: const Icon(Icons.verified_user_outlined),
                        label: Text(l10n.homeAnalyze),
                        onPressed: _canAnalyze ? _analyze : null,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ExcludeSemantics(
                          child: Icon(
                            Icons.phone_android_outlined,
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
                  GroupLabel(l10n.homeQuickTitle),
                  GroupedCard(
                    children: [
                      CardRow(
                        leading: PictoBadge(
                          icon: Icons.qr_code_scanner_rounded,
                          color: theme.colorScheme.primary,
                          size: 40,
                        ),
                        title: l10n.homeQrTitle,
                        subtitle: l10n.homeQrSubtitle,
                        onTap: () => context.push(AppRoutes.scanner),
                      ),
                      CardRow(
                        leading: PictoBadge(
                          icon: Icons.screenshot_outlined,
                          color: theme.colorScheme.primary,
                          size: 40,
                        ),
                        title: l10n.homeCaptureTitle,
                        subtitle: l10n.homeCaptureSubtitle,
                        onTap: () => context.go(AppRoutes.capture),
                      ),
                      CardRow(
                        leading: PictoBadge(
                          icon: Icons.android_outlined,
                          color: theme.colorScheme.primary,
                          size: 40,
                        ),
                        title: l10n.homeApkTitle,
                        subtitle: l10n.homeApkSubtitle,
                        onTap: () => context.go(AppRoutes.apk),
                      ),
                      CardRow(
                        leading: PictoBadge(
                          icon: Icons.share_rounded,
                          color: theme.colorScheme.primary,
                          size: 40,
                        ),
                        title: l10n.homeShareRowTitle,
                        subtitle: l10n.homeShareRowSubtitle,
                        onTap: () => context.go(AppRoutes.help),
                      ),
                    ],
                  ),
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
