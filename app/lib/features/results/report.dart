import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/core/icons/safe_icons.dart';
import 'package:safelink/core/widgets/surfaces.dart';
import 'package:safelink/core/widgets/top_toast.dart';
import 'package:safelink/features/feedback/feedback_mail.dart';
import 'package:safelink/features/results/pictograms.dart';
import 'package:safelink/features/results/reason_tiles.dart';
import 'package:safelink/features/results/share_card.dart';
import 'package:safelink/l10n/generated/app_localizations.dart';
import 'package:safelink_engine/safelink_engine.dart';

// Signaler une arnaque (issue #76) : SafeLink n'envoie rien lui-même. À la
// demande de l'utilisateur, et après confirmation, il ouvre dans le
// navigateur l'une des deux pages officielles de signalement, ou l'appli
// d'e-mail avec un message à la BCLCC à compléter ; c'est l'utilisateur qui
// envoie le signalement.

/// Pages officielles que SafeLink peut ouvrir, et seulement celles-là.
abstract final class OfficialPages {
  /// Page de signalement d'hameçonnage de Google Safe Browsing, citée par
  /// Google pour être reprise dans les applications.
  static const googlePhishingReport =
      'https://www.google.com/safebrowsing/report_phish/';

  /// Plateforme officielle de signalement Alerte-BCLCC, déjà citée dans les
  /// conseils de l'appli.
  static final Uri alerteBclcc = Uri.parse('https://alerte.bclcc.gov.bf/');

  /// Adresse e-mail publique de la Brigade centrale de lutte contre la
  /// cybercriminalité, choisie par le porteur (02/12/2026) pour signaler
  /// une arnaque, et seulement pour cela.
  static const bclccMail = 'cybercrime@securite.gov.bf';

  /// Règles de confidentialité en ligne, demandées par Google Play
  /// (adresse donnée par le porteur le 04/12/2026, ADR 0025).
  static final Uri privacyPolicy = Uri.parse(
    'https://fasosoft.com/projets/safelink/confidentialite.html',
  );

  /// Page de signalement de Google, avec l'adresse à signaler.
  static Uri googleReport(String address) =>
      Uri.parse(googlePhishingReport)
          .replace(queryParameters: {'hl': 'fr', 'url': address});

  /// Fiche de « Services vocaux Google » sur le Play Store, pour une voix
  /// plus naturelle.
  static final Uri googleTtsStore = Uri.parse(
    'https://play.google.com/store/apps/details?id=com.google.android.tts',
  );

  /// Vrai si [uri] est l'une des pages officielles ci-dessus (ou les
  /// règles de confidentialité).
  static bool allows(Uri uri) =>
      uri.scheme == 'https' &&
      uri.userInfo.isEmpty &&
      !uri.hasPort &&
      uri.fragment.isEmpty &&
      ((uri.host == 'www.google.com' &&
              uri.path == '/safebrowsing/report_phish/') ||
          (uri.host == alerteBclcc.host && uri.path == alerteBclcc.path) ||
          (uri.host == googleTtsStore.host &&
              uri.path == googleTtsStore.path &&
              uri.query == googleTtsStore.query) ||
          (uri.host == privacyPolicy.host &&
              uri.path == privacyPolicy.path &&
              !uri.hasQuery));

  /// Adresse à signaler : protocole, nom du site et chemin, sans paramètres
  /// ni fragment (ils peuvent identifier la personne visée) ; `null` si le
  /// lien n'a pas pu être lu.
  static String? reportedAddress(UrlAnalysisResult? result) {
    final url = result?.url;
    if (url == null) return null;
    return Uri(
      scheme: url.scheme,
      host: url.host,
      port: url.port,
      path: url.path.isEmpty ? '/' : url.path,
    ).toString();
  }
}

/// Vrai si SafeLink propose de signaler : seulement quand il a relevé des
/// indices ([signals] autres que de simples informations), pour ne pas
/// pousser à signaler un site honnête.
bool worthReporting(RiskLevel level, Iterable<RiskSignal> signals) =>
    switch (level) {
      RiskLevel.danger || RiskLevel.attention => true,
      RiskLevel.uncertain => signals.any((s) => s.severity != Severity.info),
      RiskLevel.nothingObvious || RiskLevel.notAnalyzable => false,
    };

/// Lien à signaler à Google : le plus grave de [links] (niveau, puis indice
/// le plus grave), le premier à égalité ; `null` si aucun n'a d'indice.
UrlAnalysisResult? mostSevereLink(Iterable<UrlAnalysisResult> links) {
  (int, int) gravity(UrlAnalysisResult link) => (
    link.level.rank,
    link.signals.fold(
      0,
      (max, s) => s.severity.rank > max ? s.severity.rank : max,
    ),
  );
  UrlAnalysisResult? worst;
  for (final link in links) {
    if (link.url == null || !worthReporting(link.level, link.signals)) {
      continue;
    }
    if (worst == null) {
      worst = link;
      continue;
    }
    final (level, signal) = gravity(link);
    final (worstLevel, worstSignal) = gravity(worst);
    if (level > worstLevel || (level == worstLevel && signal > worstSignal)) {
      worst = link;
    }
  }
  return worst;
}

/// Texte de l'e-mail à la BCLCC : le lien sans ses paramètres, les indices
/// relevés, puis des lignes à compléter (message reçu, expéditeur, date).
/// Ni le texte du message ni un numéro ne sont ajoutés par SafeLink.
String reportMailBody(
  AppLocalizations l10n, {
  String? address,
  List<RiskSignal> signals = const [],
}) {
  final labels = <String>{
    for (final s in signals)
      if (s.severity != Severity.info)
        signalPictogram(s.code, l10n)?.label ?? '',
  }..remove('');
  final details = [
    if (address != null) l10n.reportMailLink(address),
    if (labels.isNotEmpty) l10n.reportMailSignals(labels.take(6).join(' ; ')),
  ];
  return l10n.reportMailBody(
    details.isEmpty ? '' : '${details.join('\n')}\n\n',
  );
}

/// Section « Signaler l'arnaque » : Google (pour un lien), Alerte-BCLCC et
/// un e-mail à la BCLCC.
class ReportSection extends ConsumerWidget {
  const new({this.link, this.signals = const [], super.key});

  /// Lien à signaler à Google, s'il y en a un.
  final UrlAnalysisResult? link;

  /// Indices relevés, cités dans l'e-mail à la BCLCC.
  final List<RiskSignal> signals;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final address = OfficialPages.reportedAddress(link);
    return SectionBlock(
      title: l10n.reportTitle,
      children: [
        GroupedCard(
          children: [
            if (address != null)
              CardRow(
                leading: PictoBadge(
                  icon: SafeIcons.flag,
                  color: theme.colorScheme.primary,
                  size: 40,
                ),
                title: l10n.reportGoogle,
                subtitle: l10n.reportGoogleSubtitle,
                onTap: () => _open(
                  context,
                  ref,
                  title: l10n.reportGoogleConfirmTitle,
                  body: l10n.reportGoogleConfirmBody,
                  page: OfficialPages.googleReport(address),
                  address: address,
                ),
              ),
            CardRow(
              leading: PictoBadge(
                icon: SafeIcons.police,
                color: theme.colorScheme.primary,
                size: 40,
              ),
              title: l10n.reportAlerte,
              subtitle: l10n.reportAlerteSubtitle,
              onTap: () => _open(
                context,
                ref,
                title: l10n.reportAlerteConfirmTitle,
                body: l10n.reportAlerteConfirmBody,
                page: OfficialPages.alerteBclcc,
                address: address,
              ),
            ),
            CardRow(
              leading: PictoBadge(
                icon: SafeIcons.mail,
                color: theme.colorScheme.primary,
                size: 40,
              ),
              title: l10n.reportMail,
              subtitle: l10n.reportMailSubtitle,
              onTap: () => writeFeedbackMail(
                context,
                ref,
                to: OfficialPages.bclccMail,
                title: l10n.reportMailTitle,
                intro: l10n.reportMailIntro(OfficialPages.bclccMail),
                subject: l10n.reportMailSubject,
                body: reportMailBody(l10n, address: address, signals: signals),
              ),
            ),
          ],
        ),
      ],
    );
  }

  /// Explique ce qui va se passer, puis, si l'utilisateur confirme, copie
  /// l'[address] à signaler et ouvre la page.
  static Future<void> _open(
    BuildContext context,
    WidgetRef ref, {
    required String title,
    required String body,
    required Uri page,
    String? address,
  }) async {
    final l10n = AppLocalizations.of(context);
    final messenger = Toaster.of(context);
    final platform = ref.read(outgoingShareProvider);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: SingleChildScrollView(
          child: Text(
            address == null
                ? body
                : '$body\n\n${l10n.reportAddressCopied(address)}',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.reportCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.reportOpen),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    if (address != null) {
      await Clipboard.setData(ClipboardData(text: address));
    }
    if (!await platform.openOfficial(page)) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(l10n.reportFailed)));
    }
  }
}
