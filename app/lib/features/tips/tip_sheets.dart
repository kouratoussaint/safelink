import 'package:material_ui/material_ui.dart';
import 'package:safelink/core/icons/safe_icons.dart';
import 'package:safelink/core/illustrations/illustration.dart';
import 'package:safelink/core/platform/iphone_store.dart';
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
    'proche' => Illustrations.money,
    'whatsapp' => Illustrations.code,
    'pret' => Illustrations.money,
    'vente' => Illustrations.gift,
    'placement' => Illustrations.money,
    'colis' => Illustrations.gift,
    'virus' => Illustrations.fakeApp,
    'bourse' => Illustrations.job,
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
    situation: l10n.tipVictimeSituation,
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
    situation: l10n.tipCodesSituation,
    steps: [l10n.tipCodesStep1, l10n.tipCodesStep2, l10n.tipCodesStep3],
    example: l10n.tipCodesExample,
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
    situation: l10n.tipTransfertSituation,
    steps: [
      l10n.tipTransfertStep1,
      l10n.tipTransfertStep2,
      l10n.tipTransfertStep3,
    ],
    example: l10n.tipTransfertExample,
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
    situation: l10n.tipUssdSituation,
    steps: [l10n.tipUssdStep1, l10n.tipUssdStep2, l10n.tipUssdStep3],
    example: l10n.tipUssdExample,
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
    situation: l10n.tipAgentsSituation,
    steps: [l10n.tipAgentsStep1, l10n.tipAgentsStep2, l10n.tipAgentsStep3],
    example: l10n.tipAgentsExample,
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
  // Applis installées hors du magasin officiel : un piège d'Android, sans
  // objet sur iPhone (et Apple refuse qu'on y parle de Google Play).
  if (!iphoneApp)
    TipSheet(
      id: 'applis',
      icon: SafeIcons.installMobile,
      level: RiskLevel.danger,
      title: l10n.tipApplisTitle,
      trap: l10n.tipApplisTrap,
      situation: l10n.tipApplisSituation,
      steps: [l10n.tipApplisStep1, l10n.tipApplisStep2, l10n.tipApplisStep3],
      example: l10n.tipApplisExample,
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
    situation: l10n.tipGainsSituation,
    steps: [l10n.tipGainsStep1, l10n.tipGainsStep2, l10n.tipGainsStep3],
    example: l10n.tipGainsExample,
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
    situation: l10n.tipEmploiSituation,
    steps: [l10n.tipEmploiStep1, l10n.tipEmploiStep2, l10n.tipEmploiStep3],
    example: l10n.tipEmploiExample,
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
    situation: l10n.tipLiensSituation,
    steps: [l10n.tipLiensStep1, l10n.tipLiensStep2, l10n.tipLiensStep3],
    example: l10n.tipLiensExample,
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
    situation: l10n.tipQrSituation,
    steps: [l10n.tipQrStep1, l10n.tipQrStep2, l10n.tipQrStep3],
    example: l10n.tipQrExample,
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
    situation: l10n.tipUrgenceSituation,
    steps: [l10n.tipUrgenceStep1, l10n.tipUrgenceStep2, l10n.tipUrgenceStep3],
    example: l10n.tipUrgenceExample,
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
  TipSheet(
    id: 'proche',
    icon: SafeIcons.groups,
    level: RiskLevel.danger,
    title: l10n.tipProcheTitle,
    trap: l10n.tipProcheTrap,
    situation: l10n.tipProcheSituation,
    steps: [l10n.tipProcheStep1, l10n.tipProcheStep2, l10n.tipProcheStep3],
    example: l10n.tipProcheExample,
    signs: [
      _l(SafeIcons.phone, l10n.tipProcheSign1),
      _l(SafeIcons.payments, l10n.tipProcheSign2),
      _l(SafeIcons.callEnd, l10n.tipProcheSign3),
    ],
    actions: [
      _l(SafeIcons.call, l10n.tipProcheAction1),
      _l(SafeIcons.key, l10n.tipProcheAction2),
      _l(SafeIcons.moneyOff, l10n.tipProcheAction3, forbid: true),
    ],
  ),
  TipSheet(
    id: 'whatsapp',
    icon: SafeIcons.chat,
    level: RiskLevel.danger,
    title: l10n.tipWhatsappTitle,
    trap: l10n.tipWhatsappTrap,
    situation: l10n.tipWhatsappSituation,
    steps: [
      l10n.tipWhatsappStep1,
      l10n.tipWhatsappStep2,
      l10n.tipWhatsappStep3,
    ],
    example: l10n.tipWhatsappExample,
    signs: [
      _l(SafeIcons.sms, l10n.tipWhatsappSign1),
      _l(SafeIcons.timer, l10n.tipWhatsappSign2),
      _l(SafeIcons.personSearch, l10n.tipWhatsappSign3),
    ],
    actions: [
      _l(SafeIcons.password, l10n.tipWhatsappAction1, forbid: true),
      _l(SafeIcons.lock, l10n.tipWhatsappAction2),
      _l(SafeIcons.groups, l10n.tipWhatsappAction3),
    ],
  ),
  TipSheet(
    id: 'pret',
    icon: SafeIcons.wallet,
    level: RiskLevel.attention,
    title: l10n.tipPretTitle,
    trap: l10n.tipPretTrap,
    situation: l10n.tipPretSituation,
    steps: [l10n.tipPretStep1, l10n.tipPretStep2, l10n.tipPretStep3],
    example: l10n.tipPretExample,
    signs: [
      _l(SafeIcons.payments, l10n.tipPretSign1),
      _l(SafeIcons.contacts, l10n.tipPretSign2),
      _l(SafeIcons.verified, l10n.tipPretSign3),
    ],
    actions: [
      _l(SafeIcons.moneyOff, l10n.tipPretAction1, forbid: true),
      _l(SafeIcons.buildings, l10n.tipPretAction2),
      if (iphoneApp)
        _l(SafeIcons.apps, l10n.tipPretAction3Iphone)
      else
        _l(SafeIcons.playStore, l10n.tipPretAction3),
    ],
  ),
  TipSheet(
    id: 'vente',
    icon: SafeIcons.storefront,
    level: RiskLevel.attention,
    title: l10n.tipVenteTitle,
    trap: l10n.tipVenteTrap,
    situation: l10n.tipVenteSituation,
    steps: [l10n.tipVenteStep1, l10n.tipVenteStep2, l10n.tipVenteStep3],
    example: l10n.tipVenteExample,
    signs: [
      _l(SafeIcons.tag, l10n.tipVenteSign1),
      _l(SafeIcons.payments, l10n.tipVenteSign2),
      _l(SafeIcons.personOff, l10n.tipVenteSign3),
    ],
    actions: [
      _l(SafeIcons.wallet, l10n.tipVenteAction1),
      _l(SafeIcons.place, l10n.tipVenteAction2),
      _l(SafeIcons.newItem, l10n.tipVenteAction3),
    ],
  ),
  TipSheet(
    id: 'placement',
    icon: SafeIcons.exchange,
    level: RiskLevel.attention,
    title: l10n.tipPlacementTitle,
    trap: l10n.tipPlacementTrap,
    situation: l10n.tipPlacementSituation,
    steps: [
      l10n.tipPlacementStep1,
      l10n.tipPlacementStep2,
      l10n.tipPlacementStep3,
    ],
    example: l10n.tipPlacementExample,
    signs: [
      _l(SafeIcons.trophy, l10n.tipPlacementSign1),
      _l(SafeIcons.groupAdd, l10n.tipPlacementSign2),
      _l(SafeIcons.lock, l10n.tipPlacementSign3),
    ],
    actions: [
      _l(SafeIcons.block, l10n.tipPlacementAction1),
      _l(SafeIcons.moneyOff, l10n.tipPlacementAction2, forbid: true),
      _l(SafeIcons.groups, l10n.tipPlacementAction3),
    ],
  ),
  TipSheet(
    id: 'colis',
    icon: SafeIcons.download,
    level: RiskLevel.attention,
    title: l10n.tipColisTitle,
    trap: l10n.tipColisTrap,
    situation: l10n.tipColisSituation,
    steps: [l10n.tipColisStep1, l10n.tipColisStep2, l10n.tipColisStep3],
    example: l10n.tipColisExample,
    signs: [
      _l(SafeIcons.searchOff, l10n.tipColisSign1),
      _l(SafeIcons.payments, l10n.tipColisSign2),
      _l(SafeIcons.timer, l10n.tipColisSign3),
    ],
    actions: [
      _l(SafeIcons.moneyOff, l10n.tipColisAction1, forbid: true),
      _l(SafeIcons.verified, l10n.tipColisAction2),
      _l(SafeIcons.delete, l10n.tipColisAction3),
    ],
  ),
  TipSheet(
    id: 'virus',
    icon: SafeIcons.bug,
    level: RiskLevel.danger,
    title: l10n.tipVirusTitle,
    trap: l10n.tipVirusTrap,
    situation: l10n.tipVirusSituation,
    steps: [l10n.tipVirusStep1, l10n.tipVirusStep2, l10n.tipVirusStep3],
    example: l10n.tipVirusExample,
    signs: [
      _l(SafeIcons.warning, l10n.tipVirusSign1),
      _l(SafeIcons.timer, l10n.tipVirusSign2),
      _l(SafeIcons.installMobile, l10n.tipVirusSign3),
    ],
    actions: [
      _l(SafeIcons.close, l10n.tipVirusAction1),
      _l(SafeIcons.installMobile, l10n.tipVirusAction2, forbid: true),
      _l(SafeIcons.shield, l10n.tipVirusAction3),
    ],
  ),
  TipSheet(
    id: 'bourse',
    icon: SafeIcons.graduationCap,
    level: RiskLevel.attention,
    title: l10n.tipBourseTitle,
    trap: l10n.tipBourseTrap,
    situation: l10n.tipBourseSituation,
    steps: [l10n.tipBourseStep1, l10n.tipBourseStep2, l10n.tipBourseStep3],
    example: l10n.tipBourseExample,
    signs: [
      _l(SafeIcons.mailRead, l10n.tipBourseSign1),
      _l(SafeIcons.payments, l10n.tipBourseSign2),
      _l(SafeIcons.searchOff, l10n.tipBourseSign3),
    ],
    actions: [
      _l(SafeIcons.verified, l10n.tipBourseAction1),
      _l(SafeIcons.moneyOff, l10n.tipBourseAction2, forbid: true),
      _l(SafeIcons.supportAgent, l10n.tipBourseAction3),
    ],
  ),
];
