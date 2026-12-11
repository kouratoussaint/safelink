import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/core/icons/duo_icon.dart';
import 'package:safelink/core/icons/safe_icons.dart';
import 'package:safelink/core/theme/lumiere_tokens.dart';
import 'package:safelink/core/web/browser.dart';
import 'package:safelink/core/widgets/top_toast.dart';
import 'package:safelink/features/capture/capture_reader.dart';
import 'package:safelink/features/scanner/scanner_screen.dart';
import 'package:safelink/l10n/generated/app_localizations.dart';

/// Choix d'une photo dans le navigateur ; remplacé dans les tests.
typedef WebPhotoPicker = Future<PickedFile?> Function({required bool camera});

/// Choix d'une photo pour le scanner du site.
final Provider<WebPhotoPicker> webPhotoPickerProvider = Provider(
  (ref) =>
      ({required camera}) => browserPickFile('image/*', camera: camera),
);

/// Scanner de SafeLink Web (lot W3) : le navigateur ne donne pas la caméra
/// en continu de façon fiable sur tous les iPhone ; on prend le QR code en
/// photo (appareil photo du téléphone), puis zxing-cpp le lit dans la page.
/// Rien n'est envoyé.
class WebScannerView extends ConsumerStatefulWidget {
  const new({required this.onRead, required this.onClose, super.key});

  final QrReadHandler onRead;
  final VoidCallback onClose;

  @override
  ConsumerState<WebScannerView> createState() => _WebScannerViewState();
}

class _WebScannerViewState extends ConsumerState<WebScannerView> {
  bool _reading = false;

  Future<void> _take({required bool camera}) async {
    final l10n = AppLocalizations.of(context);
    final toaster = Toaster.of(context);
    final file = await ref.read(webPhotoPickerProvider)(camera: camera);
    if (file == null || !mounted) return;
    setState(() => _reading = true);
    String? text;
    try {
      text = await ref.read(captureQrReaderProvider)(file.bytes);
    } on Object {
      text = null;
    }
    if (!mounted) return;
    setState(() => _reading = false);
    if (text == null || text.trim().isEmpty) {
      toaster
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(l10n.scannerWebNone)));
      return;
    }
    await widget.onRead(text);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final t = LumiereTokens.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.scannerTitle),
        leading: IconButton(
          tooltip: l10n.scannerClose,
          icon: const Icon(SafeIcons.close),
          onPressed: widget.onClose,
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          children: [
            Center(
              child: ExcludeSemantics(
                child: Container(
                  width: 96,
                  height: 96,
                  decoration: BoxDecoration(
                    color: t.accentSoft,
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: DuoIcon(SafeIcons.qrCode, color: t.accent, size: 52),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Semantics(
              header: true,
              child: Text(
                l10n.scannerWebTitle,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              l10n.scannerWebBody,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyLarge?.copyWith(color: t.muted),
            ),
            const SizedBox(height: 24),
            if (_reading) ...[
              const Center(child: CircularProgressIndicator()),
              const SizedBox(height: 12),
              Text(l10n.scannerWebReading, textAlign: TextAlign.center),
            ] else ...[
              FilledButton.icon(
                icon: const Icon(SafeIcons.camera),
                label: Text(l10n.scannerWebCamera),
                onPressed: () => unawaited(_take(camera: true)),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                icon: const Icon(SafeIcons.photoLibrary),
                label: Text(l10n.scannerWebGallery),
                onPressed: () => unawaited(_take(camera: false)),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
