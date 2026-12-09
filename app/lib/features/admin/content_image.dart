import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/core/icons/safe_icons.dart';
import 'package:safelink/core/platform/platform_features.dart';
import 'package:safelink/core/theme/lumiere_tokens.dart';
import 'package:safelink/core/widgets/top_toast.dart';
import 'package:safelink/features/capture/capture_reader.dart';
import 'package:safelink/features/community/account_session.dart';
import 'package:safelink/features/community/community_api.dart';
import 'package:safelink/features/community/content_image_view.dart';
import 'package:safelink/l10n/generated/app_localizations.dart';

// Une image pour chaque contenu (lot 5b, maquette « Retours du 09/12 »
// validée le 09/12/2026) : arnaques du moment, conseils, annonces,
// questions du quiz, marques, alertes écrites à la main. Recadrée en 16:9
// sur le téléphone, avec une description lue à voix haute.

/// Largeurs essayées, de la plus grande à la plus petite, pour rester sous
/// la taille acceptée par le serveur.
const _widths = [1200, 960, 720, 540];

/// Taille visée d'une image envoyée (le serveur accepte 1,5 Mo).
const _maxBytes = 1400000;

/// L'image en 16:9 (le centre), 1 200 pixels de large au plus, en PNG
/// (sans les données EXIF de l'appareil photo).
Future<Uint8List> wideImage(Uint8List image) async {
  final codec = await ui.instantiateImageCodec(image);
  final source = (await codec.getNextFrame()).image;
  codec.dispose();
  try {
    final w = source.width.toDouble();
    final h = source.height.toDouble();
    final from = w / h > 16 / 9
        ? Rect.fromLTWH((w - h * 16 / 9) / 2, 0, h * 16 / 9, h)
        : Rect.fromLTWH(0, (h - w * 9 / 16) / 2, w, w * 9 / 16);
    Uint8List? last;
    for (final width in _widths) {
      final target = width < from.width ? width : from.width.round();
      final height = (target * 9 / 16).round();
      final recorder = ui.PictureRecorder();
      Canvas(recorder).drawImageRect(
        source,
        from,
        Rect.fromLTWH(0, 0, target.toDouble(), height.toDouble()),
        Paint()..filterQuality = FilterQuality.high,
      );
      final picture = recorder.endRecording();
      final out = await picture.toImage(target, height);
      picture.dispose();
      final data = await out.toByteData(format: ui.ImageByteFormat.png);
      out.dispose();
      last = data!.buffer.asUint8List();
      if (last.length <= _maxBytes) return last;
    }
    return last!;
  } finally {
    source.dispose();
  }
}

/// Préparation des images ; remplacée dans les tests (le décodage
/// d'image n'y tourne pas sans horloge réelle).
final Provider<Future<Uint8List> Function(Uint8List)>
contentImageProcessorProvider = Provider((ref) => wideImage);

/// Image et description choisies dans un formulaire.
final class ContentImageValue {
  const new({this.path, this.alt = ''});

  final String? path;
  final String alt;

  /// Vrai si l'image a sa description (ou s'il n'y a pas d'image).
  bool get valid => path == null || alt.trim().length >= 3;

  /// Champs envoyés à la fonction « admin ».
  Map<String, Object?> get fields => {
    'image_path': path,
    'image_alt': path == null ? null : alt.trim(),
  };
}

/// Champ « Image (facultative) » d'un formulaire de la console : aperçu,
/// « Choisir une image », « Retirer », puis la description.
class ContentImageField extends ConsumerStatefulWidget {
  const new({
    required this.initial,
    required this.onChanged,
    this.bucket = 'contenus',
    super.key,
  });

  final ContentImageValue initial;
  final ValueChanged<ContentImageValue> onChanged;

  /// `contenus`, ou `alertes` pour une alerte écrite à la main.
  final String bucket;

  @override
  ConsumerState<ContentImageField> createState() => _ContentImageFieldState();
}

class _ContentImageFieldState extends ConsumerState<ContentImageField> {
  late String? _path = widget.initial.path;
  late final _alt = TextEditingController(text: widget.initial.alt);
  Uint8List? _picked;
  bool _busy = false;

  @override
  void dispose() {
    _alt.dispose();
    super.dispose();
  }

  void _changed() =>
      widget.onChanged(ContentImageValue(path: _path, alt: _alt.text));

  Future<void> _pick() async {
    final l10n = AppLocalizations.of(context);
    final messenger = Toaster.of(context);
    void say(String text) =>
        messenger.showSnackBar(SnackBar(content: Text(text)));
    final platform = ref.read(capturePlatformProvider);
    final uri = await platform.pick();
    if (uri == null) return;
    setState(() => _busy = true);
    try {
      final bytes = await platform.bytes(uri);
      if (bytes == null) throw const FormatException();
      final Uint8List wide;
      try {
        wide = await ref.read(contentImageProcessorProvider)(bytes);
      } on Object {
        say(l10n.contentImageUnreadable);
        return;
      }
      final session = await ref.read(accountProvider.notifier).fresh();
      if (session == null) throw const CommunityException(401);
      final path = await ref
          .read(communityApiProvider)
          .uploadContentImage(session, wide, bucket: widget.bucket);
      if (!mounted) return;
      setState(() {
        _path = path;
        _picked = wide;
      });
      _changed();
    } on Object {
      say(l10n.contentImageFailed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final t = LumiereTokens.of(context);
    final path = _path;
    final canPick = PlatformFeatures.current().profilePhoto;
    final preview = _picked != null
        ? ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: AspectRatio(
              aspectRatio: 16 / 9,
              child: Image.memory(_picked!, fit: BoxFit.cover),
            ),
          )
        : path != null
        ? ContentImage(path: path, bucket: widget.bucket, alt: _alt.text)
        : AspectRatio(
            aspectRatio: 16 / 9,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: t.neutralSoft,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: t.stroke),
              ),
              child: Center(
                child: Icon(SafeIcons.images, size: 36, color: t.ink3),
              ),
            ),
          );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.contentImageLabel,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Stack(
            alignment: Alignment.center,
            children: [preview, if (_busy) const CircularProgressIndicator()],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              if (canPick)
                OutlinedButton.icon(
                  icon: const Icon(SafeIcons.photoLibrary),
                  label: Text(
                    path == null
                        ? l10n.contentImagePick
                        : l10n.contentImageReplace,
                  ),
                  onPressed: _busy ? null : _pick,
                ),
              if (path != null)
                TextButton.icon(
                  icon: const Icon(SafeIcons.delete),
                  label: Text(l10n.contentImageRemove),
                  onPressed: _busy
                      ? null
                      : () {
                          setState(() {
                            _path = null;
                            _picked = null;
                          });
                          _changed();
                        },
                ),
            ],
          ),
          Text(
            l10n.contentImageHelp,
            style: theme.textTheme.bodySmall?.copyWith(color: t.ink2),
          ),
          if (path != null) ...[
            const SizedBox(height: 12),
            TextField(
              controller: _alt,
              maxLength: 120,
              decoration: InputDecoration(
                labelText: l10n.contentImageAlt,
                helperText: l10n.contentImageAltHelp,
                errorText: _alt.text.trim().length >= 3
                    ? null
                    : l10n.contentImageAltMissing,
              ),
              onChanged: (_) {
                setState(() {});
                _changed();
              },
            ),
          ],
        ],
      ),
    );
  }
}
