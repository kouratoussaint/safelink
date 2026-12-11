import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

/// Agent utilisateur du navigateur.
String browserUserAgent() => web.window.navigator.userAgent;

/// Points de contact simultanés de l'écran (iPad présenté comme un Mac).
int browserTouchPoints() => web.window.navigator.maxTouchPoints;

/// Vrai si le site est ouvert depuis son icône (appli installée) : Safari
/// le dit par `navigator.standalone`, les autres par le mode d'affichage.
bool browserStandalone() {
  final navigator = web.window.navigator as JSObject;
  final ios = navigator.getProperty<JSAny?>('standalone'.toJS);
  if (ios != null && ios.isA<JSBoolean>() && (ios as JSBoolean).toDart) {
    return true;
  }
  return web.window.matchMedia('(display-mode: standalone)').matches;
}

/// Ouvre [url] dans un nouvel onglet, sans lien avec SafeLink.
bool browserOpen(String url) {
  web.window.open(url, '_blank', 'noopener');
  return true;
}

/// Remplace la page par [url] (`mailto:`, `tel:`) : le système ouvre
/// l'appli d'e-mail ou le téléphone, SafeLink reste ouvert.
bool browserNavigate(String url) {
  web.window.location.href = url;
  return true;
}

/// Lecteur partagé : sur iPhone, un lecteur débloqué par un toucher peut
/// ensuite jouer sans nouveau toucher.
final web.HTMLAudioElement _audio = web.HTMLAudioElement()..preload = 'auto';

bool _primed = false;
int _generation = 0;

/// Son vide (WAV de 44 octets) joué au premier toucher pour débloquer la
/// lecture sur iPhone.
const _silence =
    'data:audio/wav;base64,UklGRiQAAABXQVZFZm10IBAAAAABAAEAQB8AAEAfAAABAAgAZGF0YQAAAAA=';

/// Débloque la lecture au premier toucher de l'écran (Safari n'accepte un
/// son que pendant un geste de l'utilisateur).
void browserPrimeAudio() {
  if (_primed) return;
  _primed = true;
  late final JSFunction listener;
  listener = ((web.Event _) {
    web.document.removeEventListener('pointerdown', listener, true.toJS);
    if (_audio.src.isNotEmpty) return;
    _audio.src = _silence;
    unawaited(_audio.play().toDart.then((_) {}, onError: (Object _) {}));
  }).toJS;
  web.document.addEventListener('pointerdown', listener, true.toJS);
}

/// Lit [urls] l'un après l'autre ; faux en cas d'erreur ou d'arrêt.
Future<bool> browserPlay(List<String> urls) async {
  final generation = ++_generation;
  for (final url in urls) {
    if (generation != _generation) return false;
    _audio.src = url;
    final ended = Completer<bool>();
    final onEnded = web.EventStreamProviders.endedEvent
        .forTarget(_audio)
        .listen((_) => ended.complete(true));
    final onError = web.EventStreamProviders.errorEvent
        .forTarget(_audio)
        .listen((_) {
          if (!ended.isCompleted) ended.complete(false);
        });
    try {
      await _audio.play().toDart;
      final ok = await ended.future.timeout(
        const Duration(seconds: 30),
        onTimeout: () => false,
      );
      if (!ok) return false;
    } on Object {
      return false;
    } finally {
      await onEnded.cancel();
      await onError.cancel();
    }
  }
  return generation == _generation;
}

/// Interrompt la lecture.
void browserStopAudio() {
  _generation++;
  _audio.pause();
}

/// Ouvre le menu de partage du système (Web Share) ; faux s'il n'existe pas
/// ou a été fermé.
Future<bool> browserShare({
  String? text,
  String? title,
  Uint8List? fileBytes,
  String? fileName,
  String? fileType,
}) async {
  final navigator = web.window.navigator as JSObject;
  if (!navigator.has('share')) return false;
  final web.ShareData data;
  if (fileBytes != null) {
    final file = web.File(
      [fileBytes.toJS].toJS,
      fileName ?? 'safelink',
      web.FilePropertyBag(type: fileType ?? 'application/octet-stream'),
    );
    data = web.ShareData(files: [file].toJS);
    if (text != null) data.text = text;
    if (!web.window.navigator.canShare(data)) return false;
  } else {
    data = web.ShareData(text: text ?? '');
    if (title != null) data.title = title;
  }
  try {
    await web.window.navigator.share(data).toDart;
    return true;
  } on Object {
    // Menu fermé par l'utilisateur, ou partage refusé.
    return false;
  }
}

/// Télécharge [bytes] sous le nom [name].
bool browserDownload(Uint8List bytes, String name, String type) {
  final blob = web.Blob([bytes.toJS].toJS, web.BlobPropertyBag(type: type));
  final url = web.URL.createObjectURL(blob);
  final link = web.HTMLAnchorElement()
    ..href = url
    ..download = name;
  web.document.body?.append(link);
  link
    ..click()
    ..remove();
  Timer(const Duration(seconds: 30), () => web.URL.revokeObjectURL(url));
  return true;
}

/// Fichier choisi dans le navigateur.
typedef PickedFile = ({String name, String type, Uint8List bytes});

@JS('safelinkPickFile')
external JSPromise<JSAny?> _pickFile(JSString accept, JSBoolean camera);

@JS('safelinkReadImage')
external JSPromise<JSAny?> _readImage(JSUint8Array bytes);

@JS('safelinkReadQr')
external JSPromise<JSAny?> _readQr(JSUint8Array bytes);

bool _ready(String name) => web.window.has(name);

/// Sélecteur de fichiers du navigateur ([camera] : appareil photo d'un
/// téléphone) ; `null` si rien n'est choisi.
Future<PickedFile?> browserPickFile(
  String accept, {
  bool camera = false,
}) async {
  if (!_ready('safelinkPickFile')) return null;
  try {
    final raw = await _pickFile(accept.toJS, camera.toJS).toDart;
    if (raw == null || !raw.isA<JSObject>()) return null;
    final file = raw as JSObject;
    final bytes = file.getProperty<JSUint8Array>('bytes'.toJS).toDart;
    return (
      name: file.getProperty<JSString?>('name'.toJS)?.toDart ?? '',
      type: file.getProperty<JSString?>('type'.toJS)?.toDart ?? '',
      bytes: bytes,
    );
  } on Object {
    return null;
  }
}

/// Texte d'une image lu par tesseract.js (même format que le canal Android
/// des captures) ; `null` en cas d'échec.
Future<Map<Object?, Object?>?> browserReadImage(Uint8List bytes) async {
  if (!_ready('safelinkReadImage')) return null;
  try {
    final raw = await _readImage(bytes.toJS).toDart;
    final value = raw.dartify();
    return value is Map ? _integers(value) : null;
  } on Object {
    return null;
  }
}

/// Contenu du QR code d'une image, lu par zxing-wasm ; `null` s'il n'y en a
/// pas.
Future<String?> browserReadQr(Uint8List bytes) async {
  if (!_ready('safelinkReadQr')) return null;
  try {
    final raw = await _readQr(bytes.toJS).toDart;
    return raw != null && raw.isA<JSString>() ? (raw as JSString).toDart : null;
  } on Object {
    return null;
  }
}

/// Les nombres de JavaScript arrivent en `double` : ceux qui sont entiers
/// redeviennent des `int`, comme les réponses du canal Android.
Map<Object?, Object?> _integers(Map<Object?, Object?> map) => {
  for (final entry in map.entries) entry.key: _integer(entry.value),
};

Object? _integer(Object? value) => switch (value) {
  final double d when d == d.roundToDouble() => d.toInt(),
  final Map<Object?, Object?> m => _integers(m),
  final List<Object?> l => [for (final v in l) _integer(v)],
  _ => value,
};
