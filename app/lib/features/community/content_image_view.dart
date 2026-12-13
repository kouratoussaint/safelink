import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/features/community/community_api.dart';

// Images des contenus écrits dans la console (lot 5b) : arnaques du
// moment, conseils, annonces, questions du quiz, alertes écrites à la main.

/// Image d'un contenu, par « dossier/nom ».
// Le type de famille n'est pas exporté par Riverpod.
// ignore: specify_nonobvious_property_types
final contentImageProvider = FutureProvider.family<Uint8List?, String>((
  ref,
  key,
) {
  final slash = key.indexOf('/');
  return ref
      .watch(communityApiProvider)
      .contentImage(key.substring(slash + 1), bucket: key.substring(0, slash));
}, retry: (_, _) => null);

/// Image d'un contenu, en 16:9 ; rien tant qu'elle ne s'est pas chargée.
class ContentImage extends ConsumerWidget {
  const new({
    required this.path,
    this.alt,
    this.bucket = 'contenus',
    this.radius = 12,
    super.key,
  });

  final String path;
  final String? alt;
  final String bucket;
  final double radius;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bytes = ref.watch(contentImageProvider('$bucket/$path')).value;
    if (bytes == null) return const SizedBox.shrink();
    // Nœud à part : l'image garde sa description, même dans une colonne.
    return Semantics(
      container: true,
      image: true,
      label: alt,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: AspectRatio(
          aspectRatio: 16 / 9,
          child: Image.memory(bytes, fit: BoxFit.cover, gaplessPlayback: true),
        ),
      ),
    );
  }
}
