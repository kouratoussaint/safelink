import 'package:material_ui/material_ui.dart';
import 'package:safelink/core/icons/safe_icons.dart';
import 'package:safelink/core/theme/safelink_colors.dart';
import 'package:safelink/features/results/reason_tiles.dart';
import 'package:safelink/l10n/generated/app_localizations.dart';

// Autorisations d'une appli en mots de tous les jours (04/12/2026, remarque
// du porteur : « READ_SMS » ne dit rien au citoyen lambda). Seules les
// autorisations sensibles sont nommées, chacune avec son image ; les
// ordinaires (Internet, notifications…) sont seulement comptées. Le nom
// Android reste entre parenthèses dans les détails techniques.

/// Autorisation sensible, dite simplement.
typedef PlainPermission = ({IconData icon, String label, int rank});

/// Autorisation sensible de [permission] (nom Android complet) ; `null` si
/// elle est ordinaire ou inconnue. `rank` : 0 pour les plus dangereuses.
PlainPermission? plainPermission(String permission, AppLocalizations l10n) {
  PlainPermission p(IconData icon, String label, int rank) =>
      (icon: icon, label: label, rank: rank);
  const android = 'android.permission.';
  final name = permission.startsWith(android)
      ? permission.substring(android.length)
      : permission;
  return switch (name) {
    'READ_SMS' ||
    'RECEIVE_SMS' ||
    'RECEIVE_MMS' ||
    'RECEIVE_WAP_PUSH' => p(SafeIcons.sms, l10n.permSms, 0),
    'BIND_ACCESSIBILITY_SERVICE' => p(
      SafeIcons.accessibility,
      l10n.permAccessibility,
      0,
    ),
    'BIND_NOTIFICATION_LISTENER_SERVICE' => p(
      SafeIcons.notifications,
      l10n.permNotifications,
      0,
    ),
    'BIND_DEVICE_ADMIN' => p(SafeIcons.lock, l10n.permAdmin, 0),
    'SYSTEM_ALERT_WINDOW' => p(SafeIcons.layers, l10n.permOverlay, 0),
    'REQUEST_INSTALL_PACKAGES' ||
    'INSTALL_PACKAGES' => p(SafeIcons.installMobile, l10n.permInstall, 0),
    'SEND_SMS' => p(SafeIcons.sms, l10n.permSendSms, 1),
    'CALL_PHONE' || 'CALL_PRIVILEGED' => p(SafeIcons.call, l10n.permCalls, 1),
    'MANAGE_EXTERNAL_STORAGE' => p(SafeIcons.folderOpen, l10n.permAllFiles, 1),
    'ACCESS_BACKGROUND_LOCATION' => p(
      SafeIcons.place,
      l10n.permLocationBackground,
      1,
    ),
    'RECORD_AUDIO' => p(SafeIcons.mic, l10n.permMicro, 1),
    'READ_CALL_LOG' ||
    'WRITE_CALL_LOG' ||
    'PROCESS_OUTGOING_CALLS' => p(SafeIcons.call, l10n.permCallLog, 2),
    'ANSWER_PHONE_CALLS' ||
    'READ_PHONE_STATE' ||
    'READ_PHONE_NUMBERS' => p(SafeIcons.phone, l10n.permPhoneState, 2),
    'READ_CONTACTS' ||
    'WRITE_CONTACTS' => p(SafeIcons.contacts, l10n.permContacts, 2),
    'GET_ACCOUNTS' => p(SafeIcons.account, l10n.permAccounts, 2),
    'ACCESS_FINE_LOCATION' ||
    'ACCESS_COARSE_LOCATION' => p(SafeIcons.place, l10n.permLocation, 2),
    'CAMERA' => p(SafeIcons.camera, l10n.permCamera, 2),
    'READ_EXTERNAL_STORAGE' ||
    'WRITE_EXTERNAL_STORAGE' ||
    'READ_MEDIA_IMAGES' ||
    'READ_MEDIA_VIDEO' ||
    'READ_MEDIA_AUDIO' ||
    'READ_MEDIA_VISUAL_USER_SELECTED' => p(
      SafeIcons.photoLibrary,
      l10n.permMedia,
      2,
    ),
    'REQUEST_DELETE_PACKAGES' => p(SafeIcons.delete, l10n.permUninstall, 2),
    'QUERY_ALL_PACKAGES' => p(SafeIcons.apps, l10n.permAppsList, 3),
    'READ_CALENDAR' ||
    'WRITE_CALENDAR' => p(SafeIcons.event, l10n.permCalendar, 3),
    'BODY_SENSORS' ||
    'BODY_SENSORS_BACKGROUND' ||
    'ACTIVITY_RECOGNITION' => p(SafeIcons.fingerprint, l10n.permBody, 3),
    'BLUETOOTH_SCAN' ||
    'BLUETOOTH_CONNECT' ||
    'NEARBY_WIFI_DEVICES' => p(SafeIcons.wifi, l10n.permNearby, 3),
    'WRITE_SETTINGS' ||
    'WRITE_SECURE_SETTINGS' => p(SafeIcons.settings, l10n.permSettings, 3),
    _ => null,
  };
}

/// Autorisations sensibles de [permissions], une ligne par phrase (deux
/// autorisations qui disent la même chose n'en font qu'une), les plus
/// dangereuses d'abord (puis par ordre alphabétique) ; et le nombre des
/// autres.
({List<PlainPermission> sensitive, int ordinary}) sortPermissions(
  Iterable<String> permissions,
  AppLocalizations l10n,
) {
  final byLabel = <String, PlainPermission>{};
  var ordinary = 0;
  for (final permission in permissions) {
    final plain = plainPermission(permission, l10n);
    if (plain == null) {
      ordinary++;
    } else {
      byLabel.putIfAbsent(plain.label, () => plain);
    }
  }
  final sensitive = byLabel.values.toList()
    ..sort((a, b) {
      final byRank = a.rank.compareTo(b.rank);
      return byRank != 0 ? byRank : a.label.compareTo(b.label);
    });
  return (sensitive: sensitive, ordinary: ordinary);
}

/// Nom d'une autorisation pour les détails techniques : la phrase simple
/// suivie du nom Android, ou le nom Android seul.
String permissionDetail(String permission, AppLocalizations l10n) {
  const android = 'android.permission.';
  final name = permission.startsWith(android)
      ? permission.substring(android.length)
      : permission;
  final plain = plainPermission(permission, l10n);
  return plain == null ? name : '${plain.label} ($name)';
}

/// Section « Ce qu'elle peut faire » : les autorisations sensibles en
/// images et en mots simples, puis le nombre des ordinaires.
class PermissionsView extends StatelessWidget {
  const new({required this.permissions, this.beforeInstall = false, super.key});

  /// Noms Android des autorisations.
  final Set<String> permissions;

  /// Vrai pour un fichier APK pas encore installé.
  final bool beforeInstall;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = SafeLinkColors.of(context);
    final (:sensitive, :ordinary) = sortPermissions(permissions, l10n);
    final secondary = theme.textTheme.bodyMedium?.copyWith(
      color: colors.textSecondary,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            beforeInstall ? l10n.permWillDoTitle : l10n.permCanDoTitle,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(height: 8),
        if (permissions.isEmpty)
          Text(l10n.permNone, style: theme.textTheme.bodyLarge)
        else if (sensitive.isEmpty)
          Text(l10n.permNothingSensitive, style: theme.textTheme.bodyLarge)
        else ...[
          for (final permission in sensitive)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  PictoBadge(
                    icon: permission.icon,
                    color: switch (permission.rank) {
                      0 => colors.danger,
                      1 => colors.warning,
                      _ => theme.colorScheme.primary,
                    },
                    size: 36,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      permission.label,
                      style: theme.textTheme.bodyLarge,
                    ),
                  ),
                ],
              ),
            ),
          if (ordinary > 0) Text(l10n.permOrdinary(ordinary), style: secondary),
        ],
        if (sensitive.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(l10n.permHint, style: secondary),
        ],
      ],
    );
  }
}
