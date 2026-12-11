import 'dart:typed_data';

/// Agent utilisateur du navigateur ; vide hors du web.
String browserUserAgent() => '';

/// Points de contact simultanés de l'écran (0 hors du web).
int browserTouchPoints() => 0;

/// Vrai si le site est ouvert depuis son icône (appli installée).
bool browserStandalone() => false;

/// Ouvre [url] dans un nouvel onglet ; faux hors du web.
bool browserOpen(String url) => false;

/// Remplace la page par [url] (`mailto:`, `tel:`) ; faux hors du web.
bool browserNavigate(String url) => false;

/// Débloque la lecture des sons sur iPhone, au premier toucher.
void browserPrimeAudio() {}

/// Lit [urls] l'un après l'autre ; faux en cas d'erreur ou d'arrêt.
Future<bool> browserPlay(List<String> urls) async => false;

/// Interrompt la lecture.
void browserStopAudio() {}

/// Ouvre le menu de partage du système ; faux s'il n'existe pas ou a été
/// fermé.
Future<bool> browserShare({
  String? text,
  String? title,
  Uint8List? fileBytes,
  String? fileName,
  String? fileType,
}) async => false;

/// Télécharge [bytes] sous le nom [name] ; faux hors du web.
bool browserDownload(Uint8List bytes, String name, String type) => false;

/// Fichier choisi dans le navigateur.
typedef PickedFile = ({String name, String type, Uint8List bytes});

/// Sélecteur de fichiers du navigateur ([camera] : appareil photo d'un
/// téléphone) ; `null` si rien n'est choisi ou hors du web.
Future<PickedFile?> browserPickFile(
  String accept, {
  bool camera = false,
}) async => null;

/// Texte d'une image lu par tesseract.js (même format que le canal Android
/// des captures) ; `null` hors du web ou en cas d'échec.
Future<Map<Object?, Object?>?> browserReadImage(Uint8List bytes) async => null;

/// Contenu du QR code d'une image, lu par zxing-wasm ; `null` s'il n'y en a
/// pas ou hors du web.
Future<String?> browserReadQr(Uint8List bytes) async => null;
