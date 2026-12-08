import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/core/icons/safe_icons.dart';
import 'package:safelink/core/theme/safelink_colors.dart';
import 'package:safelink/features/community/community_api.dart';
import 'package:safelink/features/community/photo_views.dart';
import 'package:safelink/features/community/report_sheet.dart';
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
  ReportKind.app => SafeIcons.android,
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
                  topRight: Radius.circular(14),
                  bottomLeft: Radius.circular(14),
                  bottomRight: Radius.circular(14),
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
                  borderRadius: BorderRadius.circular(12),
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
        borderRadius: BorderRadius.circular(12),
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
        borderRadius: BorderRadius.circular(10),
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

/// Carte compacte d'une alerte, pour la liste : niveau, type, ancienneté,
/// titre, élément tel qu'analysé, nombre de personnes. Toucher ouvre la
/// fiche.
class AlertCompactCard extends StatelessWidget {
  const new({required this.alert, this.onTap, this.now, super.key});

  final CommunityAlert alert;
  final VoidCallback? onTap;

  /// Heure de référence (tests).
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = SafeLinkColors.of(context);
    final (accent, _) = alertColors(alert.level, colors);
    final small = theme.textTheme.labelSmall?.copyWith(
      color: colors.textSecondary,
      fontWeight: FontWeight.w600,
    );
    return Material(
      color: theme.colorScheme.surface,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      elevation: 0,
      child: InkWell(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            boxShadow: colors.cardShadow,
          ),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(width: 6, color: accent),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            if (alert.pinned) ...[
                              Semantics(
                                label: l10n.alertPinned,
                                child: Icon(
                                  SafeIcons.pin,
                                  size: 16,
                                  color: accent,
                                ),
                              ),
                              const SizedBox(width: 6),
                            ],
                            AlertLevelChip(level: alert.level),
                            const SizedBox(width: 8),
                            Icon(
                              alertKindIcon(alert.kind),
                              size: 14,
                              color: colors.textSecondary,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              alertKindLabel(alert.kind, l10n),
                              style: small,
                            ),
                            const Spacer(),
                            Text(
                              alertAgo(
                                alert.publishedAt,
                                now ?? DateTime.now(),
                                l10n,
                              ),
                              style: small,
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          alert.title,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        AlertElementView(alert: alert),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Icon(
                              SafeIcons.groups,
                              size: 14,
                              color: colors.textSecondary,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                alertPeople(alert, l10n),
                                style: small,
                              ),
                            ),
                            Icon(
                              SafeIcons.chevronRight,
                              size: 16,
                              color: colors.textSecondary,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
