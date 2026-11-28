import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/core/widgets/surfaces.dart';
import 'package:safelink/features/qr_trial/qr_bench.dart';
import 'package:safelink/features/qr_trial/qr_camera_screen.dart';
import 'package:safelink/features/qr_trial/qr_engines.dart';

// Écran de la version d'essai des lecteurs de QR code (issue #27). Textes
// en dur : cet écran ne sera pas fusionné.

/// Compare zxing-cpp et zxing2 sur ce téléphone.
class QrTrialScreen extends StatefulWidget {
  const new({super.key});

  @override
  State<QrTrialScreen> createState() => _QrTrialScreenState();
}

class _QrTrialScreenState extends State<QrTrialScreen> {
  static const _channel = MethodChannel('com.fasosoft.safelink/trial');

  String _device = '';
  String? _bench;
  String? _benchProgress;
  final _camera = <String>[];
  final _gallery = <String>[];
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    unawaited(_loadDevice());
  }

  Future<void> _loadDevice() async {
    try {
      final info = await _channel.invokeMapMethod<String, Object?>('device');
      if (!mounted || info == null) return;
      setState(() {
        _device =
            '${info['model']}, Android ${info['android']} '
            '(API ${info['sdk']}), ${info['cores']} cœurs, '
            '${info['ramMb']} Mo de mémoire, ${info['abi']}';
      });
    } on PlatformException {
      // Sans description du téléphone, les mesures restent utiles.
    } on MissingPluginException {
      // Idem (tests).
    }
  }

  Future<void> _runBench() async {
    setState(() {
      _busy = true;
      _bench = null;
      _benchProgress = 'Préparation des images…';
    });
    final manifest = parseManifest(
      await rootBundle.loadString('assets/qr_trial/manifest.tsv'),
    );
    final samples = <QrSample>[];
    for (final (file, category, expected) in manifest) {
      final data = await rootBundle.load('assets/qr_trial/$file');
      samples.add(
        QrSample(
          file,
          category,
          expected,
          await _decode(data.buffer.asUint8List()),
        ),
      );
    }
    final results = <String, List<SampleResult>>{};
    final zxing2 = await Zxing2Engine.start();
    try {
      for (final engine in [ZxingCppEngine(), zxing2]) {
        results[engine.name] = await runBench(
          engine,
          samples,
          onProgress: (done, total) {
            if (mounted) {
              setState(() => _benchProgress = '${engine.name} : $done/$total');
            }
          },
        );
      }
    } finally {
      await zxing2.close();
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _benchProgress = null;
      _bench = benchReport(results);
    });
  }

  Future<void> _openCamera(bool zxingCpp) async {
    final summary = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => QrCameraTrialScreen(zxingCpp: zxingCpp),
      ),
    );
    if (summary != null && mounted) setState(() => _camera.add(summary));
  }

  Future<void> _pickPhoto() async {
    final file = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (file == null) return;
    setState(() => _busy = true);
    final bytes = await file.readAsBytes();
    final lines = <String>[];
    final zxing2 = await Zxing2Engine.start();
    try {
      for (final maxSide in [null, 1600]) {
        final watch = Stopwatch()..start();
        final image = await _decode(bytes, maxSide: maxSide);
        final prepare = watch.elapsedMilliseconds;
        final parts = <String>[];
        for (final engine in [ZxingCppEngine(), zxing2]) {
          final read = Stopwatch()..start();
          String? text;
          try {
            text = await engine.read(image);
            // Essai : toute erreur est notée.
            // ignore: avoid_catches_without_on_clauses
          } catch (error) {
            text = '${Zxing2Engine.errorPrefix}${error.runtimeType}';
          }
          final found = text == null
              ? 'rien'
              : text.startsWith(Zxing2Engine.errorPrefix)
              ? 'erreur'
              : 'lu';
          parts.add('${engine.name} $found en ${read.elapsedMilliseconds} ms');
        }
        lines.add(
          'Photo ${image.width}×${image.height} (préparée en $prepare ms) : '
          '${parts.join(' ; ')}',
        );
      }
    } finally {
      await zxing2.close();
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _gallery.addAll(lines);
    });
  }

  String get _report => [
    'Essai des lecteurs de QR code — SafeLink',
    if (_device.isNotEmpty) 'Téléphone : $_device',
    if (_bench case final bench?) bench.trim(),
    if (_camera.isNotEmpty) ...['== Caméra', ..._camera],
    if (_gallery.isNotEmpty) ...['== Galerie', ..._gallery],
  ].join('\n');

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final mono = theme.textTheme.bodySmall?.copyWith(
      fontFamily: 'monospace',
      fontSize: 13,
    );
    return Scaffold(
      appBar: AppBar(title: const Text('Essai du scanner QR')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              'Version d’essai : deux lecteurs de QR code sont comparés sur '
              'ce téléphone. Rien n’est envoyé sur internet. Faites les '
              'trois essais, puis « Copier les résultats » et collez-les '
              'dans la conversation.',
              style: theme.textTheme.bodyLarge,
            ),
            if (_device.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(_device, style: theme.textTheme.bodyMedium),
            ],
            const SizedBox(height: 20),
            const GroupLabel('1. Images de test (environ 1 minute)'),
            FilledButton.icon(
              onPressed: _busy ? null : _runBench,
              icon: const Icon(Icons.speed),
              label: const Text('Lancer le banc d’essai'),
            ),
            if (_benchProgress case final progress?)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Row(
                  children: [
                    const SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    const SizedBox(width: 12),
                    Expanded(child: Text(progress)),
                  ],
                ),
              ),
            if (_bench case final bench?)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: SelectableText(bench, style: mono),
              ),
            const SizedBox(height: 20),
            const GroupLabel('2. Caméra : visez un vrai QR code'),
            Text(
              'Un QR code imprimé (affiche, ticket) ou sur un autre écran. '
              'Faites l’essai avec chaque lecteur, sur le même code.',
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _busy ? null : () => _openCamera(true),
              icon: const Icon(Icons.qr_code_scanner),
              label: const Text('Caméra avec zxing-cpp'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _busy ? null : () => _openCamera(false),
              icon: const Icon(Icons.qr_code_scanner),
              label: const Text('Caméra avec zxing2'),
            ),
            for (final line in _camera)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: SelectableText(line, style: mono),
              ),
            const SizedBox(height: 20),
            const GroupLabel('3. Photo de la galerie'),
            Text(
              'Choisissez une photo où l’on voit un QR code (capture d’écran '
              'ou photo).',
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _busy ? null : _pickPhoto,
              icon: const Icon(Icons.photo_library_outlined),
              label: const Text('Choisir une photo'),
            ),
            for (final line in _gallery)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: SelectableText(line, style: mono),
              ),
            const SizedBox(height: 28),
            FilledButton.icon(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: _report));
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Résultats copiés')),
                );
              },
              icon: const Icon(Icons.copy),
              label: const Text('Copier les résultats'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Image encodée (JPEG, PNG…) en niveaux de gris, réduite si besoin pour
/// que son plus grand côté ne dépasse pas [maxSide].
Future<Luminance> _decode(Uint8List encoded, {int? maxSide}) async {
  final buffer = await ui.ImmutableBuffer.fromUint8List(encoded);
  final descriptor = await ui.ImageDescriptor.encoded(buffer);
  int? width;
  int? height;
  if (maxSide != null) {
    final longest = descriptor.width > descriptor.height
        ? descriptor.width
        : descriptor.height;
    if (longest > maxSide) {
      width = (descriptor.width * maxSide / longest).round();
      height = (descriptor.height * maxSide / longest).round();
    }
  }
  final codec = await descriptor.instantiateCodec(
    targetWidth: width,
    targetHeight: height,
  );
  final frame = await codec.getNextFrame();
  final image = frame.image;
  final data = await image.toByteData();
  final result = luminanceOfRgba(
    data!.buffer.asUint8List(),
    image.width,
    image.height,
  );
  image.dispose();
  codec.dispose();
  descriptor.dispose();
  buffer.dispose();
  return result;
}
