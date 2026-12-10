import 'package:safelink/l10n/generated/app_localizations.dart';

// Motifs de refus d'un signalement (console du 10/12/2026) : choisis par
// l'équipe, montrés à la personne qui a signalé avec des mots bienveillants
// dans « Mes signalements ».

/// Motif d'un refus, choisi en un geste.
enum RejectReason {
  notScam('not_scam'),
  duplicate('duplicate'),
  notEnough('not_enough'),
  personalInfo('personal_info'),
  other('other');

  new(this.code);

  /// Code envoyé au serveur.
  final String code;

  /// Motif à partir de son code ; `null` s'il est inconnu.
  static RejectReason? of(String? code) =>
      values.where((r) => r.code == code).firstOrNull;

  /// Nom du motif dans la console.
  String label(AppLocalizations l10n) => switch (this) {
    notScam => l10n.consoleReasonNotScam,
    duplicate => l10n.consoleReasonDuplicate,
    notEnough => l10n.consoleReasonNotEnough,
    personalInfo => l10n.consoleReasonPersonal,
    other => l10n.consoleReasonOther,
  };

  /// Phrase bienveillante montrée à la personne qui a signalé.
  String reply(AppLocalizations l10n) => switch (this) {
    notScam => l10n.reportReplyNotScam,
    duplicate => l10n.reportReplyDuplicate,
    notEnough => l10n.reportReplyNotEnough,
    personalInfo => l10n.reportReplyPersonal,
    other => l10n.reportReplyOther,
  };
}
