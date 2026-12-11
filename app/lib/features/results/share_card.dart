import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/core/feedback/taps.dart';
import 'package:safelink/core/icons/safe_icons.dart';
import 'package:safelink/core/theme/app_theme.dart';
import 'package:safelink/core/theme/safelink_colors.dart';
import 'package:safelink/core/web/web_media.dart';
import 'package:safelink/core/widgets/brand.dart';
import 'package:safelink/core/widgets/top_toast.dart';
import 'package:safelink/features/analysis/analysis_service.dart';
import 'package:safelink/features/capture/annotated_capture.dart';
import 'package:safelink/features/results/message_contents.dart';
import 'package:safelink/features/results/pictograms.dart';
import 'package:safelink/features/results/report.dart';
import 'package:safelink/features/results/result_widgets.dart';
import 'package:safelink/features/results/verdict_presentation.dart';
import 'package:safelink/features/tips/official_numbers.dart';
import 'package:safelink/l10n/generated/app_localizations.dart';
import 'package:safelink_engine/safelink_engine.dart';

// Image du résultat à partager (issue #75) : dessinée sur le téléphone,
// envoyée par le menu de partage d'Android quand l'utilisateur le demande.
// Depuis le 04/12/2026 (demande du porteur), elle montre aussi ce qui a été
// vérifié : le lien (valeurs privées masquées), le message ou la capture
// annotée, l'identifiant de l'appli. Une image n'a pas de lien cliquable ;
// l'utilisateur peut retirer cette partie avant de partager.

/// Contenu de l'image d'un résultat.
@immutable
final class ShareCardData {
  /// Crée le contenu.
  const new({
    required this.presentation,
    required this.analyzedAt,
    this.subjectTitle,
    this.subject,
    this.details = const [],
    this.reasons = const [],
    this.actions = const [],
    this.checkedTitle,
    this.checkedText,
    this.capture,
  });

  /// Image d'une analyse de lien ou de message.
  ///
  /// [text] est le texte vérifié (message) ; [capture], la capture annotée
  /// d'où il a été lu.
  factory ofOutcome(
    AnalysisOutcome outcome,
    AppLocalizations l10n, {
    String? text,
    AnnotatedCaptureData? capture,
  }) => switch (outcome) {
    LinkOutcome(:final result) => () {
      final destination = outcome.destinationOf(result);
      return ShareCardData(
        presentation: VerdictPresentation.forLinkWithDestination(
          result,
          destination,
          l10n,
        ),
        analyzedAt: outcome.analyzedAt,
        subjectTitle: l10n.addressRealSite,
        subject: domainOf(destination) ?? domainOf(result),
        reasons: topReasons([...result.signals, ...?destination?.signals]),
        actions: _top(
          destination != null && destination.level.rank > result.level.rank
              ? destination.recommendedActions
              : result.recommendedActions,
          maxActions,
        ),
        checkedTitle: l10n.cardCheckedLink,
        checkedText: result.technicalDetails?.displayUrl,
      );
    }(),
    MessageOutcome(:final result) => ShareCardData(
      presentation: _withoutLabel(
        VerdictPresentation.forCombined(outcome.level, l10n),
      ),
      analyzedAt: outcome.analyzedAt,
      subjectTitle: l10n.cardMessage,
      details: _top([
        for (final domain in {
          for (final link in result.links) ?domainOf(link.result),
        })
          l10n.cardLinkTo(domain),
        if (result.message.extraction case final extraction?)
          for (final phone in extraction.phoneNumbers)
            _phone(l10n, const PhoneNumberDescriber().describe(phone.digits)),
      ], maxDetails),
      reasons: topReasons([
        ...result.message.signals,
        for (final link in result.links) ...link.result.signals,
        for (final d in outcome.destinations.values) ...d.signals,
      ]),
      actions: _top(result.recommendedActions, maxActions),
      checkedTitle: capture != null
          ? l10n.cardCheckedCapture
          : l10n.cardCheckedMessage,
      checkedText: capture != null || text == null
          ? null
          : maskedMessage(text, result),
      capture: capture,
    ),
  };

  /// Image de l'examen d'un fichier APK.
  factory ofApk(ApkAnalysisResult result, AppLocalizations l10n) =>
      ShareCardData(
        presentation: VerdictPresentation.forApk(result, l10n),
        analyzedAt: result.analyzedAt,
        subjectTitle: result.facts == null ? null : l10n.cardApp,
        subject: result.facts?.label ?? result.facts?.packageName,
        reasons: topReasons(result.signals),
        actions: _top(result.recommendedActions, maxActions),
        checkedTitle: result.facts == null ? null : l10n.cardCheckedApp,
        checkedText: switch (result.facts) {
          null => null,
          final facts => [
            ?facts.fileName,
            [facts.packageName, ?facts.versionName].join(' · '),
          ].join('\n'),
        },
      );

  /// Verdict : mot d'alerte, couleur, phrase simple.
  final VerdictPresentation presentation;

  /// Date de l'analyse.
  final DateTime analyzedAt;

  /// Ce qui a été vérifié (« Le vrai site », « L'appli », « Message reçu »).
  final String? subjectTitle;

  /// Nom du site (domaine seul) ou de l'appli.
  final String? subject;

  /// Lignes de détail : domaines des liens et numéros masqués d'un message.
  final List<String> details;

  /// Raisons principales, de la plus grave à la moins grave.
  final List<RiskSignal> reasons;

  /// Gestes conseillés.
  final List<RecommendedAction> actions;

  /// Titre de ce qui a été vérifié (« Lien vérifié », « Message
  /// vérifié »…).
  final String? checkedTitle;

  /// Ce qui a été vérifié, en texte : lien masqué, message, identifiant.
  final String? checkedText;

  /// Capture annotée vérifiée.
  final AnnotatedCaptureData? capture;

  /// Vrai si l'image peut montrer ce qui a été vérifié.
  bool get hasChecked => checkedText != null || capture != null;

  /// Copie sans ce qui a été vérifié.
  ShareCardData withoutChecked() => ShareCardData(
    presentation: presentation,
    analyzedAt: analyzedAt,
    subjectTitle: subjectTitle,
    subject: subject,
    details: details,
    reasons: reasons,
    actions: actions,
  );

  /// Caractères du message montrés au plus.
  static const maxCheckedLength = 600;

  /// Texte du message, chaque lien remplacé par sa forme aux valeurs
  /// privées masquées (`?id=•••`), coupé au-delà de [maxCheckedLength].
  static String maskedMessage(String text, CombinedResult result) {
    var shown = text.trim();
    for (final link in result.links) {
      final masked = link.result.technicalDetails?.displayUrl;
      if (masked != null && link.link.written.isNotEmpty) {
        shown = shown.replaceAll(link.link.written, masked);
      }
    }
    if (shown.length > maxCheckedLength) {
      shown = '${shown.substring(0, maxCheckedLength).trimRight()}…';
    }
    return shown;
  }

  /// Raisons montrées au plus.
  static const maxReasons = 3;

  /// Gestes montrés au plus.
  static const maxActions = 3;

  /// Détails montrés au plus.
  static const maxDetails = 3;

  /// Domaine d'un lien, sans chemin ni paramètre ; `null` s'il n'a pas pu
  /// être lu.
  static String? domainOf(UrlAnalysisResult? result) {
    final details = result?.technicalDetails;
    if (details == null) return null;
    return details.registrableDomain ?? details.hostUnicode;
  }

  /// Raisons les plus graves, sans doublon ni simple information.
  static List<RiskSignal> topReasons(List<RiskSignal> signals) {
    final seen = <String>{};
    final sorted = [
      for (final s in signals)
        if (s.severity.rank > Severity.info.rank && seen.add(s.code)) s,
    ]..sort((a, b) => b.severity.rank.compareTo(a.severity.rank));
    return _top(sorted, maxReasons);
  }

  /// Sans « Synthèse : … », qui redirait le mot d'alerte.
  static VerdictPresentation _withoutLabel(VerdictPresentation p) =>
      VerdictPresentation(
        label: '',
        subtitle: p.subtitle,
        icon: p.icon,
        level: p.level,
        simple: p.simple,
      );

  static String _phone(AppLocalizations l10n, PhoneNumberInfo info) {
    final line = phoneLine(l10n, info);
    return '${line.text} · ${info.masked}';
  }

  static List<T> _top<T>(List<T> items, int count) =>
      items.length <= count ? items : items.sublist(0, count);
}

/// Image d'un résultat, toujours en thème clair et à taille fixe : elle
/// est la même pour tous ceux qui la reçoivent.
class VerdictShareCard extends StatelessWidget {
  const new({required this.data, super.key});

  final ShareCardData data;

  /// Largeur de l'image, en pixels logiques.
  static const width = 360.0;

  @override
  Widget build(BuildContext context) => MediaQuery(
    data: MediaQuery.of(context).copyWith(textScaler: TextScaler.noScaling),
    child: Theme(
      data: AppTheme.light,
      child: Builder(builder: _card),
    ),
  );

  Widget _card(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = SafeLinkColors.of(context);
    final p = data.presentation;
    final color = VerdictPresentation.colorOf(context, p.level);
    final soft = VerdictPresentation.softColorOf(context, p.level);
    final title = theme.textTheme.titleMedium?.copyWith(
      fontWeight: FontWeight.w700,
    );
    final body = theme.textTheme.bodyLarge;
    final secondary = theme.textTheme.bodyMedium?.copyWith(
      color: colors.textSecondary,
    );
    Widget line(
      IconData icon,
      Color tint,
      String text, {
      bool forbid = false,
    }) => Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        children: [
          Icon(icon, color: tint, size: 24),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: forbid
                  ? body?.copyWith(fontWeight: FontWeight.w600)
                  : body,
            ),
          ),
        ],
      ),
    );
    return Container(
      width: width,
      color: colors.canvas,
      padding: const EdgeInsets.all(16),
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const SafeLinkWordmark(),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    l10n.cardCheckedOn(formatAnalysisDate(data.analyzedAt)),
                    textAlign: TextAlign.end,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: soft,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  Icon(p.icon, color: color, size: 48),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          VerdictPresentation.heroWord(l10n, p.level),
                          style: theme.textTheme.headlineSmall?.copyWith(
                            color: color,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        if (p.label.isNotEmpty) Text(p.label, style: title),
                        if (p.simple.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(p.simple, style: body),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (data.subjectTitle case final subjectTitle?) ...[
              const SizedBox(height: 16),
              Text(subjectTitle, style: secondary),
              if (data.subject case final subject?)
                Text(
                  subject,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
            ],
            for (final detail in data.details) Text(detail, style: body),
            if (data.hasChecked) ...[
              const SizedBox(height: 16),
              if (data.checkedTitle case final title?)
                Text(title, style: secondary),
              const SizedBox(height: 4),
              if (data.capture case final capture?)
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 460),
                    child: AnnotatedCapture(data: capture, compact: true),
                  ),
                )
              else if (data.checkedText case final text?)
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: colors.canvas,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: theme.colorScheme.outlineVariant),
                  ),
                  child: Text(
                    text,
                    maxLines: 14,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
            ],
            if (data.reasons.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(l10n.sectionWhy, style: title),
              for (final reason in data.reasons)
                line(
                  signalPictogram(reason.code, l10n)?.icon ??
                      VerdictPresentation.iconOf(
                        VerdictPresentation.levelOfSeverity(reason.severity),
                      ),
                  VerdictPresentation.colorOf(
                    context,
                    VerdictPresentation.levelOfSeverity(reason.severity),
                  ),
                  signalPictogram(reason.code, l10n)?.label ?? reason.reason,
                ),
            ],
            if (data.actions.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(l10n.sectionWhatToDo, style: title),
              for (final action in data.actions)
                if (actionPictogram(action.code, l10n) case final picto?)
                  line(
                    picto.icon,
                    picto.forbid ? colors.danger : theme.colorScheme.primary,
                    picto.label,
                    forbid: picto.forbid,
                  )
                else
                  line(
                    SafeIcons.checkCircle,
                    theme.colorScheme.primary,
                    action.description,
                  ),
            ],
            const SizedBox(height: 18),
            Text(l10n.cardTagline, style: secondary),
          ],
        ),
      ),
    );
  }
}

/// Partage vers une autre appli ; remplacé dans les tests.
abstract interface class OutgoingSharePlatform {
  /// Ouvre le menu de partage d'Android avec l'image [png], et le message
  /// [text] s'il est donné (légende de l'image dans WhatsApp) ; `false` si
  /// le menu n'a pas pu s'ouvrir.
  Future<bool> shareImage(Uint8List png, String title, {String? text});

  /// Ouvre le clavier d'appel avec un numéro officiel (fiche « Déjà
  /// piégé ? ») ; `false` si le numéro n'a pas la forme d'un numéro ou si
  /// le clavier n'a pas pu s'ouvrir.
  Future<bool> dial(String number);

  /// Ouvre le menu de partage avec le texte [text] (invitation à installer
  /// SafeLink) ; `false` si le menu n'a pas pu s'ouvrir.
  Future<bool> shareText(String text, String title);

  /// Partage le fichier texte [bytes] nommé [name] (export CSV de la
  /// console) ; `false` si le menu n'a pas pu s'ouvrir.
  Future<bool> shareFile(
    Uint8List bytes,
    String name,
    String title, {
    String mime = 'text/csv',
  });

  /// Ouvre dans le navigateur l'une des pages officielles de signalement ;
  /// `false` si la page n'est pas autorisée ou n'a pas pu s'ouvrir.
  Future<bool> openOfficial(Uri page);

  /// Ouvre l'appli d'e-mail avec le message [mail] (`mailto:`) prêt à
  /// relire et envoyer ; `false` si aucune appli d'e-mail n'a pu s'ouvrir.
  Future<bool> openMail(Uri mail);

  /// Version d'Android, par exemple « 16 (API 36) » ; `null` si inconnue.
  Future<String?> systemVersion();

  /// Fabricant et modèle du téléphone, par exemple « TECNO KI5 » ; `null`
  /// si inconnus (rapport d'erreur).
  Future<String?> deviceModel();
}

/// Partage par le canal `com.fasosoft.safelink/outgoing` de `MainActivity`.
final class PlatformOutgoingShare implements OutgoingSharePlatform {
  /// Crée l'accès.
  new({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel(name);

  /// Nom du canal.
  static const name = 'com.fasosoft.safelink/outgoing';

  final MethodChannel _channel;

  @override
  Future<bool> shareImage(Uint8List png, String title, {String? text}) async {
    try {
      return await _channel.invokeMethod<bool>('shareImage', {
            'png': png,
            'title': title,
            'text': ?text,
          }) ??
          false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  @override
  Future<bool> dial(String number) async {
    if (!OfficialNumber.validDial(number)) return false;
    try {
      return await _channel.invokeMethod<bool>('dial', {'number': number}) ??
          false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  @override
  Future<bool> shareText(String text, String title) async {
    try {
      return await _channel.invokeMethod<bool>('shareText', {
            'text': text,
            'title': title,
          }) ??
          false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  @override
  Future<bool> shareFile(
    Uint8List bytes,
    String name,
    String title, {
    String mime = 'text/csv',
  }) async {
    try {
      return await _channel.invokeMethod<bool>('shareFile', {
            'bytes': bytes,
            'name': name,
            'mime': mime,
            'title': title,
          }) ??
          false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  @override
  Future<bool> openOfficial(Uri page) async {
    if (!OfficialPages.allows(page)) return false;
    try {
      return await _channel.invokeMethod<bool>('openOfficial', {
            'url': page.toString(),
          }) ??
          false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  @override
  Future<String?> systemVersion() async {
    try {
      return await _channel.invokeMethod<String>('systemVersion');
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  @override
  Future<String?> deviceModel() async {
    try {
      return await _channel.invokeMethod<String>('deviceModel');
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  @override
  Future<bool> openMail(Uri mail) async {
    if (mail.scheme != 'mailto') return false;
    try {
      return await _channel.invokeMethod<bool>('openMail', {
            'url': mail.toString(),
          }) ??
          false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }
}

/// Partage vers une autre appli.
final outgoingShareProvider = Provider<OutgoingSharePlatform>(
  (ref) => kIsWeb ? const WebOutgoingShare() : PlatformOutgoingShare(),
);

/// Montre l'image qui sera partagée, puis la partage si l'utilisateur le
/// demande.
Future<void> showShareCardSheet(BuildContext context, ShareCardData data) =>
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => ShareCardSheet(data: data),
    );

/// Feuille « Image à partager » : aperçu exact de l'image, puis
/// « Partager ».
class ShareCardSheet extends ConsumerStatefulWidget {
  const new({required this.data, super.key});

  final ShareCardData data;

  @override
  ConsumerState<ShareCardSheet> createState() => _ShareCardSheetState();
}

class _ShareCardSheetState extends ConsumerState<ShareCardSheet> {
  final GlobalKey _boundary = GlobalKey();
  bool _sharing = false;

  /// Montrer ce qui a été vérifié (oui par défaut).
  bool _showChecked = true;

  Future<void> _share() async {
    setState(() => _sharing = true);
    final l10n = AppLocalizations.of(context);
    final messenger = Toaster.of(context);
    final platform = ref.read(outgoingShareProvider);
    var shared = false;
    try {
      final png = await renderCard(_boundary);
      if (png != null) {
        shared = await platform.shareImage(png, l10n.shareImageChooser);
      }
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
    if (!shared) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(l10n.shareImageFailed)));
    } else if (mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    // L'aperçu défile ; « Partager » reste visible en bas de la feuille.
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(
              l10n.shareImageTitle,
              style: theme.textTheme.titleLarge,
            ),
          ),
          const SizedBox(height: 4),
          Text(l10n.shareImageIntro, style: theme.textTheme.bodyMedium),
          const SizedBox(height: 12),
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Dans la partie qui défile : en grands caractères, la
                  // feuille reste utilisable.
                  if (widget.data.hasChecked)
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(l10n.shareShowChecked),
                      subtitle: Text(l10n.shareShowCheckedHint),
                      value: _showChecked,
                      onChanged: withTap(
                        (value) => setState(() => _showChecked = value),
                      ),
                    ),
                  Semantics(
                    label: l10n.cardImageSemantics,
                    child: Center(
                      child: FittedBox(
                        child: RepaintBoundary(
                          key: _boundary,
                          child: VerdictShareCard(
                            data: _showChecked
                                ? widget.data
                                : widget.data.withoutChecked(),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
            ),
            icon: const Icon(SafeIcons.share),
            label: Text(l10n.shareImageAction),
            onPressed: _sharing ? null : _share,
          ),
        ],
      ),
    );
  }
}

/// Image PNG de ce que dessine [boundary] (une `RepaintBoundary`) ; à la
/// densité 3, les 360 pixels logiques de la carte donnent 1 080 pixels.
Future<Uint8List?> renderCard(
  GlobalKey boundary, {
  double pixelRatio = 3,
}) async {
  final render = boundary.currentContext?.findRenderObject();
  if (render is! RenderRepaintBoundary) return null;
  final image = await render.toImage(pixelRatio: pixelRatio);
  try {
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    return bytes?.buffer.asUint8List();
  } finally {
    image.dispose();
  }
}
