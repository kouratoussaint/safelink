import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_zxing/flutter_zxing.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/app/routes.dart';
import 'package:safelink/core/icons/safe_icons.dart';
import 'package:safelink/core/theme/app_theme.dart';
import 'package:safelink/core/theme/safelink_colors.dart';
import 'package:safelink/features/results/reason_tiles.dart';
import 'package:safelink/features/scanner/qr_payload.dart';
import 'package:safelink/features/scanner/web_scanner_view.dart';
import 'package:safelink/features/share/shared_content.dart';
import 'package:safelink/features/share/shortcuts.dart';
import 'package:safelink/l10n/generated/app_localizations.dart';

/// Reçoit le texte d'un QR code ; renvoie `true` pour continuer à scanner.
typedef QrReadHandler = Future<bool> Function(String text);

/// Construit la vue caméra qui lit les QR codes.
typedef QrScannerViewBuilder = Widget Function({
  required QrReadHandler onRead,
  required VoidCallback onClose,
  required VoidCallback onOpenSettings,
});

/// Vue caméra du scanner ; remplacée dans les tests (pas de caméra).
final qrScannerViewProvider = Provider<QrScannerViewBuilder>(
  (ref) => kIsWeb ? _webView : _zxingView,
);

Widget _webView({
  required QrReadHandler onRead,
  required VoidCallback onClose,
  required VoidCallback onOpenSettings,
}) => WebScannerView(onRead: onRead, onClose: onClose);

Widget _zxingView({
  required QrReadHandler onRead,
  required VoidCallback onClose,
  required VoidCallback onOpenSettings,
}) => ZxingScannerView(
  onRead: onRead,
  onClose: onClose,
  onOpenSettings: onOpenSettings,
);

/// Scanner de QR code (ADR 0003).
///
/// La caméra n'est demandée qu'ici. Le texte lu n'est jamais ouvert : il
/// est vérifié comme un texte partagé (un lien seul est analysé tout de
/// suite, un texte comme un message, plusieurs liens laissent choisir).
/// Un réseau Wi-Fi ou un code vide sont expliqués, puis le scan reprend.
class ScannerScreen extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final view = ref.watch(qrScannerViewProvider);
    return Scaffold(
      backgroundColor: Colors.black,
      body: view(
        onRead: (text) => _onRead(context, text),
        onClose: () => _close(context),
        onOpenSettings: () =>
            unawaited(ref.read(shortcutsProvider).openAppSettings()),
      ),
    );
  }

  static void _close(BuildContext context) {
    final router = GoRouter.of(context);
    if (router.canPop()) {
      router.pop();
    } else {
      router.go(AppRoutes.home);
    }
  }

  static Future<bool> _onRead(BuildContext context, String text) async {
    switch (QrPayload.of(text)) {
      case QrToCheck(:final text):
        final router = GoRouter.of(context);
        switch (planShare(SharedText(text, origin: ShareOrigin.qr))) {
          case AnalyzeShared(:final request):
            router.go(AppRoutes.analysis, extra: request);
          case final plan:
            router.go(AppRoutes.share, extra: plan);
        }
        return false;
      case final QrWifi wifi:
        return await _explain(context, wifi);
      case final QrEmpty empty:
        return await _explain(context, empty);
    }
  }

  /// Explique un contenu qui n'est pas vérifié ; `true` pour scanner un
  /// autre code.
  static Future<bool> _explain(BuildContext context, QrPayload payload) async {
    final again = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      // Grands caractères : la fiche défile au lieu de déborder.
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => _ExplainSheet(payload: payload),
    );
    if (again ?? false) return true;
    if (context.mounted) _close(context);
    return false;
  }
}

class _ExplainSheet extends StatelessWidget {
  const new({required this.payload});

  final QrPayload payload;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = SafeLinkColors.of(context);
    final (icon, title, lines) = switch (payload) {
      QrWifi(:final network) => (
        SafeIcons.wifi,
        l10n.scannerWifiTitle,
        [
          if (network == null)
            l10n.scannerWifiUnnamed
          else
            l10n.scannerWifiNamed(network),
          l10n.scannerWifiAdvice,
        ],
      ),
      _ => (SafeIcons.qrCode, l10n.scannerEmptyTitle, [l10n.scannerEmptyBody]),
    };
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: PictoBadge(icon: icon, color: colors.info),
            ),
            const SizedBox(height: 12),
            Text(
              title,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleLarge,
            ),
            for (final line in lines) ...[
              const SizedBox(height: 8),
              Text(
                line,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyLarge,
              ),
            ],
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: () => Navigator.of(context).pop(true),
              icon: const Icon(SafeIcons.qrCode),
              label: Text(l10n.scannerAgain),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(l10n.scannerClose),
            ),
          ],
        ),
      ),
    );
  }
}

/// Caméra et lecture par zxing-cpp (`flutter_zxing`) : QR codes seulement,
/// lampe, zoom, mise au point au toucher et photo de la galerie (sélecteur
/// de photos du système, sans permission). Pas de fiche de résultat de la
/// bibliothèque : elle proposerait d'ouvrir le lien.
class ZxingScannerView extends StatefulWidget {
  const new({
    required this.onRead,
    required this.onClose,
    required this.onOpenSettings,
    super.key,
  });

  final QrReadHandler onRead;
  final VoidCallback onClose;
  final VoidCallback onOpenSettings;

  @override
  State<ZxingScannerView> createState() => _ZxingScannerViewState();
}

class _ZxingScannerViewState extends State<ZxingScannerView> {
  ScannerTemplate? _template;
  ScannerController? _controller;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_template != null) return;
    final l10n = AppLocalizations.of(context);
    final template = ScannerTemplate.minimal(
      theme: ScannerTheme(
        accent: Theme.of(context).colorScheme.primary,
        fontFamily: AppTheme.bodyFont,
      ),
      formats: const {BarcodeFormat.qrCode},
      title: l10n.scannerTitle,
      hint: l10n.scannerHint,
      onClose: widget.onClose,
      onOpenSettings: widget.onOpenSettings,
      switchCameraButton: false,
      showResult: false,
    );
    _template = template;
    _controller = ScannerController.fromTemplate(template);
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    final keepScanning = await widget.onRead(capture.barcode.text);
    if (keepScanning && mounted) await _controller?.resume();
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => BarcodeScanner(
    controller: _controller,
    template: _template,
    onDetect: (capture) => unawaited(_onDetect(capture)),
    onOpenSettings: widget.onOpenSettings,
  );
}
