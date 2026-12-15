import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/core/icons/safe_icons.dart';
import 'package:safelink/core/platform/iphone_store.dart';
import 'package:safelink/core/theme/app_theme.dart';
import 'package:safelink/core/theme/brand_palette.dart';
import 'package:safelink/core/theme/safelink_colors.dart';
import 'package:safelink/core/widgets/brand.dart';
import 'package:safelink/core/widgets/top_toast.dart';
import 'package:safelink/features/results/share_card.dart';
import 'package:safelink/features/share/invite.dart';
import 'package:safelink/features/tips/tip_sheets.dart';
import 'package:safelink/l10n/generated/app_localizations.dart';

/// Côté de l'image d'un conseil, en pixels logiques ; rendue à 1 080
/// pixels ([tipVisualPixelRatio]).
const double tipVisualSide = 450;

/// Densité de rendu : 450 pixels logiques donnent 1 080 pixels.
const double tipVisualPixelRatio = 1080 / tipVisualSide;

/// Ouvre la feuille « Partager ce conseil ».
Future<void> showTipShareSheet(BuildContext context, TipSheet sheet) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => TipShareSheet(sheet: sheet),
    );

/// Image carrée d'un conseil, dans le style de « Faire connaître
/// SafeLink » : la situation (« Si un faux agent… »), puis chaque conseil
/// avec son icône, et SafeLink en pied (choix du porteur du 09/12/2026).
class TipShareVisual extends StatelessWidget {
  const new({required this.sheet, super.key});

  final TipSheet sheet;

  static const Color _navy = BrandPalette.navy;
  static const _teal = Color(0xFF00796B);
  static const _danger = Color(0xFFB42318);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    TextStyle heading(double size, {Color color = _navy}) => TextStyle(
      fontFamily: AppTheme.headingFont,
      fontSize: size,
      fontWeight: FontWeight.w800,
      color: color,
      height: 1.18,
      letterSpacing: -0.3,
    );
    TextStyle body(
      double size, {
      Color color = _navy,
      FontWeight weight = FontWeight.w600,
    }) => TextStyle(
      fontFamily: AppTheme.bodyFont,
      fontSize: size,
      fontWeight: weight,
      color: color,
      height: 1.25,
    );
    final actions = sheet.actions.take(4).toList();
    return Theme(
      data: AppTheme.light,
      child: SizedBox.square(
        dimension: tipVisualSide,
        child: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFFE6FAF6), Color(0xFFF7FAFC), Colors.white],
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const SafeLinkMark(size: 30),
                    const SizedBox(width: 8),
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(text: 'Safe', style: heading(21)),
                          TextSpan(
                            text: 'Link',
                            style: heading(21, color: const Color(0xFF00897B)),
                          ),
                        ],
                      ),
                    ),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: BrandPalette.turquoise.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: BrandPalette.turquoise.withValues(alpha: 0.6),
                        ),
                      ),
                      child: Text(
                        l10n.tipVisualLabel,
                        style: body(
                          11.5,
                          color: _teal,
                          weight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                // Situation et conseils : réduits ensemble s'ils sont longs,
                // jamais coupés par le pied.
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.topLeft,
                    child: SizedBox(
                      width: tipVisualSide - 48,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // La situation, pour que l'image se comprenne seule.
                          Text(
                            sheet.situation ?? sheet.trap,
                            style: heading(21),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            l10n.tipVisualWhatToDo,
                            style: body(
                              15,
                              color: _teal,
                              weight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 4),
                          for (final line in actions)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              child: Row(
                                children: [
                                  Container(
                                    width: 42,
                                    height: 42,
                                    decoration: BoxDecoration(
                                      color: (line.forbid ? _danger : _teal)
                                          .withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Icon(
                                      line.forbid ? SafeIcons.block : line.icon,
                                      size: 23,
                                      color: line.forbid ? _danger : _teal,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      line.text,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: body(17),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: BrandPalette.turquoise,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      const Icon(SafeIcons.shield, color: _navy, size: 22),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          iphoneApp
                              ? l10n.tipVisualFooterIphone
                              : l10n.tipVisualFooter,
                          style: body(13.5, weight: FontWeight.w800),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Feuille « Partager ce conseil » : l'image, le message joint, « Envoyer ».
class TipShareSheet extends ConsumerStatefulWidget {
  const new({required this.sheet, super.key});

  final TipSheet sheet;

  @override
  ConsumerState<TipShareSheet> createState() => _TipShareSheetState();
}

class _TipShareSheetState extends ConsumerState<TipShareSheet> {
  final GlobalKey _boundary = GlobalKey();
  bool _sending = false;

  Future<void> _send() async {
    setState(() => _sending = true);
    final l10n = AppLocalizations.of(context);
    final messenger = Toaster.of(context);
    final platform = ref.read(outgoingShareProvider);
    var sent = false;
    try {
      final png = await renderCard(_boundary, pixelRatio: tipVisualPixelRatio);
      sent =
          png != null &&
          await platform.shareImage(
            png,
            l10n.tipShareTitle,
            text: l10n.tipShareMessage(widget.sheet.title, safeLinkStoreLink),
          );
    } finally {
      if (mounted) setState(() => _sending = false);
    }
    if (!sent) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(l10n.inviteFailed)));
    } else if (mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = SafeLinkColors.of(context);
    final height = MediaQuery.sizeOf(context).height;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Text(
                l10n.tipShareTitle,
                style: theme.textTheme.titleLarge,
              ),
            ),
            const SizedBox(height: 4),
            Text(l10n.tipShareIntro, style: theme.textTheme.bodyMedium),
            const SizedBox(height: 12),
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Semantics(
                      image: true,
                      label: l10n.tipShareImageSemantics(widget.sheet.title),
                      child: ExcludeSemantics(
                        child: ConstrainedBox(
                          constraints: BoxConstraints(maxHeight: height * 0.45),
                          child: FittedBox(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: RepaintBoundary(
                                key: _boundary,
                                child: TipShareVisual(sheet: widget.sheet),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: colors.neutralSoft,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Text(
                          l10n.tipShareMessage(
                            widget.sheet.title,
                            safeLinkStoreLink,
                          ),
                          style: theme.textTheme.bodyMedium,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
              ),
              icon: const Icon(SafeIcons.share),
              label: Text(l10n.inviteSend),
              onPressed: _sending ? null : _send,
            ),
          ],
        ),
      ),
    );
  }
}
