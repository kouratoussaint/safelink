import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/app/routes.dart';
import 'package:safelink/core/feedback/taps.dart';
import 'package:safelink/core/icons/safe_icons.dart';
import 'package:safelink/core/platform/platform_features.dart';
import 'package:safelink/core/settings/expert_mode_controller.dart';
import 'package:safelink/core/settings/theme_mode_controller.dart';
import 'package:safelink/core/speech/verdict_sound.dart';
import 'package:safelink/core/speech/voice.dart';
import 'package:safelink/core/theme/safelink_colors.dart';
import 'package:safelink/core/widgets/surfaces.dart';
import 'package:safelink/core/widgets/top_toast.dart';
import 'package:safelink/features/account/account_screen.dart';
import 'package:safelink/features/ai/ai_advice.dart';
import 'package:safelink/features/apps/apps_reminder.dart';
import 'package:safelink/features/community/community_api.dart';
import 'package:safelink/features/community/push_alerts.dart';
import 'package:safelink/features/data/reference_data.dart';
import 'package:safelink/features/feedback/feedback_mail.dart';
import 'package:safelink/features/feedback/problem_report.dart';
import 'package:safelink/features/help/help_widgets.dart';
import 'package:safelink/features/history/history_controller.dart';
import 'package:safelink/features/history/history_dialogs.dart';
import 'package:safelink/features/install/install_offer.dart';
import 'package:safelink/features/install/install_sheet.dart';
import 'package:safelink/features/online/online_controller.dart';
import 'package:safelink/features/results/reason_tiles.dart';
import 'package:safelink/features/settings/tts_voice_settings.dart';
import 'package:safelink/features/share/invite.dart';
import 'package:safelink/features/share/shortcuts.dart';
import 'package:safelink/features/tips/scam_notifications.dart';
import 'package:safelink/features/update/update_controller.dart';
import 'package:safelink/features/update/update_offer.dart';
import 'package:safelink/l10n/generated/app_localizations.dart';

/// Paramètres de l'application : un court menu de rubriques, chacune sur
/// son écran (vérifications, voix et affichage, notifications, raccourcis,
/// données, aide et informations).
class SettingsScreen extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = SafeLinkColors.of(context);
    final features = ref.watch(platformFeaturesProvider);
    final notifications =
        (features.scamNotifications &&
            ref.watch(dataPublicKeyProvider).isNotEmpty) ||
        features.installedApps ||
        ref.watch(pushAvailableProvider);
    CardRow section(
      IconData icon,
      Color color,
      String title,
      String subtitle,
      String segment,
    ) => CardRow(
      leading: PictoBadge(icon: icon, color: color, size: 40),
      title: title,
      subtitle: subtitle,
      onTap: () => context.goBelow(segment),
    );
    return Scaffold(
      appBar: TabAppBar(title: l10n.settingsTitle),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          children: [
            const _UpdateBanner(),
            if (ref.watch(communityEnabledProvider)) ...[
              const AccountCard(),
              const SizedBox(height: 16),
              const AdminConsoleCard(),
            ],
            GroupedCard(
              children: [
                section(
                  SafeIcons.history,
                  colors.info,
                  l10n.settingsDataSection,
                  l10n.settingsDataSummary,
                  SettingsSegments.data,
                ),
                section(
                  SafeIcons.travelExplore,
                  theme.colorScheme.primary,
                  l10n.settingsChecksSection,
                  l10n.settingsChecksSummary,
                  SettingsSegments.checks,
                ),
                section(
                  SafeIcons.volumeUp,
                  colors.info,
                  l10n.settingsDisplaySection,
                  l10n.settingsDisplaySummary,
                  SettingsSegments.display,
                ),
                if (notifications)
                  section(
                    SafeIcons.notifications,
                    colors.warning,
                    l10n.settingsNotificationsSection,
                    l10n.settingsNotificationsSummary,
                    SettingsSegments.notifications,
                  ),
                if (features.systemShortcuts)
                  section(
                    SafeIcons.widgets,
                    theme.colorScheme.primary,
                    l10n.settingsShortcutsSection,
                    l10n.settingsShortcutsSummary,
                    SettingsSegments.shortcuts,
                  ),
              ],
            ),
            const SizedBox(height: 16),
            GroupedCard(
              children: [
                section(
                  SafeIcons.help,
                  colors.textSecondary,
                  l10n.settingsAboutSection,
                  l10n.settingsAboutSummary,
                  SettingsSegments.info,
                ),
                // SafeLink Web : installer sur l'écran d'accueil (iPhone)
                // ou l'appli du Play Store (Android).
                if (ref.watch(installOfferProvider) != InstallOffer.none)
                  const InstallRow(),
                const InviteRow(),
              ],
            ),
            if (ref.watch(communityEnabledProvider)) const AccountActions(),
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 16, 4, 0),
              child: Text(
                l10n.settingsPrivacyNote,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.textSecondary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Segments des écrans des Paramètres.
abstract final class SettingsSegments {
  static const checks = 'verifications';
  static const display = 'voix-affichage';
  static const notifications = 'notifications';
  static const shortcuts = 'raccourcis';
  static const data = 'donnees';
  static const info = 'infos';
}

/// Écran d'une rubrique des Paramètres.
class _SettingsPage extends StatelessWidget {
  const new({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(title)),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: children,
      ),
    ),
  );
}

/// Vérifications : en ligne, qui reçoit quoi, audit approfondi,
/// explications détaillées.
class ChecksSettingsScreen extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = SafeLinkColors.of(context);
    final online = ref.watch(onlineChoiceProvider) == OnlineChoice.enabled;
    return _SettingsPage(
      title: l10n.settingsChecksSection,
      children: [
        GroupedCard(
          children: [
            SwitchListTile(
              secondary: PictoBadge(
                icon: SafeIcons.travelExplore,
                color: theme.colorScheme.primary,
                size: 40,
              ),
              title: Text(l10n.settingsOnlineSwitch),
              subtitle: Text(l10n.settingsOnlineShortBody),
              value: online,
              onChanged: withTap(
                (value) => ref
                    .read(onlineChoiceProvider.notifier)
                    .select(enabled: value),
              ),
            ),
            CardRow(
              leading: PictoBadge(
                icon: SafeIcons.lock,
                color: colors.textSecondary,
                size: 40,
              ),
              title: l10n.settingsWhoReceivesTitle,
              subtitle: ref.watch(googleEnabledProvider)
                  ? l10n.settingsOnlineGoogleSwitchBody
                  : l10n.settingsOnlineSwitchBody,
              onTap: () => context.goBelow(AppRoutes.privacySegment),
            ),
            // Audit approfondi : seulement si cette version a un relais ;
            // grisé sans la vérification en ligne (ADR 0028).
            if (ref.watch(aiRelayUrlProvider).isNotEmpty)
              SwitchListTile(
                secondary: PictoBadge(
                  icon: SafeIcons.magic,
                  color: theme.colorScheme.primary,
                  size: 40,
                ),
                title: Text(l10n.settingsAiSwitch),
                subtitle: Text(
                  online ? l10n.settingsAiSwitchBody : l10n.settingsNeedsOnline,
                ),
                value: online && ref.watch(aiChoiceProvider),
                onChanged: withTap(
                  online
                      ? (value) => ref
                            .read(aiChoiceProvider.notifier)
                            .select(enabled: value)
                      : null,
                ),
              ),
            SwitchListTile(
              secondary: PictoBadge(
                icon: SafeIcons.tune,
                color: colors.info,
                size: 40,
              ),
              title: Text(l10n.settingsExpertSwitch),
              subtitle: Text(l10n.settingsExpertBody),
              value: ref.watch(expertModeProvider),
              onChanged: withTap(
                (value) => ref
                    .read(expertModeProvider.notifier)
                    .select(enabled: value),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Voix et affichage.
class DisplaySettingsScreen extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) => _SettingsPage(
    title: AppLocalizations.of(context).settingsDisplaySection,
    children: const [_VoiceSettings(), SizedBox(height: 12), _ThemeSettings()],
  );
}

/// Notifications : nouvelles arnaques, alertes de la communauté, rappel
/// mensuel.
class NotificationSettingsScreen extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final features = ref.watch(platformFeaturesProvider);
    return _SettingsPage(
      title: l10n.settingsNotificationsSection,
      children: [
        GroupedCard(
          children: [
            // Seulement si cette version reçoit les données signées du
            // projet.
            if (features.scamNotifications &&
                ref.watch(dataPublicKeyProvider).isNotEmpty)
              const _ScamNotificationsSwitch(),
            if (ref.watch(pushAvailableProvider)) const _CommunityPushSwitch(),
            if (features.installedApps) const _AppsReminderSwitch(),
          ],
        ),
      ],
    );
  }
}

/// Raccourcis : bulle, tuile, widget, sélection de texte.
class ShortcutSettingsScreen extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) => _SettingsPage(
    title: AppLocalizations.of(context).settingsShortcutsSection,
    children: const [_ShortcutSettings()],
  );
}

/// Mes données : historique des vérifications.
class DataSettingsScreen extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) => _SettingsPage(
    title: AppLocalizations.of(context).settingsDataSection,
    children: const [_HistorySettings()],
  );
}

/// Aide et informations : aide, confidentialité, problème, mise à jour, à
/// propos.
class InfoSettingsScreen extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = SafeLinkColors.of(context);
    final features = ref.watch(platformFeaturesProvider);
    CardRow row(IconData icon, String title, String subtitle, String segment) =>
        CardRow(
          leading: PictoBadge(
            icon: icon,
            color: colors.textSecondary,
            size: 40,
          ),
          title: title,
          subtitle: subtitle,
          onTap: () => context.goBelow(segment),
        );
    return _SettingsPage(
      title: l10n.settingsAboutSection,
      children: [
        GroupedCard(
          children: [
            row(
              SafeIcons.help,
              l10n.settingsHelpTile,
              l10n.settingsHelpSubtitle,
              AppRoutes.helpSegment,
            ),
            row(
              SafeIcons.lock,
              l10n.settingsPrivacyTile,
              l10n.settingsPrivacySubtitle,
              AppRoutes.privacySegment,
            ),
            // Caché tant que l'adresse de contact n'est pas choisie.
            if (ref.watch(contactAddressProvider) != null)
              const ReportProblemRow(),
            // Version du Play Store : il la met à jour lui-même.
            if (features.inAppUpdates &&
                !ref.watch(installedBuildProvider).fromPlayStore)
              const _UpdateRow(),
            row(
              SafeIcons.info,
              l10n.settingsAboutTile,
              l10n.settingsAboutSubtitle,
              AppRoutes.aboutSegment,
            ),
          ],
        ),
      ],
    );
  }
}

/// Nouvelle version prête : bandeau en tête des Paramètres.
class _UpdateBanner extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final update = switch (ref.watch(updateControllerProvider)) {
      UpdateAvailable() || UpdateReady() => true,
      _ => false,
    };
    if (!update) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: GroupedCard(
        children: [
          CardRow(
            leading: Badge(
              child: Icon(
                SafeIcons.systemUpdate,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
            title: l10n.updateAvailableTitle,
            subtitle: l10n.settingsStatusUpdateBody,
            onTap: () => context.goBelow(AppRoutes.updateSegment),
          ),
        ],
      ),
    );
  }
}

/// Thème sur une seule ligne : selon le téléphone, clair ou sombre.
class _ThemeSettings extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final mode = ref.watch(themeModeProvider);
    return SoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.settingsThemeLabel,
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: 8),
          SegmentedButton<ThemeMode>(
            showSelectedIcon: false,
            segments: [
              for (final (value, label) in [
                (ThemeMode.system, l10n.themeSystemShort),
                (ThemeMode.light, l10n.themeLight),
                (ThemeMode.dark, l10n.themeDark),
              ])
                ButtonSegment(
                  value: value,
                  label: FittedBox(fit: BoxFit.scaleDown, child: Text(label)),
                ),
            ],
            selected: {mode},
            onSelectionChanged: (selection) => ref
                .read(themeModeProvider.notifier)
                .select(selection.single)
                .ignore(),
          ),
        ],
      ),
    );
  }
}

/// Activation et effacement de l'historique.
class _HistorySettings extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final enabled = ref.watch(historyChoiceProvider) == HistoryChoice.enabled;
    final count = ref.watch(historyProvider).value?.length ?? 0;
    final colors = SafeLinkColors.of(context);
    return GroupedCard(
      children: [
        SwitchListTile(
          secondary: PictoBadge(
            icon: SafeIcons.history,
            color: colors.info,
            size: 40,
          ),
          title: Text(l10n.settingsHistorySwitch),
          subtitle: Text(l10n.settingsHistorySwitchBody),
          value: enabled,
          onChanged: withTap((value) async {
            if (value) {
              await ref
                  .read(historyChoiceProvider.notifier)
                  .select(enabled: true);
            } else {
              await confirmStopHistory(context, ref);
            }
          }),
        ),
        SwitchListTile(
          secondary: PictoBadge(
            icon: SafeIcons.description,
            color: colors.info,
            size: 40,
          ),
          title: Text(l10n.settingsKeepContentTitle),
          subtitle: Text(l10n.settingsKeepContentBody),
          value: ref.watch(historyKeepContentProvider),
          onChanged: withTap(
            enabled
                ? (value) => ref
                      .read(historyKeepContentProvider.notifier)
                      .select(enabled: value)
                      .ignore()
                : null,
          ),
        ),
        ListTile(
          leading: PictoBadge(
            icon: SafeIcons.event,
            color: colors.info,
            size: 40,
          ),
          title: Text(l10n.settingsRetentionTitle),
          subtitle: Text(l10n.settingsRetentionBody),
          trailing: DropdownButton<HistoryRetention>(
            value: ref.watch(historyRetentionProvider),
            underline: const SizedBox.shrink(),
            items: [
              for (final (value, label) in [
                (HistoryRetention.month, l10n.settingsRetentionMonth),
                (HistoryRetention.sixMonths, l10n.settingsRetentionSixMonths),
                (HistoryRetention.forever, l10n.settingsRetentionForever),
              ])
                DropdownMenuItem(value: value, child: Text(label)),
            ],
            onChanged: (value) {
              if (value != null) {
                ref
                    .read(historyRetentionProvider.notifier)
                    .select(value)
                    .ignore();
              }
            },
          ),
        ),
        ListTile(
          leading: PictoBadge(
            icon: SafeIcons.deleteSweep,
            color: colors.danger,
            size: 40,
          ),
          title: Text(l10n.settingsHistoryClear),
          subtitle: Text(l10n.settingsHistoryClearBody(count)),
          enabled: count > 0,
          onTap: () => confirmClearHistory(context, ref),
        ),
      ],
    );
  }
}

/// Raccourcis du système : bulle flottante, tuile du volet et action de
/// sélection de texte (ADR 0014).
class _ShortcutSettings extends ConsumerStatefulWidget {
  const new();

  @override
  ConsumerState<_ShortcutSettings> createState() => _ShortcutSettingsState();
}

class _ShortcutSettingsState extends ConsumerState<_ShortcutSettings> {
  late final AppLifecycleListener _lifecycle;

  /// Le réglage Android a été ouvert pour autoriser la bulle : au retour,
  /// l'activer si l'autorisation est donnée.
  bool _awaitingPermission = false;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _onResume);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  void _snack(String text) {
    if (!mounted) return;
    Toaster.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _onResume() async {
    if (_awaitingPermission) {
      _awaitingPermission = false;
      final l10n = AppLocalizations.of(context);
      final platform = ref.read(shortcutsProvider);
      final state = await platform.bubbleState();
      if (state.permitted) {
        await _turnOn(l10n, state);
      } else {
        _snack(l10n.bubbleNotPermitted);
      }
    }
    ref.invalidate(bubbleStateProvider);
  }

  /// Active la bulle, autorisée. Là où elle ne peut pas revenir à la copie
  /// (Android 10 et suivants), sa notification la remplace quand elle est
  /// cachée : demander l'autorisation des notifications s'il le faut.
  Future<void> _turnOn(AppLocalizations l10n, BubbleState state) async {
    final platform = ref.read(shortcutsProvider);
    await platform.setBubble(enabled: true);
    ref.invalidate(bubbleStateProvider);
    if (state.detectsCopies) {
      _snack(l10n.bubbleEnabledCopies);
      return;
    }
    final notifications =
        state.notificationsAllowed || await platform.requestNotifications();
    ref.invalidate(bubbleStateProvider);
    _snack(
      notifications
          ? l10n.bubbleEnabledNotification
          : l10n.bubbleEnabledNoNotification,
    );
  }

  Future<void> _toggleBubble({required bool enabled}) async {
    final l10n = AppLocalizations.of(context);
    final platform = ref.read(shortcutsProvider);
    if (!enabled) {
      await platform.setBubble(enabled: false);
      ref.invalidate(bubbleStateProvider);
      return;
    }
    final state = await platform.bubbleState();
    if (state.permitted) {
      await _turnOn(l10n, state);
      return;
    }
    if (!mounted) return;
    final go = await showDialog<bool>(
      context: context,
      builder: (context) => _BubbleDialog(detectsCopies: state.detectsCopies),
    );
    if (go != true) return;
    _awaitingPermission = true;
    if (!await platform.openOverlaySettings()) {
      _awaitingPermission = false;
      _snack(l10n.bubbleNotPermitted);
    }
  }

  Future<void> _addTile() async {
    final l10n = AppLocalizations.of(context);
    final result = await ref.read(shortcutsProvider).requestTile();
    _snack(switch (result) {
      TileRequest.added => l10n.settingsTileAdded,
      TileRequest.already => l10n.settingsTileAlready,
      TileRequest.refused => l10n.settingsTileRefused,
      TileRequest.unsupported => l10n.settingsTileManual,
    });
  }

  Future<void> _pinWidget() async {
    final l10n = AppLocalizations.of(context);
    final shown = await ref.read(shortcutsProvider).pinWidget();
    _snack(shown ? l10n.settingsWidgetConfirm : l10n.settingsWidgetManual);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = SafeLinkColors.of(context);
    final primary = Theme.of(context).colorScheme.primary;
    final canRequest = ref.watch(canRequestTileProvider).value ?? false;
    final canPin = ref.watch(canPinWidgetProvider).value ?? false;
    final bubble = ref.watch(bubbleStateProvider).value ?? const BubbleState();
    final bubbleBadge = PictoBadge(
      icon: SafeIcons.bubbles,
      color: bubble.supported ? colors.warning : colors.textSecondary,
      size: 40,
    );
    return GroupedCard(
      children: [
        if (bubble.supported)
          SwitchListTile(
            secondary: bubbleBadge,
            title: Text(l10n.settingsBubbleTitle),
            subtitle: Text(l10n.settingsBubbleBody),
            value: bubble.enabled,
            onChanged: withTap((value) => _toggleBubble(enabled: value)),
          )
        else
          CardRow(
            leading: bubbleBadge,
            title: l10n.settingsBubbleTitle,
            subtitle: l10n.settingsBubbleUnsupported,
          ),
        CardRow(
          leading: PictoBadge(
            icon: SafeIcons.swipeDown,
            color: primary,
            size: 40,
          ),
          title: l10n.settingsTileTitle,
          subtitle: canRequest
              ? l10n.settingsTileBody
              : l10n.settingsTileManual,
          trailing: canRequest
              ? FilledButton.tonal(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 44),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                  ),
                  onPressed: _addTile,
                  child: Text(l10n.settingsTileAdd),
                )
              : null,
        ),
        CardRow(
          leading: PictoBadge(
            icon: SafeIcons.widgets,
            color: primary,
            size: 40,
          ),
          title: l10n.settingsWidgetTitle,
          subtitle: canPin
              ? l10n.settingsWidgetBody
              : l10n.settingsWidgetManual,
          trailing: canPin
              ? FilledButton.tonal(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 44),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                  ),
                  onPressed: _pinWidget,
                  child: Text(l10n.settingsWidgetAdd),
                )
              : null,
        ),
      ],
    );
  }
}

/// Explique, en pictogrammes, le réglage Android à activer pour la bulle,
/// où elle se tient ensuite, et ce qu'elle ne fait pas.
class _BubbleDialog extends StatelessWidget {
  const new({required this.detectsCopies});

  /// Android 9 et avant : la bulle se cache et revient à la copie.
  final bool detectsCopies;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    return AlertDialog(
      title: Text(l10n.bubbleDialogTitle),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            PictoRow(
              icon: SafeIcons.settings,
              color: primary,
              text: l10n.bubbleDialogStep1,
            ),
            PictoRow(
              icon: SafeIcons.toggleOn,
              color: primary,
              text: l10n.bubbleDialogStep2,
            ),
            PictoRow(
              icon: SafeIcons.bubbles,
              color: primary,
              text: l10n.bubbleDialogStep3,
            ),
            PictoRow(
              icon: detectsCopies ? SafeIcons.copy : SafeIcons.notifications,
              color: primary,
              text: detectsCopies
                  ? l10n.bubbleDialogCopies
                  : l10n.bubbleDialogNotification,
            ),
            const SizedBox(height: 8),
            Text(
              l10n.bubbleDialogNote,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: SafeLinkColors.of(context).textSecondary,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l10n.bubbleDialogCancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(l10n.bubbleDialogOpen),
        ),
      ],
    );
  }
}

/// Notifications des nouvelles arnaques du moment (issue #79), désactivées
/// par défaut ; montrée seulement avec la vérification en ligne.
class _ScamNotificationsSwitch extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    // Grisé sans la vérification en ligne, qui permet de recevoir les
    // nouvelles arnaques.
    final online = ref.watch(onlineChoiceProvider) == OnlineChoice.enabled;
    final enabled = online && ref.watch(scamNotificationsProvider);
    return SwitchListTile(
      secondary: PictoBadge(
        icon: SafeIcons.notificationsActive,
        color: Theme.of(context).colorScheme.primary,
        size: 40,
      ),
      title: Text(l10n.settingsScamNotifications),
      subtitle: Text(
        online ? l10n.settingsScamNotificationsBody : l10n.settingsNeedsOnline,
      ),
      value: enabled,
      onChanged: withTap(
        !online
            ? null
            : (value) async {
                final controller = ref.read(scamNotificationsProvider.notifier);
                if (!value) {
                  await controller.disable();
                  return;
                }
                final messenger = Toaster.of(context);
                if (!await controller.enable()) {
                  messenger
                    ..hideCurrentSnackBar()
                    ..showSnackBar(
                      SnackBar(
                        content: Text(l10n.settingsScamNotificationsDenied),
                      ),
                    );
                }
              },
      ),
    );
  }
}

/// Rappel mensuel « Vérifier mes applis ».
class _AppsReminderSwitch extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return SwitchListTile(
      secondary: PictoBadge(
        icon: SafeIcons.apps,
        color: Theme.of(context).colorScheme.primary,
        size: 40,
      ),
      title: Text(l10n.settingsAppsReminder),
      subtitle: Text(l10n.settingsAppsReminderBody),
      value: ref.watch(appsReminderProvider),
      onChanged: withTap((value) async {
        final controller = ref.read(appsReminderProvider.notifier);
        if (!value) {
          await controller.disable();
          return;
        }
        final messenger = Toaster.of(context);
        if (!await controller.enable()) {
          messenger
            ..hideCurrentSnackBar()
            ..showSnackBar(
              SnackBar(content: Text(l10n.settingsScamNotificationsDenied)),
            );
        }
      }),
    );
  }
}

/// Langue de la voix de « Écouter » : français (voix du téléphone) ou une
/// langue nationale, proposée dès que ses phrases du verdict sont
/// enregistrées (issue #81).
class _VoiceSettings extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final recordings =
        ref.watch(voiceRecordingsProvider).value ?? VoiceRecordings.empty;
    final selected = ref.watch(voiceLanguageProvider);
    String name(VoiceLanguage language) => switch (language) {
      VoiceLanguage.french => l10n.voiceFrench,
      VoiceLanguage.moore => l10n.voiceMoore,
      VoiceLanguage.dioula => l10n.voiceDioula,
      VoiceLanguage.fulfulde => l10n.voiceFulfulde,
    };
    return GroupedCard(
      children: [
        RadioGroup<VoiceLanguage>(
          groupValue: selected.isRecorded && !recordings.isAvailable(selected)
              ? VoiceLanguage.french
              : selected,
          onChanged: (value) {
            if (value != null) {
              ref.read(voiceLanguageProvider.notifier).select(value).ignore();
            }
          },
          child: Column(
            children: [
              for (final language in VoiceLanguage.values)
                RadioListTile<VoiceLanguage>(
                  value: language,
                  enabled:
                      !language.isRecorded || recordings.isAvailable(language),
                  title: Text(name(language)),
                  subtitle: Text(
                    !language.isRecorded
                        ? l10n.voiceFrenchBody
                        : recordings.isAvailable(language)
                        ? l10n.voiceRecordedBody
                        : l10n.voiceComingBody,
                  ),
                ),
            ],
          ),
        ),
        // Son court et vibration avec le verdict (jeu B, 10/12/2026).
        SwitchListTile(
          title: Text(l10n.settingsResultSounds),
          subtitle: Text(l10n.settingsResultSoundsBody),
          value: ref.watch(resultSoundsProvider),
          onChanged: withTap(
            (value) => ref
                .read(resultSoundsProvider.notifier)
                .select(enabled: value)
                .ignore(),
          ),
        ),
        // Phrases fixes en voix enregistrée (si l'APK les contient).
        if ((ref.watch(frenchClipsProvider).value ?? const {}).isNotEmpty)
          SwitchListTile(
            title: Text(l10n.settingsNaturalVoice),
            subtitle: Text(l10n.settingsNaturalVoiceBody),
            value: ref.watch(naturalVoiceProvider),
            onChanged: withTap(
              (value) => ref
                  .read(naturalVoiceProvider.notifier)
                  .select(enabled: value)
                  .ignore(),
            ),
          ),
        const TtsVoiceRows(),
      ],
    );
  }
}

/// Mise à jour de SafeLink : état en une ligne, écran au toucher.
class _UpdateRow extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = SafeLinkColors.of(context);
    final canUpdate = ref.watch(installedBuildProvider).canUpdate;
    final state = ref.watch(updateControllerProvider);
    final available = switch (state) {
      UpdateAvailable() ||
      UpdateDownloading() ||
      UpdateVerifying() ||
      UpdateReady() => true,
      _ => false,
    };
    return CardRow(
      leading: PictoBadge(
        icon: SafeIcons.systemUpdate,
        color: available
            ? Theme.of(context).colorScheme.primary
            : colors.textSecondary,
        size: 40,
        filled: available,
      ),
      title: l10n.settingsUpdateTitle,
      subtitle: !canUpdate
          ? l10n.settingsUpdateUnsupported
          : switch (state) {
              UpdateIdle(:final checkedAt?) => l10n.settingsUpdateCurrent(
                checkedAt.toLocal(),
              ),
              _ when available => l10n.updateAvailableTitle,
              _ => l10n.settingsUpdateUnknown,
            },
      onTap: () => context.goBelow(AppRoutes.updateSegment),
    );
  }
}

/// Notifications des alertes de la communauté.
class _CommunityPushSwitch extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return SwitchListTile(
      secondary: PictoBadge(
        icon: SafeIcons.campaign,
        color: Theme.of(context).colorScheme.primary,
        size: 40,
      ),
      title: Text(l10n.settingsCommunityAlerts),
      subtitle: Text(l10n.settingsCommunityAlertsSubtitle),
      value: ref.watch(pushChoiceProvider),
      onChanged: withTap(
        (value) => ref.read(pushChoiceProvider.notifier).set(value),
      ),
    );
  }
}
