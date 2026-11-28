import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:camera/camera.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/features/qr_trial/qr_bench.dart';
import 'package:safelink/features/qr_trial/qr_engines.dart';
import 'package:safelink/features/qr_trial/qr_image.dart';

// Essai de la caméra avec un lecteur (issue #27). Le texte lu n'est jamais
// ouvert ni envoyé.

/// Vise un QR code et mesure le lecteur choisi.
class QrCameraTrialScreen extends StatefulWidget {
  const new({required this.zxingCpp, super.key});

  /// zxing-cpp si vrai, zxing2 sinon.
  final bool zxingCpp;

  @override
  State<QrCameraTrialScreen> createState() => _QrCameraTrialScreenState();
}

class _QrCameraTrialScreenState extends State<QrCameraTrialScreen> {
  CameraController? _controller;
  QrEngine? _engine;
  String? _problem;
  final _clock = Stopwatch();
  final _times = <double>[];
  int _received = 0;
  bool _busy = false;
  String? _text;
  double? _foundAfterMs;
  String _size = '';

  // Diagnostic : ce que reçoit vraiment le lecteur.
  String _frameInfo = '';
  ui.Image? _thumb;
  final _thumbClock = Stopwatch()..start();
  String? _photo;
  bool _takingPhoto = false;

  String get _name => widget.zxingCpp ? 'zxing-cpp' : 'zxing2';

  @override
  void initState() {
    super.initState();
    unawaited(_start());
  }

  Future<void> _start() async {
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        setState(() => _problem = 'Aucune caméra trouvée.');
        return;
      }
      final back = cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      );
      final controller = CameraController(
        back,
        ResolutionPreset.high,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.yuv420,
      );
      await controller.initialize();
      _engine = widget.zxingCpp
          ? ZxingCppEngine(camera: true)
          : await Zxing2Engine.start(invert: false);
      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() => _controller = controller);
      await _scan();
    } on CameraException catch (e) {
      if (mounted) {
        setState(
          () => _problem = e.code.contains('Denied')
              ? 'Accès à la caméra refusé.'
              : 'Caméra indisponible (${e.code}).',
        );
      }
    }
  }

  Future<void> _scan() async {
    final controller = _controller;
    if (controller == null) return;
    setState(() {
      _times.clear();
      _received = 0;
      _text = null;
      _foundAfterMs = null;
    });
    _clock
      ..reset()
      ..start();
    await controller.startImageStream(_onFrame);
  }

  void _onFrame(CameraImage frame) {
    _received++;
    final engine = _engine;
    if (_busy || _text != null || engine == null) return;
    _busy = true;
    final y = frame.planes.first;
    _size = '${frame.width}×${frame.height}';
    // Copie : la caméra réutilise son tampon.
    final image = Luminance(
      Uint8List.fromList(y.bytes),
      frame.width,
      frame.height,
      rowStride: y.bytesPerRow,
    );
    final (mean, contrast) = lumaStats(image);
    _frameInfo =
        '${frame.format.group.name} (${frame.format.raw}), '
        '${frame.planes.length} plans, ${y.bytes.length} octets, '
        '${y.bytesPerRow} octets/ligne, pas ${y.bytesPerPixel}, '
        'luminosité ${mean.round()}, contraste ${contrast.round()}';
    if (_thumbClock.elapsedMilliseconds > 700) {
      _thumbClock.reset();
      unawaited(
        thumbnailOf(image).then((thumb) {
          if (!mounted) return thumb.dispose();
          setState(() {
            _thumb?.dispose();
            _thumb = thumb;
          });
        }),
      );
    }
    final watch = Stopwatch()..start();
    unawaited(
      engine.read(image).then((text) async {
        watch.stop();
        _busy = false;
        if (!mounted) return;
        final found =
            text != null && !text.startsWith(Zxing2Engine.errorPrefix);
        setState(() {
          _times.add(watch.elapsedMicroseconds / 1000);
          if (found && _text == null) {
            _text = text;
            _foundAfterMs = _clock.elapsedMicroseconds / 1000;
          }
        });
        if (found) {
          _clock.stop();
          await _controller?.stopImageStream();
        }
      }),
    );
  }

  /// Prend une vraie photo et la lit : si la photo est lue et pas les
  /// images de la caméra, le problème vient du flux d'images.
  Future<void> _takePhoto() async {
    final controller = _controller;
    final engine = _engine;
    if (controller == null || engine == null || _takingPhoto) return;
    setState(() => _takingPhoto = true);
    try {
      if (controller.value.isStreamingImages) {
        await controller.stopImageStream();
      }
      final file = await controller.takePicture();
      final bytes = await file.readAsBytes();
      await File(file.path).delete();
      final image = await decodeLuminance(bytes, maxSide: 1600);
      final watch = Stopwatch()..start();
      final text = await engine.read(image);
      final read = text == null || text.startsWith(Zxing2Engine.errorPrefix)
          ? 'rien lu'
          : 'lu';
      if (!mounted) return;
      setState(
        () => _photo =
            'photo ${image.width}×${image.height} : $read en '
            '${watch.elapsedMilliseconds} ms',
      );
      if (_text == null) await controller.startImageStream(_onFrame);
    } on CameraException catch (e) {
      if (mounted) setState(() => _photo = 'photo impossible (${e.code})');
    } finally {
      if (mounted) setState(() => _takingPhoto = false);
    }
  }

  String get _summary {
    final found = _foundAfterMs;
    final average = _times.isEmpty
        ? '–'
        : (_times.reduce((a, b) => a + b) / _times.length).toStringAsFixed(0);
    final read = found == null
        ? 'rien lu'
        : 'lu en ${(found / 1000).toStringAsFixed(1)} s';
    final middle = median(_times).toStringAsFixed(0);
    final first =
        '$_name, trame $_size : $read, ${_times.length} images analysées '
        'sur $_received reçues, $average ms en moyenne, médiane $middle ms';
    return [
      first,
      if (_frameInfo.isNotEmpty) '  image reçue : $_frameInfo',
      if (_photo case final photo?) '  $photo',
    ].join('\n');
  }

  @override
  void dispose() {
    _thumb?.dispose();
    unawaited(_controller?.dispose());
    unawaited(_engine?.close());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final controller = _controller;
    final text = _text;
    return Scaffold(
      appBar: AppBar(title: Text('Caméra avec $_name')),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: switch ((_problem, controller)) {
                (final String problem, _) => Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(problem, style: theme.textTheme.titleMedium),
                  ),
                ),
                (null, null) => const Center(
                  child: CircularProgressIndicator(),
                ),
                (null, final CameraController c) => Stack(
                  children: [
                    Center(child: CameraPreview(c)),
                    if (_thumb case final thumb?)
                      Positioned(
                        left: 8,
                        top: 8,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            border: Border.all(color: Colors.white, width: 2),
                          ),
                          child: Column(
                            children: [
                              RawImage(image: thumb),
                              const ColoredBox(
                                color: Colors.black54,
                                child: Padding(
                                  padding: EdgeInsets.all(2),
                                  child: Text(
                                    'Ce que reçoit le lecteur',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 11,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              },
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(_summary, style: theme.textTheme.bodySmall),
                  if (text != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Texte lu (jamais ouvert) : $text',
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyLarge,
                    ),
                  ],
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: text == null ? null : _scan,
                          child: const Text('Recommencer'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: controller == null || _takingPhoto
                              ? null
                              : _takePhoto,
                          child: const Text('Photo'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton(
                          onPressed: () => Navigator.of(context).pop(_summary),
                          child: const Text('Terminer'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
