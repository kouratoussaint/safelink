import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/core/icons/safe_icons.dart';
import 'package:safelink/core/theme/safelink_colors.dart';
import 'package:safelink/features/community/community_api.dart';
import 'package:safelink/l10n/generated/app_localizations.dart';

/// Capture publiée avec une alerte (dossier public `alertes`).
// Le type de famille n'est pas exporté par Riverpod.
// ignore: specify_nonobvious_property_types
final alertImageProvider = FutureProvider.family<Uint8List?, String>(
  (ref, path) => ref.watch(communityApiProvider).alertImage(path),
  retry: (_, _) => null,
);

/// Vignette d'une capture (chiffres floutés) : le haut de l'image, coupé à
/// [height] ; toucher l'ouvre en grand, à agrandir avec les doigts.
class PhotoThumbnail extends StatelessWidget {
  const new({
    required this.image,
    required this.label,
    this.height = 180,
    super.key,
  });

  final AsyncValue<Uint8List?> image;

  /// Description lue par TalkBack.
  final String label;
  final double height;

  @override
  Widget build(BuildContext context) {
    final colors = SafeLinkColors.of(context);
    final l10n = AppLocalizations.of(context);
    final bytes = image.value;
    return Semantics(
      image: true,
      button: bytes != null,
      label: label,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Material(
          color: colors.canvas,
          child: InkWell(
            onTap: bytes == null ? null : () => showPhoto(context, bytes),
            child: SizedBox(
              height: height,
              width: double.infinity,
              child: switch (image) {
                AsyncData(value: final data?) => Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.memory(
                      data,
                      fit: BoxFit.cover,
                      alignment: Alignment.topCenter,
                      gaplessPlayback: true,
                      errorBuilder: (context, _, _) => Center(
                        child: Icon(
                          SafeIcons.brokenImage,
                          color: colors.textSecondary,
                        ),
                      ),
                    ),
                    Positioned(
                      right: 8,
                      bottom: 8,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: Colors.black54,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Padding(
                          padding: EdgeInsets.all(5),
                          child: Icon(
                            SafeIcons.photoSize,
                            size: 16,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                AsyncLoading() => const Center(
                  child: CircularProgressIndicator(),
                ),
                _ => Center(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          SafeIcons.brokenImage,
                          color: colors.textSecondary,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          l10n.photoUnavailable,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: colors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                ),
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// Montre [bytes] en plein écran, à agrandir avec les doigts.
Future<void> showPhoto(BuildContext context, Uint8List bytes) =>
    showDialog<void>(
      context: context,
      builder: (context) {
        final l10n = AppLocalizations.of(context);
        return Dialog.fullscreen(
          backgroundColor: Colors.black,
          child: Stack(
            children: [
              Positioned.fill(
                child: InteractiveViewer(
                  maxScale: 5,
                  child: Center(child: Image.memory(bytes)),
                ),
              ),
              Positioned(
                top: 8,
                right: 8,
                child: SafeArea(
                  child: IconButton.filledTonal(
                    tooltip: l10n.photoClose,
                    icon: const Icon(SafeIcons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
