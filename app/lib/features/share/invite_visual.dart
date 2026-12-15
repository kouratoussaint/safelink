import 'package:material_ui/material_ui.dart';
import 'package:safelink/core/icons/safe_icons.dart';
import 'package:safelink/core/illustrations/illustration.dart';
import 'package:safelink/core/platform/iphone_store.dart';
import 'package:safelink/core/theme/app_theme.dart';
import 'package:safelink/core/theme/brand_palette.dart';
import 'package:safelink/core/widgets/brand.dart';
import 'package:safelink/l10n/generated/app_localizations.dart';

// Image « Partager SafeLink » (08/12/2026, style B « clair » validé
// par le porteur) : envoyée avec le message d'invitation, en carré pour une
// discussion WhatsApp ou en vertical pour un Statut. Toujours en clair,
// quel que soit le thème de l'appli : c'est l'image de SafeLink.

/// Format de l'image d'invitation.
enum InviteFormat {
  /// Carré 1080 × 1080, pour une discussion.
  chat(Size(450, 450)),

  /// Vertical 1080 × 1920, pour un Statut WhatsApp.
  status(Size(450, 800));

  new(this.size);

  /// Taille en pixels logiques ; l'image est rendue à 1 080 pixels de
  /// large ([pixelRatio]).
  final Size size;

  /// Densité de rendu : 450 pixels logiques donnent 1 080 pixels.
  static const double pixelRatio = 1080 / 450;
}

/// Image d'invitation, au format [format].
class InviteVisual extends StatelessWidget {
  const new({required this.format, super.key});

  final InviteFormat format;

  static const Color _navy = BrandPalette.navy;
  static const _teal = Color(0xFF00796B);
  static const _soft = Color(0xFF4A5B70);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tall = format == InviteFormat.status;
    TextStyle heading(double size, {Color color = _navy}) => TextStyle(
      fontFamily: AppTheme.headingFont,
      fontSize: size,
      fontWeight: FontWeight.w800,
      color: color,
      height: 1.12,
      letterSpacing: -0.4,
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
    Widget point(IconData icon, Color color, String text) => Padding(
      padding: EdgeInsets.symmetric(vertical: tall ? 6 : 5),
      child: Row(
        children: [
          Container(
            width: tall ? 46 : 38,
            height: tall ? 46 : 38,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              icon,
              color: Color.lerp(color, _navy, 0.35),
              size: tall ? 26 : 21,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(child: Text(text, style: body(tall ? 18 : 15))),
        ],
      ),
    );
    Widget pill(String text) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: BrandPalette.turquoise.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(40),
        border: Border.all(
          color: BrandPalette.turquoise.withValues(alpha: 0.6),
        ),
      ),
      child: Text(
        text,
        style: body(tall ? 15 : 12.5, color: _teal, weight: FontWeight.w800),
      ),
    );
    final points = [
      point(SafeIcons.sms, BrandPalette.amber, l10n.inviteVisualMessages),
      point(SafeIcons.link, BrandPalette.accentBlue, l10n.inviteVisualLinks),
      point(SafeIcons.description, BrandPalette.violet, l10n.inviteVisualFiles),
      // « Mes applis » n'existe pas sur iPhone.
      if (tall && !iphoneApp)
        point(SafeIcons.apps, BrandPalette.turquoise, l10n.inviteVisualApps),
    ];
    const illustration = Illustrations.hero;
    return Theme(
      data: AppTheme.light,
      child: SizedBox.fromSize(
        size: format.size,
        child: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFFE6FAF6), Color(0xFFF7FAFC), Colors.white],
            ),
          ),
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              26,
              tall ? 38 : 22,
              26,
              tall ? 30 : 20,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const SafeLinkMark(size: 34),
                    const SizedBox(width: 8),
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(text: 'Safe', style: heading(24)),
                          TextSpan(
                            text: 'Link',
                            style: heading(24, color: const Color(0xFF00897B)),
                          ),
                        ],
                      ),
                    ),
                    const Spacer(),
                    pill(l10n.inviteVisualFree),
                  ],
                ),
                SizedBox(height: tall ? 26 : 14),
                Text(
                  l10n.inviteVisualQuestion,
                  style: heading(tall ? 26 : 19, color: _teal),
                ),
                const SizedBox(height: 4),
                Text(l10n.inviteVisualHeadline, style: heading(tall ? 36 : 29)),
                if (tall) ...[
                  const SizedBox(height: 20),
                  const Center(child: Illustration(illustration, width: 210)),
                  const SizedBox(height: 14),
                  ...points,
                ] else ...[
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(flex: 11, child: Column(children: points)),
                      const SizedBox(width: 6),
                      const Expanded(
                        flex: 8,
                        child: Illustration(illustration, width: 150),
                      ),
                    ],
                  ),
                ],
                const Spacer(),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    pill(l10n.inviteVisualNoAds),
                    pill(l10n.inviteVisualFrench),
                    pill(l10n.inviteVisualVoice),
                  ],
                ),
                SizedBox(height: tall ? 18 : 12),
                Container(
                  width: double.infinity,
                  padding: EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: tall ? 16 : 11,
                  ),
                  decoration: BoxDecoration(
                    color: BrandPalette.turquoise,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        iphoneApp ? SafeIcons.apps : SafeIcons.playStore,
                        color: _navy,
                        size: tall ? 30 : 24,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(
                                text: iphoneApp
                                    ? l10n.inviteVisualStoreIphone
                                    : l10n.inviteVisualStore,
                                style: body(tall ? 17 : 14),
                              ),
                              TextSpan(
                                text: ' « SafeLink »',
                                style: heading(tall ? 19 : 15.5),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: tall ? 14 : 8),
                Center(
                  child: Text(
                    l10n.inviteVisualFooter,
                    style: body(
                      tall ? 13.5 : 11,
                      color: _soft,
                      weight: FontWeight.w500,
                    ),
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
