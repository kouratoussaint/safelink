import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/app/routes.dart';
import 'package:safelink/core/build_info.dart';
import 'package:safelink/core/icons/safe_icons.dart';
import 'package:safelink/core/theme/safelink_colors.dart';
import 'package:safelink/core/widgets/surfaces.dart';
import 'package:safelink/features/results/reason_tiles.dart';
import 'package:safelink/features/update/update_controller.dart';
import 'package:safelink/features/update/update_offer.dart';
import 'package:safelink/l10n/generated/app_localizations.dart';

/// Taille en mégaoctets, à la française (« 16,9 Mo »).
String updateMegabytes(AppLocalizations l10n, int bytes) =>
    l10n.apkSizeMb((bytes / 1000000).toStringAsFixed(1).replaceAll('.', ','));

/// Mise à jour de SafeLink : version installée, recherche, téléchargement
/// vérifié, installation par Android (ADR 0023).
class UpdateScreen extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final build = ref.watch(installedBuildProvider);
    final state = ref.watch(updateControllerProvider);
    final controller = ref.read(updateControllerProvider.notifier);
    final version = ref.watch(packageInfoProvider).value?.version ?? '';
    final colors = SafeLinkColors.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.updateTitle)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            if (!build.canUpdate)
              _StatusCard(
                icon: SafeIcons.systemUpdate,
                color: colors.textSecondary,
                title: l10n.updateUnsupported,
                body: l10n.updateUnsupportedBody,
              )
            else
              ..._forState(context, l10n, colors, state, controller),
            const SizedBox(height: 16),
            GroupedCard(
              children: [
                ListTile(
                  title: Text(l10n.updateInstalledLabel),
                  subtitle: Text(switch (build.builtAt) {
                    final date? => l10n.updateInstalledValue(
                      [
                        version,
                        build.revision,
                      ].where((s) => s.isNotEmpty).join(' · '),
                      date.toLocal(),
                    ),
                    null => version,
                  }),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _forState(
    BuildContext context,
    AppLocalizations l10n,
    SafeLinkColors colors,
    UpdateState state,
    UpdateController controller,
  ) {
    final theme = Theme.of(context);
    Widget button(
      String label,
      IconData icon,
      VoidCallback? onPressed, {
      bool outlined = false,
    }) => Padding(
      padding: const EdgeInsets.only(top: 12),
      child: SizedBox(
        width: double.infinity,
        child: outlined
            ? OutlinedButton.icon(
                icon: Icon(icon),
                label: Text(label),
                onPressed: onPressed,
              )
            : FilledButton.icon(
                icon: Icon(icon),
                label: Text(label),
                onPressed: onPressed,
              ),
      ),
    );
    final check = button(l10n.updateCheck, SafeIcons.refresh, controller.check);
    String sizeOf(UpdateOffer offer) => switch (offer.apk) {
      final apk? => updateMegabytes(l10n, apk.size),
      null => '',
    };
    switch (state) {
      case UpdateIdle(:final checkedAt):
        return [
          _StatusCard(
            icon: SafeIcons.verified,
            color: colors.success,
            title: checkedAt == null
                ? l10n.updateNeverCheckedTitle
                : l10n.updateUpToDate,
            body: checkedAt == null
                ? l10n.updateNeverChecked
                : l10n.updateCheckedAt(checkedAt.toLocal()),
          ),
          check,
        ];
      case UpdateChecking():
        return [
          _StatusCard(
            icon: SafeIcons.travelExplore,
            color: theme.colorScheme.primary,
            title: l10n.updateChecking,
            progress: const LinearProgressIndicator(),
          ),
        ];
      case UpdateAvailable(:final offer):
        return [
          _StatusCard(
            icon: SafeIcons.systemUpdate,
            color: theme.colorScheme.primary,
            title: l10n.updateAvailableTitle,
            body: offer.apk == null
                ? l10n.updateNoApk
                : [
                    l10n.updateAvailableBody(
                      offer.manifest.builtAt.toLocal(),
                      sizeOf(offer),
                    ),
                    l10n.updateDataHint,
                  ].join('\n'),
          ),
          if (offer.apk != null)
            button(
              l10n.updateDownload,
              SafeIcons.download,
              controller.download,
            ),
        ];
      case UpdateDownloading(:final offer, :final received):
        final total = offer.apk?.size ?? 1;
        return [
          _StatusCard(
            icon: SafeIcons.download,
            color: theme.colorScheme.primary,
            title: l10n.updateDownloading(
              updateMegabytes(l10n, received),
              updateMegabytes(l10n, total),
            ),
            progress: LinearProgressIndicator(value: received / total),
          ),
          button(
            l10n.updateCancel,
            SafeIcons.close,
            controller.cancel,
            outlined: true,
          ),
        ];
      case UpdateVerifying():
        return [
          _StatusCard(
            icon: SafeIcons.factCheck,
            color: theme.colorScheme.primary,
            title: l10n.updateVerifying,
            progress: const LinearProgressIndicator(),
          ),
        ];
      case UpdateReady(needsPermission: true):
        return [
          _StatusCard(
            icon: SafeIcons.adminPanel,
            color: colors.warning,
            title: l10n.updatePermissionTitle,
            body: l10n.updatePermissionBody,
          ),
          button(
            l10n.updateOpenSettings,
            SafeIcons.settings,
            controller.install,
          ),
        ];
      case UpdateReady():
        return [
          _StatusCard(
            icon: SafeIcons.verifiedUser,
            color: colors.success,
            title: l10n.updateReadyTitle,
            body: '${l10n.updateReadyBody}\n${l10n.updateInstallHint}',
          ),
          button(
            l10n.updateInstall,
            SafeIcons.installMobile,
            controller.install,
          ),
        ];
      case UpdateFailed(:final code, :final offer):
        return [
          _StatusCard(
            icon: SafeIcons.error,
            color: colors.danger,
            title: switch (code) {
              'OFFLINE' => l10n.updateErrorOffline,
              'NOT_FOUND' => l10n.updateErrorNotFound,
              'BAD_CHECKSUM' ||
              'BAD_SIZE' ||
              'TOO_BIG' ||
              'BAD_APK' => l10n.updateErrorBadFile,
              'OTHER_SIGNER' => l10n.updateErrorOtherSigner,
              'BAD_ANNOUNCEMENT' => l10n.updateErrorAnnouncement,
              'INSTALL_FAILED' => l10n.updateErrorInstall,
              _ => l10n.updateErrorOther,
            },
          ),
          if (offer != null && code != 'OTHER_SIGNER')
            button(l10n.updateRetry, SafeIcons.refresh, controller.download)
          else
            button(l10n.updateRetry, SafeIcons.refresh, controller.check),
        ];
    }
  }
}

/// Carte d'état : pictogramme, titre, phrase et progression.
class _StatusCard extends StatelessWidget {
  const new({
    required this.icon,
    required this.color,
    required this.title,
    this.body,
    this.progress,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String? body;
  final Widget? progress;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final body = this.body;
    final progress = this.progress;
    return SoftCard(
      radius: 16,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PictoBadge(icon: icon, color: color, size: 52),
          const SizedBox(height: 14),
          Semantics(
            liveRegion: true,
            child: Text(
              title,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          if (body != null) ...[
            const SizedBox(height: 8),
            Text(
              body,
              style: theme.textTheme.bodyLarge?.copyWith(
                color: SafeLinkColors.of(context).textSecondary,
              ),
            ),
          ],
          if (progress != null) ...[const SizedBox(height: 16), progress],
        ],
      ),
    );
  }
}

/// Bandeau de l'Accueil quand une nouvelle version est connue.
class UpdateBanner extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(updateControllerProvider);
    final show = switch (state) {
      UpdateAvailable(offer: UpdateOffer(apk: _?)) ||
      UpdateDownloading() ||
      UpdateVerifying() ||
      UpdateReady() => true,
      _ => false,
    };
    if (!show) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: GroupedCard(
        children: [
          CardRow(
            leading: PictoBadge(
              icon: SafeIcons.systemUpdate,
              color: theme.colorScheme.primary,
              size: 40,
              filled: true,
            ),
            title: l10n.updateHomeTitle,
            subtitle: l10n.updateHomeBody,
            onTap: () => context.goBelow(AppRoutes.updateSegment),
          ),
        ],
      ),
    );
  }
}
