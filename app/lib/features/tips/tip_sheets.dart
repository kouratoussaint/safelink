import 'package:material_ui/material_ui.dart';
import 'package:safelink/core/icons/safe_icons.dart';
import 'package:safelink/core/illustrations/illustration.dart';
import 'package:safelink/core/speech/speaker.dart';
import 'package:safelink/l10n/generated/app_localizations.dart';
import 'package:safelink_engine/safelink_engine.dart';

/// Ligne d'une fiche : pictogramme, mots courts ; `forbid` pour une
/// interdiction (« ne … jamais »), dessinée avec le signe interdit.
typedef TipLine = ({IconData icon, String text, bool forbid});

/// Fiche de prévention : le piège, ses signes, et que faire.
@immutable
final class TipSheet {
  const new({
    required this.id,
    required this.icon,
    required this.level,
    required this.title,
    required this.trap,
    required this.signs,
    required this.actions,
    this.signsTitle,
    this.actionsTitle,
    this.situation,
    this.steps = const [],
    this.example,
    this.imagePath,
    this.imageAlt,
  });

  /// Identifiant stable, utilisé dans l'adresse de la fiche.
  final String id;
  final IconData icon;

  /// Gravité du piège, qui fixe la couleur.
  final RiskLevel level;
  final String title;
  final String trap;
  final List<TipLine> signs;
  final List<TipLine> actions;

  /// Titres propres à une fiche (« Tout de suite », « Ensuite »).
  final String? signsTitle;
  final String? actionsTitle;

  /// Situation en une phrase (« Si un faux agent vous demande… »), en tête
  /// de l'image partagée ; à défaut, [trap].
  final String? situation;

  /// « Comment ça se passe », étape par étape.
  final List<String> steps;

  /// Exemple de message (inventé, inspiré de signalements reçus).
  final String? example;

  /// Image d'une fiche écrite dans la console (dossier `contenus`) et sa
  /// description lue à voix haute.
  final String? imagePath;
  final String? imageAlt;

  /// Illustration de la vignette et de la fiche.
  Illustrations get illustration => switch (id) {
    'victime' => Illustrations.help,
    'codes' => Illustrations.code,
    'transfert' => Illustrations.money,
    'ussd' => Illustrations.ussd,
    'agents' => Illustrations.agent,
    'applis' => Illustrations.fakeApp,
    'gains' => Illustrations.gift,
    'emploi' => Illustrations.job,
    'liens' => Illustrations.link,
    'qr' => Illustrations.qr,
    'urgence' => Illustrations.clock,
    _ => Illustrations.safe,
  };

  /// Texte lu par « Écouter ».
  String speech(AppLocalizations l10n) => [
    title,
    trap,
    if (steps.isNotEmpty) l10n.tipHowItGoes,
    ...steps,
    signsTitle ?? l10n.tipSigns,
    for (final s in signs) s.text,
    actionsTitle ?? l10n.tipActions,
    for (final a in actions) a.text,
  ].map(spokenSentence).join(' ');
}

TipLine _l(IconData icon, String text, {bool forbid = false}) =>
    (icon: icon, text: text, forbid: forbid);

/// Fiches de prévention, la fiche d'urgence d'abord.
List<TipSheet> tipSheets(AppLocalizations l10n) => [
  TipSheet(
    id: 'victime',
    icon: SafeIcons.emergency,
    level: RiskLevel.danger,
    title: l10n.tipVictimeTitle,
    trap: l10n.tipVictimeTrap,
    signsTitle: l10n.tipVictimNow,
    actionsTitle: l10n.tipVictimThen,
    signs: [
      _l(SafeIcons.lockReset, l10n.tipVictimeSign1),
      _l(SafeIcons.supportAgent, l10n.tipVictimeSign2),
      _l(SafeIcons.delete, l10n.tipVictimeSign3),
    ],
    actions: [
      _l(SafeIcons.campaign, l10n.tipVictimeAction1),
      _l(SafeIcons.save, l10n.tipVictimeAction2),
      _l(SafeIcons.groups, l10n.tipVictimeAction3),
    ],
  ),
  TipSheet(
    id: 'codes',
    icon: SafeIcons.password,
    level: RiskLevel.danger,
    title: l10n.tipCodesTitle,
    trap: l10n.tipCodesTrap,
    signs: [
      _l(SafeIcons.sms, l10n.tipCodesSign1),
      _l(SafeIcons.badge, l10n.tipCodesSign2),
      _l(SafeIcons.timer, l10n.tipCodesSign3),
    ],
    actions: [
      _l(SafeIcons.password, l10n.tipCodesAction1, forbid: true),
      _l(SafeIcons.callEnd, l10n.tipCodesAction2),
      _l(SafeIcons.supportAgent, l10n.tipCodesAction3),
    ],
  ),
  TipSheet(
    id: 'transfert',
    icon: SafeIcons.exchange,
    level: RiskLevel.danger,
    title: l10n.tipTransfertTitle,
    trap: l10n.tipTransfertTrap,
    signs: [
      _l(SafeIcons.sms, l10n.tipTransfertSign1),
      _l(SafeIcons.wallet, l10n.tipTransfertSign2),
      _l(SafeIcons.phoneInTalk, l10n.tipTransfertSign3),
    ],
    actions: [
      _l(SafeIcons.wallet, l10n.tipTransfertAction1),
      _l(SafeIcons.moneyOff, l10n.tipTransfertAction2, forbid: true),
      _l(SafeIcons.supportAgent, l10n.tipTransfertAction3),
    ],
  ),
  TipSheet(
    id: 'ussd',
    icon: SafeIcons.dialpad,
    level: RiskLevel.danger,
    title: l10n.tipUssdTitle,
    trap: l10n.tipUssdTrap,
    signs: [
      _l(SafeIcons.dialpad, l10n.tipUssdSign1),
      _l(SafeIcons.badge, l10n.tipUssdSign2),
      _l(SafeIcons.gift, l10n.tipUssdSign3),
    ],
    actions: [
      _l(SafeIcons.phoneDisabled, l10n.tipUssdAction1, forbid: true),
      _l(SafeIcons.callEnd, l10n.tipUssdAction2),
      _l(SafeIcons.supportAgent, l10n.tipUssdAction3),
    ],
  ),
  TipSheet(
    id: 'agents',
    icon: SafeIcons.supportAgent,
    level: RiskLevel.danger,
    title: l10n.tipAgentsTitle,
    trap: l10n.tipAgentsTrap,
    signs: [
      _l(SafeIcons.personSearch, l10n.tipAgentsSign1),
      _l(SafeIcons.password, l10n.tipAgentsSign2),
      _l(SafeIcons.lockClock, l10n.tipAgentsSign3),
    ],
    actions: [
      _l(SafeIcons.callEnd, l10n.tipAgentsAction1),
      _l(SafeIcons.supportAgent, l10n.tipAgentsAction2),
      _l(SafeIcons.password, l10n.tipAgentsAction3, forbid: true),
    ],
  ),
  TipSheet(
    id: 'applis',
    icon: SafeIcons.installMobile,
    level: RiskLevel.danger,
    title: l10n.tipApplisTitle,
    trap: l10n.tipApplisTrap,
    signs: [
      _l(SafeIcons.installMobile, l10n.tipApplisSign1),
      _l(SafeIcons.adminPanel, l10n.tipApplisSign2),
      _l(SafeIcons.gift, l10n.tipApplisSign3),
    ],
    actions: [
      _l(SafeIcons.playStore, l10n.tipApplisAction1),
      _l(SafeIcons.delete, l10n.tipApplisAction2),
      _l(SafeIcons.groups, l10n.tipApplisAction3),
    ],
  ),
  TipSheet(
    id: 'gains',
    icon: SafeIcons.gift,
    level: RiskLevel.attention,
    title: l10n.tipGainsTitle,
    trap: l10n.tipGainsTrap,
    signs: [
      _l(SafeIcons.trophy, l10n.tipGainsSign1),
      _l(SafeIcons.payments, l10n.tipGainsSign2),
      _l(SafeIcons.password, l10n.tipGainsSign3),
    ],
    actions: [
      _l(SafeIcons.moneyOff, l10n.tipGainsAction1, forbid: true),
      _l(SafeIcons.delete, l10n.tipGainsAction2),
      _l(SafeIcons.block, l10n.tipGainsAction3),
    ],
  ),
  TipSheet(
    id: 'emploi',
    icon: SafeIcons.work,
    level: RiskLevel.attention,
    title: l10n.tipEmploiTitle,
    trap: l10n.tipEmploiTrap,
    signs: [
      _l(SafeIcons.work, l10n.tipEmploiSign1),
      _l(SafeIcons.payments, l10n.tipEmploiSign2),
      _l(SafeIcons.forum, l10n.tipEmploiSign3),
    ],
    actions: [
      _l(SafeIcons.moneyOff, l10n.tipEmploiAction1, forbid: true),
      _l(SafeIcons.verified, l10n.tipEmploiAction2),
      _l(SafeIcons.groups, l10n.tipEmploiAction3),
    ],
  ),
  TipSheet(
    id: 'liens',
    icon: SafeIcons.link,
    level: RiskLevel.attention,
    title: l10n.tipLiensTitle,
    trap: l10n.tipLiensTrap,
    signs: [
      _l(SafeIcons.spellcheck, l10n.tipLiensSign1),
      _l(SafeIcons.visibilityOff, l10n.tipLiensSign2),
      _l(SafeIcons.touch, l10n.tipLiensSign3),
    ],
    actions: [
      _l(SafeIcons.shield, l10n.tipLiensAction1),
      _l(SafeIcons.doNotTouch, l10n.tipLiensAction2, forbid: true),
      _l(SafeIcons.apps, l10n.tipLiensAction3),
    ],
  ),
  TipSheet(
    id: 'qr',
    icon: SafeIcons.qrCode,
    level: RiskLevel.attention,
    title: l10n.tipQrTitle,
    trap: l10n.tipQrTrap,
    signs: [
      _l(SafeIcons.qrCode, l10n.tipQrSign1),
      _l(SafeIcons.payments, l10n.tipQrSign2),
      _l(SafeIcons.timer, l10n.tipQrSign3),
    ],
    actions: [
      _l(SafeIcons.search, l10n.tipQrAction1),
      _l(SafeIcons.moneyOff, l10n.tipQrAction2, forbid: true),
      _l(SafeIcons.storefront, l10n.tipQrAction3),
    ],
  ),
  TipSheet(
    id: 'urgence',
    icon: SafeIcons.timer,
    level: RiskLevel.attention,
    title: l10n.tipUrgenceTitle,
    trap: l10n.tipUrgenceTrap,
    signs: [
      _l(SafeIcons.timer, l10n.tipUrgenceSign1),
      _l(SafeIcons.lockClock, l10n.tipUrgenceSign2),
      _l(SafeIcons.touch, l10n.tipUrgenceSign3),
    ],
    actions: [
      _l(SafeIcons.hourglass, l10n.tipUrgenceAction1),
      _l(SafeIcons.shield, l10n.tipUrgenceAction2),
      _l(SafeIcons.groups, l10n.tipUrgenceAction3),
    ],
  ),
];
