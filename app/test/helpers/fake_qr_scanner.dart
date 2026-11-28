import 'package:material_ui/material_ui.dart';
import 'package:safelink/features/scanner/scanner_screen.dart';

/// Caméra simulée du scanner : le test « lit » un code avec [read].
class FakeQrScanner {
  late QrReadHandler _onRead;
  late VoidCallback _onClose;
  late VoidCallback _onOpenSettings;

  /// Nombre de reprises du scan (après une explication).
  int resumes = 0;

  /// Vue à la place de la caméra.
  Widget build({
    required QrReadHandler onRead,
    required VoidCallback onClose,
    required VoidCallback onOpenSettings,
  }) {
    _onRead = onRead;
    _onClose = onClose;
    _onOpenSettings = onOpenSettings;
    return const ColoredBox(
      color: Colors.black,
      child: Center(
        child: Text('Caméra simulée', style: TextStyle(color: Colors.white)),
      ),
    );
  }

  /// Le code [text] est lu ; `true` si le scan reprend ensuite.
  Future<bool> read(String text) async {
    final keepScanning = await _onRead(text);
    if (keepScanning) resumes++;
    return keepScanning;
  }

  /// Croix de fermeture.
  void close() => _onClose();

  /// « Ouvrir les réglages » après un refus de la caméra.
  void openSettings() => _onOpenSettings();
}
