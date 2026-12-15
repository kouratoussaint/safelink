import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/core/feedback/taps.dart';
import 'package:safelink/core/icons/safe_icons.dart';
import 'package:safelink/core/platform/iphone_store.dart';
import 'package:safelink/core/theme/safelink_colors.dart';
import 'package:safelink/core/widgets/action_sheet.dart';
import 'package:safelink/core/widgets/lumiere.dart';
import 'package:safelink/core/widgets/top_toast.dart';
import 'package:safelink/features/community/alert_detail_screen.dart';
import 'package:safelink/features/community/community_api.dart';
import 'package:safelink/features/community/photo_views.dart';
import 'package:safelink/features/community/report_sheet.dart';
import 'package:safelink/features/feedback/feedback_mail.dart';
import 'package:safelink/l10n/generated/app_localizations.dart';

// Alertes de la communauté présentées telles qu'elles ont été analysées
// (demande du porteur du 08/12/2026) : un lien comme un lien, un message
// comme une bulle de discussion, une appli comme une appli, un numéro en
// grand. Jamais cliquables : les liens sont neutralisés (`site[.]com`).

/// Couleur et fond d'un niveau d'alerte.
(Color, Color) alertColors(String level, SafeLinkColors colors) =>
    level == 'danger'
    ? (colors.danger, colors.dangerSoft)
    : (colors.warning, colors.warningSoft);

/// Icône d'un type d'élément.
IconData alertKindIcon(ReportKind kind) => switch (kind) {
  ReportKind.link => SafeIcons.link,
  ReportKind.phone => SafeIcons.phone,
  ReportKind.message => SafeIcons.sms,
  ReportKind.document => SafeIcons.description,
  ReportKind.app => iphoneApp ? SafeIcons.apps : SafeIcons.android,
  ReportKind.photo => SafeIcons.photoLibrary,
};

/// Nom d'un type d'élément.
String alertKindLabel(ReportKind kind, AppLocalizations l10n) => switch (kind) {
  ReportKind.link => l10n.alertKindLink,
  ReportKind.phone => l10n.alertKindPhone,
  ReportKind.message => l10n.alertKindMessage,
  ReportKind.document => l10n.alertKindDocument,
  ReportKind.app => l10n.alertKindApp,
  ReportKind.photo => l10n.alertKindPhoto,
};

/// « il y a 2 h », « hier », « il y a 3 j »…
String alertAgo(DateTime at, DateTime now, AppLocalizations l10n) {
  final diff = now.difference(at);
  if (diff.inMinutes < 1) return l10n.alertAgoNow;
  if (diff.inHours < 1) return l10n.alertAgoMinutes('${diff.inMinutes}');
  if (diff.inDays < 1) return l10n.alertAgoHours('${diff.inHours}');
  if (diff.inDays == 1) return l10n.alertAgoYesterday;
  return l10n.alertAgoDays('${diff.inDays}');
}

/// « Signalé par N personnes ».
String alertPeople(CommunityAlert alert, AppLocalizations l10n) =>
    alert.people <= 1
    ? l10n.alertPeopleOne
    : l10n.alertPeople('${alert.people}');

/// Lien neutralisé, coupé en site et chemin.
(String, String) neutralLink(String link) {
  final bare = link.replaceFirst(RegExp('^https?://'), '');
  final slash = bare.indexOf('/');
  final host = slash < 0 ? bare : bare.substring(0, slash);
  final path = slash < 0 ? '' : bare.substring(slash);
  return (host.replaceAll('.', '[.]'), path);
}

/// L'élément d'une alerte, présenté selon son type. [compact] : quelques
/// lignes pour la liste ; sinon en entier, pour la fiche.
class AlertElementView extends StatelessWidget {
  const new({required this.alert, this.compact = true, super.key});

  final CommunityAlert alert;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = SafeLinkColors.of(context);
    final l10n = AppLocalizations.of(context);
    final (accent, soft) = alertColors(alert.level, colors);
    final mono = theme.textTheme.bodyMedium?.copyWith(
      fontFamily: 'monospace',
      fontWeight: FontWeight.w700,
    );
    switch (alert.kind) {
      case ReportKind.link:
        final (host, path) = neutralLink(alert.element);
        return _Box(
          dashed: true,
          child: Row(
            children: [
              _IconSquare(icon: SafeIcons.link, color: accent, soft: soft),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(host, style: mono),
                    if (path.isNotEmpty)
                      Text(
                        path,
                        maxLines: compact ? 1 : null,
                        overflow: compact ? TextOverflow.ellipsis : null,
                        style: mono?.copyWith(
                          fontWeight: FontWeight.w500,
                          color: colors.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        );
      case ReportKind.message:
        return Align(
          alignment: Alignment.centerLeft,
          child: FractionallySizedBox(
            widthFactor: compact ? 0.94 : 0.9,
            alignment: Alignment.centerLeft,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: theme.brightness == Brightness.dark
                    ? const Color(0xFF1F3B2E)
                    : const Color(0xFFE7F6E9),
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(4),
                  topRight: Radius.circular(10),
                  bottomLeft: Radius.circular(10),
                  bottomRight: Radius.circular(10),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 9, 12, 9),
                child: Text(
                  alert.excerpt ?? alert.element,
                  maxLines: compact ? 3 : null,
                  overflow: compact ? TextOverflow.ellipsis : null,
                  style: theme.textTheme.bodyMedium?.copyWith(height: 1.4),
                ),
              ),
            ),
          ),
        );
      case ReportKind.app:
        final name = alert.element.trim();
        final initials = name
            .replaceAll(RegExp('[^A-Za-zÀ-ÿ0-9 ]'), '')
            .split(' ')
            .where((w) => w.isNotEmpty)
            .take(2)
            .map((w) => w.characters.first.toUpperCase())
            .join();
        return _Box(
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  gradient: LinearGradient(
                    colors: [accent, accent.withValues(alpha: 0.65)],
                  ),
                ),
                child: Text(
                  initials.isEmpty ? '?' : initials,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('« $name »', style: theme.textTheme.titleSmall),
                    Text(
                      l10n.alertFakeApp,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      case ReportKind.phone:
        return _Box(
          child: Row(
            children: [
              _IconSquare(icon: SafeIcons.phone, color: accent, soft: soft),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  groupDigits(alert.element),
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
            ],
          ),
        );
      case ReportKind.photo:
        final path = alert.imagePath;
        if (path == null) {
          // Publiée sans la capture : le texte lu, comme un message.
          return AlertElementView(alert: alert.asMessage(), compact: compact);
        }
        return _AlertPhoto(path: path, height: compact ? 160 : 420);
      case ReportKind.document:
        return _Box(
          child: Row(
            children: [
              _IconSquare(
                icon: SafeIcons.description,
                color: accent,
                soft: soft,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  alert.element,
                  maxLines: compact ? 2 : null,
                  overflow: compact ? TextOverflow.ellipsis : null,
                  style: theme.textTheme.titleSmall,
                ),
              ),
            ],
          ),
        );
    }
  }
}

class _AlertPhoto extends ConsumerWidget {
  const new({required this.path, required this.height});

  final String path;
  final double height;

  @override
  Widget build(BuildContext context, WidgetRef ref) => PhotoThumbnail(
    image: ref.watch(alertImageProvider(path)),
    label: AppLocalizations.of(context).alertPhotoLabel,
    height: height,
  );
}

class _Box extends StatelessWidget {
  const new({required this.child, this.dashed = false});

  final Widget child;
  final bool dashed;

  @override
  Widget build(BuildContext context) {
    final colors = SafeLinkColors.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.canvas,
        borderRadius: BorderRadius.circular(8),
        border: dashed ? Border.all(color: colors.divider, width: 1.5) : null,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: child,
      ),
    );
  }
}

class _IconSquare extends StatelessWidget {
  const new({required this.icon, required this.color, required this.soft});

  final IconData icon;
  final Color color;
  final Color soft;

  @override
  Widget build(BuildContext context) => Container(
    width: 32,
    height: 32,
    decoration: BoxDecoration(
      color: soft,
      borderRadius: BorderRadius.circular(9),
    ),
    child: Icon(icon, size: 18, color: color),
  );
}

/// Étiquette « Danger » ou « Attention ».
class AlertLevelChip extends StatelessWidget {
  const new({required this.level, super.key});

  final String level;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final (accent, soft) = alertColors(level, SafeLinkColors.of(context));
    return DecoratedBox(
      decoration: BoxDecoration(
        color: soft,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(SafeIcons.warning, size: 13, color: accent),
            const SizedBox(width: 4),
            Text(
              level == 'danger'
                  ? l10n.alertLevelDanger
                  : l10n.alertLevelAttention,
              style: Theme.of(context).textTheme.labelSmall
                  ?.copyWith(color: accent, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }
}

/// Ligne d'une alerte dans la liste (DA « Lumière », piste C) : vignette
/// carrée à gauche (capture, bulle du message ou icône du type) entourée
/// de la couleur de la gravité ; niveau, titre, description et méta à
/// droite. Toucher ouvre la fiche.
class AlertListRow extends ConsumerWidget {
  const new({required this.alert, this.onTap, this.now, super.key});

  final CommunityAlert alert;
  final VoidCallback? onTap;

  /// Heure de référence (tests).
  final DateTime? now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final severity = alert.level == 'danger'
        ? Severity.danger
        : Severity.attention;
    final path = alert.imagePath;
    final bytes = path == null
        ? null
        : ref.watch(alertImageProvider(path)).value;
    final expires = alert.expiresAt;
    return AlertRow(
      thumb: AlertThumb(
        severity: severity,
        typeIcon: alertKindIcon(alert.kind),
        image: bytes == null ? null : MemoryImage(bytes),
        bubble: switch (alert.kind) {
          ReportKind.message ||
          ReportKind.photo => alert.excerpt ?? alert.element,
          _ => null,
        },
      ),
      severity: severity,
      severityWord: alert.level == 'danger'
          ? l10n.alertLevelDanger
          : l10n.alertLevelAttention,
      leadingBadges: [
        if (alert.pinned) TagChip(l10n.alertPinned, icon: SafeIcons.pushPin),
        if (expires != null) TagChip(l10n.alertUntil(alertDateShort(expires))),
      ],
      title: alert.title,
      description: alert.body,
      meta: [
        alertAgo(alert.publishedAt, now ?? DateTime.now(), l10n),
        alertPeople(alert, l10n),
      ].join(' · '),
      onTap: onTap,
      onLongPress: () => _actions(context, ref),
      longPressHint: l10n.longPressHint,
    );
  }

  /// Appui long : ouvrir, prévenir un proche, « reçu aussi », copier.
  void _actions(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final confirmed = ref.read(confirmedAlertsProvider).contains(alert.id);
    final onTap = this.onTap;
    unawaited(
      showActionSheet(
        context,
        title: alert.title,
        subtitle: alertPeople(alert, l10n),
        actions: [
          if (onTap != null)
            SheetAction(
              icon: SafeIcons.chevronRight,
              label: l10n.longPressOpen,
              onSelected: onTap,
            ),
          SheetAction(
            icon: SafeIcons.share,
            label: l10n.alertWarnRelative,
            onSelected: () => unawaited(warnRelative(ref, l10n, alert)),
          ),
          if (!confirmed)
            SheetAction(
              icon: SafeIcons.groups,
              label: l10n.alertReceivedToo,
              onSelected: () =>
                  unawaited(confirmAlertReceived(context, ref, alert)),
            ),
          SheetAction(
            icon: SafeIcons.copy,
            label: l10n.longPressCopyElement,
            onSelected: () {
              unawaited(copyWithTap(alertShareElement(alert)));
              Toaster.of(context)
                  .showSnackBar(SnackBar(content: Text(l10n.longPressCopied)));
            },
          ),
          if (ref.read(contactAddressProvider) != null)
            SheetAction(
              icon: SafeIcons.flag,
              label: l10n.alertReport,
              onSelected: () =>
                  unawaited(reportAlertProblem(context, ref, alert)),
            ),
          SheetAction(
            icon: SafeIcons.visibilityOff,
            label: l10n.alertHide,
            onSelected: () => unawaited(hideAlert(context, ref, alert)),
          ),
        ],
      ),
    );
  }
}

/// Date courte : « 08/12 ».
String alertDateShort(DateTime date) {
  final d = date.toLocal();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(d.day)}/${two(d.month)}';
}
