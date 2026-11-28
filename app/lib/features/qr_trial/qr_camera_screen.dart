import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:camera/camera.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/features/qr_trial/qr_bench.dart';
import 'package:safelink/features/qr_trial/qr_engines.dart';
import 'package:safelink/features/qr_trial/qr_image.dart';

// Essai de la caméra (issue #27). Le texte lu n'est jamais ouvert ni
// envoyé.

/// Lecteurs essayés devant la caméra.
enum QrCameraMode {
  /// zxing-cpp seul.
  zxingCpp,

  /// zxing2 seul.
  zxing2,

  /// Les deux sur les mêmes images : seule comparaison juste, la distance,
  /// la netteté et la lumière étant les mêmes pour les deux.
  both,
}

/// Vise un QR code et mesure le ou les lecteurs choisis.
class QrCameraTrialScreen extends StatefulWidget {
  const new({required this.mode, super.key});

  /// Lecteurs essayés.
  final QrCameraMode mode;

  @override
  State<QrCameraTrialScreen> createState() => _QrCameraTrialScreenState();
}

/// Un lecteur et ses mesures.
class _Lane {
  new(this.engine);

  final QrEngine engine;
  final times = <double>[];
  bool busy = false;
  double? foundAfterMs;

  bool get found => foundAfterMs != null;

  void reset() {
    times.clear();
    foundAfterMs = null;
  }
}

class _QrCameraTrialScreenState extends State<QrCameraTrialScreen> {
  CameraController? _controller;
  final _lanes = <_Lane>[];
  String? _problem;
  final _clock = Stopwatch();
  int _received = 0;
  String? _text;
  String _size = '';

  // Diagnostic : ce que reçoit vraiment le lecteur.
  String _frameInfo = '';
  ui.Image? _thumb;
  final _thumbClock = Stopwatch()..start();
  final _photos = <String>[];
  bool _takingPhoto = false;

  bool get _allFound => _lanes.isNotEmpty && _lanes.every((l) => l.found);

  String get _title => switch (widget.mode) {
    QrCameraMode.zxingCpp => 'Caméra avec zxing-cpp',
    QrCameraMode.zxing2 => 'Caméra avec zxing2',
    QrCameraMode.both => 'Les deux lecteurs',
  };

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
      if (widget.mode != QrCameraMode.zxing2) {
        _lanes.add(_Lane(ZxingCppEngine(camera: true)));
      }
      if (widget.mode != QrCameraMode.zxingCpp) {
        _lanes.add(_Lane(await Zxing2Engine.start(invert: false)));
      }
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
      for (final lane in _lanes) {
        lane.reset();
      }
      _received = 0;
      _text = null;
    });
    _clock
      ..reset()
      ..start();
    if (!controller.value.isStreamingImages) {
      await controller.startImageStream(_onFrame);
    }
  }

  void _onFrame(CameraImage frame) {
    _received++;
    final idle = [
      for (final lane in _lanes)
        if (!lane.busy && !lane.found) lane,
    ];
    if (idle.isEmpty) return;
    final y = frame.planes.first;
    _size = '${frame.width}×${frame.height}';
    // Copie : la caméra réutilise son tampon. La même image va à chaque
    // lecteur libre.
    final image = Luminance(
      Uint8List.fromList(y.bytes),
      frame.width,
      frame.height,
      rowStride: y.bytesPerRow,
    );
    final (mean, contrast) = lumaStats(image);
    _frameInfo =
        '${frame.format.group.name} (${frame.format.raw}), '
        '${y.bytes.length} octets, ${y.bytesPerRow} octets/ligne, '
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
    for (final lane in idle) {
      lane.busy = true;
      final watch = Stopwatch()..start();
      unawaited(
        lane.engine.read(image).then((text) async {
          watch.stop();
          lane.busy = false;
          if (!mounted) return;
          final found =
              text != null && !text.startsWith(Zxing2Engine.errorPrefix);
          setState(() {
            lane.times.add(watch.elapsedMicroseconds / 1000);
            if (found && !lane.found) {
              lane.foundAfterMs = _clock.elapsedMicroseconds / 1000;
              _text ??= text;
            }
          });
          if (_allFound && (_controller?.value.isStreamingImages ?? false)) {
            _clock.stop();
            await _controller?.stopImageStream();
          }
        }),
      );
    }
  }

  /// Prend une vraie photo et la lit avec chaque lecteur.
  Future<void> _takePhoto() async {
    final controller = _controller;
    if (controller == null || _takingPhoto) return;
    setState(() => _takingPhoto = true);
    try {
      if (controller.value.isStreamingImages) {
        await controller.stopImageStream();
      }
      final file = await controller.takePicture();
      final bytes = await file.readAsBytes();
      await File(file.path).delete();
      final image = await decodeLuminance(bytes, maxSide: 1600);
      final parts = <String>[];
      for (final lane in _lanes) {
        final watch = Stopwatch()..start();
        final text = await lane.engine.read(image);
        final read = text == null || text.startsWith(Zxing2Engine.errorPrefix)
            ? 'rien lu'
            : 'lu';
        parts.add(
          '${lane.engine.name} $read en ${watch.elapsedMilliseconds} ms',
        );
      }
      if (!mounted) return;
      setState(
        () => _photos.add(
          'photo ${image.width}×${image.height} : ${parts.join(' ; ')}',
        ),
      );
      if (!_allFound) await controller.startImageStream(_onFrame);
    } on CameraException catch (e) {
      if (mounted) setState(() => _photos.add('photo impossible (${e.code})'));
    } finally {
      if (mounted) setState(() => _takingPhoto = false);
    }
  }

  String _laneSummary(_Lane lane) {
    final found = lane.foundAfterMs;
    final times = lane.times;
    final average = times.isEmpty
        ? '–'
        : (times.reduce((a, b) => a + b) / times.length).toStringAsFixed(0);
    final read = found == null
        ? 'rien lu'
        : 'lu en ${(found / 1000).toStringAsFixed(1)} s';
    final middle = median(times).toStringAsFixed(0);
    return '${lane.engine.name}, trame $_size : $read, ${times.length} '
        'images analysées sur $_received reçues, $average ms en moyenne, '
        'médiane $middle ms';
  }

  String get _summary => [
    if (widget.mode == QrCameraMode.both) 'Mêmes images pour les deux :',
    for (final lane in _lanes) _laneSummary(lane),
    if (_frameInfo.isNotEmpty) '  image reçue : $_frameInfo',
    for (final photo in _photos) '  $photo',
  ].join('\n');

  @override
  void dispose() {
    _thumb?.dispose();
    unawaited(_controller?.dispose());
    for (final lane in _lanes) {
      unawaited(lane.engine.close());
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final controller = _controller;
    final text = _text;
    return Scaffold(
      appBar: AppBar(title: Text(_title)),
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
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium,
                    ),
                  ],
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: controller == null ? null : _scan,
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
                      const SizedBox(width: 8),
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
