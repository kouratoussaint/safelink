import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/core/icons/duo_icon.dart';
import 'package:safelink/core/icons/safe_icons.dart';
import 'package:safelink/core/theme/lumiere_tokens.dart';
import 'package:safelink/core/theme/safelink_colors.dart';
import 'package:safelink/core/web/browser.dart';
import 'package:safelink/core/widgets/surfaces.dart';
import 'package:safelink/core/widgets/top_toast.dart';
import 'package:safelink/features/install/install_offer.dart';
import 'package:safelink/features/results/listen_button.dart';
import 'package:safelink/features/results/reason_tiles.dart';
import 'package:safelink/l10n/generated/app_localizations.dart';

/// Ouvre une adresse hors de SafeLink (fiche Play Store) ; remplacé dans
/// les tests.
final Provider<bool Function(Uri)> installOpenerProvider = Provider(
  (ref) =>
      (uri) => browserOpen(uri.toString()),
);

/// Adresse du site à recopier dans Safari ; remplacée dans les tests.
final Provider<String> siteAddressProvider = Provider(
  (ref) => Uri.base.removeFragment().toString(),
);

/// Propose d'installer SafeLink à chaque ouverture du site, tant qu'il
/// n'est pas installé (choix du porteur, 11/12/2026) : sur iPhone, le guide
/// « Sur l'écran d'accueil » ; sur Android, l'appli du Play Store.
class InstallPrompt extends ConsumerStatefulWidget {
  const new({required this.child, super.key});

  final Widget child;

  @override
  ConsumerState<InstallPrompt> createState() => _InstallPromptState();
}

class _InstallPromptState extends ConsumerState<InstallPrompt> {
  /// Une seule proposition par ouverture du site.
  static bool _asked = false;

  @visibleForTesting
  static void reset() => _asked = false;

  @override
  void initState() {
    super.initState();
    if (_asked) return;
    final offer = ref.read(installOfferProvider);
    if (offer == InstallOffer.none) return;
    _asked = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(showInstallSheet(context, offer));
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Pour les tests : chaque application lancée peut reproposer le guide.
@visibleForTesting
void resetInstallPrompt() => _InstallPromptState.reset();

/// Feuille d'installation adaptée à [offer].
Future<void> showInstallSheet(BuildContext context, InstallOffer offer) =>
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => InstallSheet(offer: offer),
    );

/// Guide d'installation (iPhone) ou proposition du Play Store (Android).
class InstallSheet extends ConsumerWidget {
  const new({required this.offer, super.key});

  final InstallOffer offer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = SafeLinkColors.of(context);
    final t = LumiereTokens.of(context);
    final (
      IconData icon,
      String title,
      String body,
      String speech,
    ) = switch (offer) {
      InstallOffer.androidApp => (
        SafeIcons.playStore,
        l10n.installAndroidTitle,
        l10n.installAndroidBody,
        l10n.installAndroidSpeech,
      ),
      InstallOffer.iphoneOtherBrowser => (
        SafeIcons.safari,
        l10n.installSafariTitle,
        l10n.installSafariBody,
        l10n.installSafariSpeech,
      ),
      _ => (
        SafeIcons.addToHome,
        l10n.installTitle,
        l10n.installBody,
        l10n.installSpeech,
      ),
    };
    final steps = switch (offer) {
      InstallOffer.iphoneSafari => [
        _Step(
          1,
          SafeIcons.iosShare,
          l10n.installStepShare,
          l10n.installStepShareHint,
        ),
        _Step(
          2,
          SafeIcons.addToHome,
          l10n.installStepAdd,
          l10n.installStepAddHint,
        ),
        _Step(
          3,
          SafeIcons.checkCircle,
          l10n.installStepConfirm,
          l10n.installStepConfirmHint,
        ),
      ],
      InstallOffer.iphoneOtherBrowser => [
        _Step(1, SafeIcons.copy, l10n.installSafariStepCopy, null),
        _Step(2, SafeIcons.safari, l10n.installSafariStepOpen, null),
        _Step(3, SafeIcons.addToHome, l10n.installSafariStepFollow, null),
      ],
      _ => const <_Step>[],
    };
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: ExcludeSemantics(
                child: Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: t.accentSoft,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: DuoIcon(icon, color: t.accent, size: 34),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Semantics(
              header: true,
              child: Text(
                title,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                  height: 1.25,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              body,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyLarge?.copyWith(
                color: colors.textSecondary,
              ),
            ),
            const SizedBox(height: 12),
            Center(child: ListenButton(text: speech)),
            if (steps.isNotEmpty) ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.symmetric(vertical: 4),
                decoration: BoxDecoration(
                  color: t.tile,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: t.stroke),
                ),
                child: Column(children: steps),
              ),
            ],
            const SizedBox(height: 18),
            ..._actions(context, ref, l10n),
          ],
        ),
      ),
    );
  }

  List<Widget> _actions(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l10n,
  ) {
    void close() => Navigator.of(context).pop();
    switch (offer) {
      case InstallOffer.androidApp:
        return [
          FilledButton.icon(
            icon: const Icon(SafeIcons.playStore),
            label: Text(l10n.installAndroidButton),
            onPressed: () {
              final opened = ref.read(installOpenerProvider)(playStorePage);
              if (!opened) {
                Toaster.of(context)
                  ..hideCurrentSnackBar()
                  ..showSnackBar(
                    SnackBar(content: Text(l10n.installOpenFailed)),
                  );
                return;
              }
              close();
            },
          ),
          const SizedBox(height: 8),
          TextButton(onPressed: close, child: Text(l10n.installAndroidLater)),
        ];
      case InstallOffer.iphoneOtherBrowser:
        return [
          FilledButton.icon(
            icon: const Icon(SafeIcons.copy),
            label: Text(l10n.installCopy),
            onPressed: () async {
              final toaster = Toaster.of(context);
              await Clipboard.setData(
                ClipboardData(text: ref.read(siteAddressProvider)),
              );
              toaster
                ..hideCurrentSnackBar()
                ..showSnackBar(SnackBar(content: Text(l10n.installCopied)));
            },
          ),
          const SizedBox(height: 8),
          TextButton(onPressed: close, child: Text(l10n.installLater)),
        ];
      case InstallOffer.iphoneSafari || InstallOffer.none:
        return [FilledButton(onPressed: close, child: Text(l10n.installLater))];
    }
  }
}

/// Étape numérotée, avec le pictogramme du bouton à toucher.
class _Step extends StatelessWidget {
  const new(this.number, this.icon, this.title, this.hint);

  final int number;
  final IconData icon;
  final String title;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = SafeLinkColors.of(context);
    final t = LumiereTokens.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ExcludeSemantics(
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: t.accentSoft,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Center(child: DuoIcon(icon, color: t.accent, size: 24)),
                  Positioned(
                    right: -6,
                    top: -6,
                    child: Container(
                      width: 20,
                      height: 20,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: t.accent,
                        shape: BoxShape.circle,
                      ),
                      child: Text(
                        '$number',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (hint != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    hint!,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colors.textSecondary,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Ligne des Paramètres qui rouvre le guide (SafeLink Web seulement).
class InstallRow extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final offer = ref.watch(installOfferProvider);
    final android = offer == InstallOffer.androidApp;
    return CardRow(
      leading: PictoBadge(
        icon: android ? SafeIcons.playStore : SafeIcons.addToHome,
        color: LumiereTokens.of(context).accent,
        size: 40,
      ),
      title: android ? l10n.settingsInstallAndroid : l10n.settingsInstallIphone,
      subtitle: android
          ? l10n.settingsInstallAndroidSubtitle
          : l10n.settingsInstallIphoneSubtitle,
      onTap: () => showInstallSheet(context, offer),
    );
  }
}
