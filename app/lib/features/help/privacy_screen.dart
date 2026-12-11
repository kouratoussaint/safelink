import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/app/routes.dart';
import 'package:safelink/core/feedback/taps.dart';
import 'package:safelink/core/icons/safe_icons.dart';
import 'package:safelink/core/platform/platform_features.dart';
import 'package:safelink/core/theme/safelink_colors.dart';
import 'package:safelink/core/widgets/top_toast.dart';
import 'package:safelink/features/ai/ai_advice.dart';
import 'package:safelink/features/data/reference_data.dart';
import 'package:safelink/features/help/help_widgets.dart';
import 'package:safelink/features/online/online_controller.dart';
import 'package:safelink/features/results/report.dart';
import 'package:safelink/features/results/share_card.dart';
import 'package:safelink/features/update/update_offer.dart';
import 'package:safelink/l10n/generated/app_localizations.dart';

/// Confidentialité : ce qui reste sur le téléphone, ce qui est envoyé et à
/// qui, ce qui n'arrive jamais. Interrupteur de la vérification en ligne.
class PrivacyScreen extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = SafeLinkColors.of(context);
    final primary = theme.colorScheme.primary;
    final google = ref.watch(googleEnabledProvider);
    // Avis de l’IA possible dans cette version (ADR 0028).
    final ai = ref.watch(aiRelayUrlProvider).isNotEmpty;
    final fromPlayStore = ref.watch(installedBuildProvider).fromPlayStore;
    final online = ref.watch(onlineChoiceProvider) == OnlineChoice.enabled;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.privacyTitle)),
      body: SafeArea(
        child: StaggeredList(
          children: [
            Text(l10n.privacyIntro, style: theme.textTheme.bodyLarge),
            HelpSection(
              title: l10n.privacyPhoneTitle,
              children: [
                PictoRow(
                  icon: SafeIcons.sms,
                  color: colors.success,
                  text: ai ? l10n.privacyPhone1Ai : l10n.privacyPhone1,
                ),
                PictoRow(
                  icon: SafeIcons.history,
                  color: colors.success,
                  text: l10n.privacyPhone2,
                ),
                PictoRow(
                  icon: SafeIcons.tune,
                  color: colors.success,
                  text: l10n.privacyPhone3,
                ),
                PictoRow(
                  icon: SafeIcons.qrCode,
                  color: colors.success,
                  text: l10n.privacyPhoneCamera,
                ),
                PictoRow(
                  icon: SafeIcons.screenshot,
                  color: colors.success,
                  text: l10n.privacyPhoneCapture,
                ),
                PictoRow(
                  icon: SafeIcons.description,
                  color: colors.success,
                  text: l10n.privacyPhoneDocument,
                ),
                PictoRow(
                  icon: SafeIcons.campaign,
                  color: colors.success,
                  text: l10n.privacyPhoneReport,
                ),
                PictoRow(
                  icon: SafeIcons.account,
                  color: colors.success,
                  text: l10n.privacyAccount,
                ),
                PictoRow(
                  icon: SafeIcons.android,
                  color: colors.success,
                  text: l10n.privacyPhoneApk,
                ),
                PictoRow(
                  icon: SafeIcons.apps,
                  color: colors.success,
                  text: l10n.privacyPhoneApps,
                ),
              ],
            ),
            HelpSection(
              title: ai ? l10n.privacySentTitleAi : l10n.privacySentTitle,
              children: [
                PictoRow(
                  icon: SafeIcons.dns,
                  color: primary,
                  text: l10n.privacySentDns,
                ),
                PictoRow(
                  icon: SafeIcons.event,
                  color: primary,
                  text: l10n.privacySentRegistry,
                ),
                if (google) ...[
                  PictoRow(
                    icon: SafeIcons.fingerprint,
                    color: primary,
                    text: l10n.privacySentSafeBrowsing,
                  ),
                  PictoRow(
                    icon: SafeIcons.camera,
                    color: primary,
                    text: l10n.privacySentPhoto,
                  ),
                ],
                PictoRow(
                  icon: SafeIcons.route,
                  color: primary,
                  // SafeLink Web : le navigateur ne lit pas les
                  // redirections, le relais de FasoSoft le fait (lot W4).
                  text: ref.watch(platformFeaturesProvider).web
                      ? l10n.privacySentShortWeb
                      : l10n.privacySentShort,
                ),
                if (ai)
                  PictoRow(
                    icon: SafeIcons.magic,
                    color: primary,
                    text: l10n.privacySentAi,
                  ),
                if (ref.watch(dataPublicKeyProvider).isNotEmpty)
                  PictoRow(
                    icon: SafeIcons.systemUpdate,
                    color: primary,
                    text: fromPlayStore
                        ? l10n.privacySentDataStore
                        : l10n.privacySentData,
                  ),
                Text(
                  l10n.privacySentSecure,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(l10n.settingsOnlineSwitch),
                  value: online,
                  onChanged: withTap(
                    (value) => ref
                        .read(onlineChoiceProvider.notifier)
                        .select(enabled: value),
                  ),
                ),
              ],
            ),
            HelpSection(
              title: l10n.privacyNeverTitle,
              children: [
                PictoRow(
                  icon: SafeIcons.personOff,
                  color: colors.danger,
                  forbid: true,
                  text: l10n.privacyNever1,
                ),
                PictoRow(
                  icon: SafeIcons.sms,
                  color: colors.danger,
                  forbid: true,
                  text: l10n.privacyNever2,
                ),
                PictoRow(
                  icon: SafeIcons.tag,
                  color: colors.danger,
                  forbid: true,
                  text: l10n.privacyNever3,
                ),
                PictoRow(
                  icon: SafeIcons.flag,
                  color: colors.danger,
                  forbid: true,
                  text: l10n.privacyNever4,
                ),
              ],
            ),
            HelpSection(
              title: l10n.privacyPermissionTitle,
              children: [
                PictoRow(
                  icon: SafeIcons.wifi,
                  color: primary,
                  text: fromPlayStore
                      ? l10n.privacyPermissionStore
                      : l10n.privacyPermission,
                ),
                PictoRow(
                  icon: SafeIcons.code,
                  color: primary,
                  text: l10n.privacyOpenSource,
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(SafeIcons.article),
                  title: Text(l10n.privacyPolicyOnline),
                  subtitle: Text(OfficialPages.privacyPolicy.host),
                  trailing: const Icon(SafeIcons.chevronRight),
                  onTap: () async {
                    final messenger = Toaster.of(context);
                    final opened = await ref
                        .read(outgoingShareProvider)
                        .openOfficial(OfficialPages.privacyPolicy);
                    if (!opened) {
                      messenger
                        ..hideCurrentSnackBar()
                        ..showSnackBar(
                          SnackBar(content: Text(l10n.reportFailed)),
                        );
                    }
                  },
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(SafeIcons.info),
                  title: Text(l10n.settingsAboutTile),
                  trailing: const Icon(SafeIcons.chevronRight),
                  onTap: () => context.goBelow(AppRoutes.aboutSegment),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
