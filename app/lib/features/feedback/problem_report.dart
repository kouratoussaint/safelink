import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:safelink/core/build_info.dart';
import 'package:safelink/core/icons/safe_icons.dart';
import 'package:safelink/core/settings/preferences.dart';
import 'package:safelink/core/theme/safelink_colors.dart';
import 'package:safelink/core/widgets/surfaces.dart';
import 'package:safelink/features/feedback/crash_report.dart';
import 'package:safelink/features/feedback/feedback_mail.dart';
import 'package:safelink/features/results/reason_tiles.dart';
import 'package:safelink/features/results/share_card.dart';
import 'package:safelink/l10n/generated/app_localizations.dart';

// « Signaler un problème » (issue #77) : un e-mail prêt, avec seulement les
// versions de SafeLink et d'Android et l'endroit d'où il part ; jamais un
// lien, un message ou l'historique. L'utilisateur décrit le problème.

/// Endroit d'où part le signalement.
enum ProblemPlace {
  /// Paramètres.
  settings,

  /// Écran « L'analyse n'a pas abouti ».
  analysisError,
}

/// Texte de l'e-mail « Signaler un problème ».
String problemReportBody(
  AppLocalizations l10n, {
  required String appVersion,
  required String? android,
  required ProblemPlace place,
  String? lastError,
}) {
  final body = l10n.problemBody(appVersion, android ?? '?', switch (place) {
    ProblemPlace.settings => l10n.problemPlaceSettings,
    ProblemPlace.analysisError => l10n.problemPlaceAnalysisError,
  });
  if (lastError == null) return body;
  // La dernière erreur vient avant « Ce qui s'est passé : ».
  final cut = body.lastIndexOf('\n\n');
  return cut < 0
      ? '$body$lastError'
      : '${body.substring(0, cut)}\n$lastError${body.substring(cut + 1)}';
}

/// Version de l'appli ; `null` si Android ne l'a pas donnée.
Future<PackageInfo?> _packageInfo(WidgetRef ref) async {
  try {
    return await ref.read(packageInfoProvider.future);
  } on Exception {
    return null;
  }
}

Future<void> _write(
  BuildContext context,
  WidgetRef ref,
  String to,
  ProblemPlace place,
) async {
  final l10n = AppLocalizations.of(context);
  final info = await _packageInfo(ref);
  final android = await ref.read(outgoingShareProvider).systemVersion();
  // Erreur de ces 7 derniers jours : ajoutée pour aider l'équipe.
  final crash = recentCrash(
    ref.read(sharedPreferencesProvider),
    DateTime.now(),
  );
  if (!context.mounted) return;
  await writeFeedbackMail(
    context,
    ref,
    to: to,
    title: l10n.problemTitle,
    intro: l10n.problemIntro,
    subject: l10n.problemSubject,
    body: problemReportBody(
      l10n,
      appVersion: info == null ? '?' : '${info.version} (${info.buildNumber})',
      android: android,
      place: place,
      lastError: crash == null
          ? null
          : l10n.problemLastError(crashDate(crash.at), crash.summary),
    ),
  );
}

/// Ligne « Signaler un problème » des Paramètres, cachée sans adresse de
/// contact.
class ReportProblemRow extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final to = ref.watch(contactAddressProvider);
    if (to == null) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    return CardRow(
      leading: PictoBadge(
        icon: SafeIcons.bug,
        color: SafeLinkColors.of(context).textSecondary,
        size: 40,
      ),
      title: l10n.problemTile,
      subtitle: l10n.problemTileSubtitle,
      onTap: () => _write(context, ref, to, ProblemPlace.settings),
    );
  }
}

/// Bouton « Signaler un problème » de l'écran d'erreur, caché sans adresse
/// de contact.
class ReportProblemButton extends ConsumerWidget {
  const new({required this.place, super.key});

  final ProblemPlace place;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final to = ref.watch(contactAddressProvider);
    if (to == null) return const SizedBox.shrink();
    return TextButton.icon(
      icon: const Icon(SafeIcons.bug),
      label: Text(AppLocalizations.of(context).problemTile),
      onPressed: () => _write(context, ref, to, place),
    );
  }
}
