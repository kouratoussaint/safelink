import 'dart:isolate';

import 'package:flutter/foundation.dart' show immutable, kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:safelink/features/capture/capture_layout.dart';
import 'package:safelink/features/data/reference_data.dart';
import 'package:safelink/features/document/document_check.dart';
import 'package:safelink/features/online/online_checker.dart';
import 'package:safelink/features/online/online_controller.dart';
import 'package:safelink/features/online/short_links.dart';
import 'package:safelink_engine/safelink_engine.dart';

/// Ce que l'utilisateur veut vérifier.
enum AnalysisKind {
  /// Un lien.
  link,

  /// Le texte d'un message et ses liens.
  message,
}

/// Demande d'analyse : un texte et sa nature.
///
/// Deux demandes ne sont égales que si elles ont le même [id] : analyser
/// deux fois le même texte relance l'analyse.
@immutable
final class AnalysisRequest {
  /// Crée une demande.
  new(
    this.kind,
    this.text, {
    int? id,
    this.historyId,
    this.capture,
    this.document,
  }) : id = id ?? DateTime.now().microsecondsSinceEpoch;

  /// Nature du contenu.
  final AnalysisKind kind;

  /// Texte saisi ou collé.
  final String text;

  /// Identifiant de la demande.
  final int id;

  /// Identifiant d'historique à reprendre : la vérification a déjà été
  /// enregistrée sous ce nom (par le panneau rapide) et ce nouvel
  /// enregistrement la remplace, sans doublon.
  final String? historyId;

  /// Capture d'où le texte a été lu, pour la montrer annotée ; gardée en
  /// mémoire seulement.
  final CaptureAttachment? capture;

  /// Document d'où le texte a été lu : son examen compte dans le verdict.
  final DocumentAttachment? document;

  @override
  bool operator ==(Object other) => other is AnalysisRequest && other.id == id;

  @override
  int get hashCode => id.hashCode;

  /// Le texte n'est jamais affiché : il peut contenir des données privées.
  @override
  String toString() => 'AnalysisRequest(${kind.name}, $id)';
}

/// État de la vérification en ligne d'une analyse.
enum OnlineStatus {
  /// Non demandée (désactivée ou pas encore choisie).
  notRequested,

  /// Rien à vérifier : adresse IP, nom sans extension connue, ou message
  /// sans lien.
  notApplicable,

  /// Faite : au moins une source a répondu.
  done,

  /// Tentée, mais aucune source n'a répondu (pas de connexion ?).
  unreachable,
}

/// Étape d'une analyse, montrée pendant l'attente.
enum AnalysisStep {
  /// Lecture du lien ou du message.
  read,

  /// Recherche des pièges : imitations, mots d'arnaque… Faite avec la
  /// lecture, dans le même calcul.
  traps,

  /// Vraie adresse des liens raccourcis.
  shortLinks,

  /// Listes de sites dangereux.
  blocklists,

  /// Âge des sites (registre des noms de domaine).
  siteAge,
}

/// État d'une étape.
enum StepStatus {
  /// Pas encore commencée.
  pending,

  /// En cours.
  working,

  /// Finie.
  done,
}

/// Avancement d'une analyse : les étapes prévues, dans l'ordre, avec leur
/// état. Seules les étapes réellement faites sont montrées, et chacune
/// n'est cochée que lorsqu'elle est finie.
@immutable
final class AnalysisProgress {
  /// Crée un avancement.
  const new(this.steps);

  /// Au début : lecture en cours, recherche des pièges ensuite.
  static const start = AnalysisProgress({
    AnalysisStep.read: StepStatus.working,
    AnalysisStep.traps: StepStatus.pending,
  });

  /// État de chaque étape prévue, dans l'ordre.
  final Map<AnalysisStep, StepStatus> steps;

  /// Avancement où [step] passe à [state], si elle est prévue.
  AnalysisProgress update(AnalysisStep step, StepStatus state) =>
      steps.containsKey(step)
      ? AnalysisProgress({...steps, step: state})
      : this;

  /// Une étape qui consulte internet est en cours.
  bool get online => [
    AnalysisStep.shortLinks,
    AnalysisStep.blocklists,
    AnalysisStep.siteAge,
  ].any((step) => steps[step] == StepStatus.working);

  @override
  bool operator ==(Object other) =>
      other is AnalysisProgress &&
      other.steps.length == steps.length &&
      other.steps.entries.indexed.every((e) {
        final (i, entry) = e;
        final mine = steps.entries.elementAt(i);
        return mine.key == entry.key && mine.value == entry.value;
      });

  @override
  int get hashCode => Object.hashAll([
    for (final MapEntry(:key, :value) in steps.entries) (key, value),
  ]);

  @override
  String toString() {
    final parts = [
      for (final MapEntry(:key, :value) in steps.entries)
        '${key.name}:${value.name}',
    ];
    return 'AnalysisProgress(${parts.join(', ')})';
  }
}

/// Résultat d'une analyse.
sealed class AnalysisOutcome {
  const new({
    this.online = OnlineStatus.notRequested,
    this.destinations = const {},
  });

  /// Niveau de synthèse : le plus sévère entre le contenu analysé et la
  /// vraie destination de ses liens raccourcis.
  RiskLevel get level => RiskLevel.mostSevere([
    ownLevel,
    for (final d in destinations.values) d.level,
  ]);

  /// Niveau du contenu lui-même, sans les destinations.
  RiskLevel get ownLevel;

  /// Moment de l'analyse, en UTC.
  DateTime get analyzedAt;

  /// État de la vérification en ligne.
  final OnlineStatus online;

  /// Analyse de la vraie destination de chaque lien raccourci, par adresse
  /// du lien (`ParsedUrl.href`).
  final Map<String, UrlAnalysisResult> destinations;

  /// Destination analysée du lien [result], s'il est raccourci.
  UrlAnalysisResult? destinationOf(UrlAnalysisResult result) =>
      destinations[result.url?.href];

  /// Copie avec un autre état de vérification en ligne.
  AnalysisOutcome withOnline(OnlineStatus online);

  /// Copie avec les destinations [destinations].
  AnalysisOutcome withDestinations(Map<String, UrlAnalysisResult> destinations);
}

/// Résultat de l'analyse d'un lien.
final class LinkOutcome extends AnalysisOutcome {
  /// Crée un résultat.
  const new(this.result, {super.online, super.destinations});

  /// Analyse du lien.
  final UrlAnalysisResult result;

  @override
  RiskLevel get ownLevel => result.level;

  @override
  DateTime get analyzedAt => result.analyzedAt;

  /// Destination analysée de ce lien, s'il est raccourci.
  UrlAnalysisResult? get destination => destinationOf(result);

  @override
  LinkOutcome withOnline(OnlineStatus online) =>
      LinkOutcome(result, online: online, destinations: destinations);

  @override
  LinkOutcome withDestinations(Map<String, UrlAnalysisResult> destinations) =>
      LinkOutcome(result, online: online, destinations: destinations);
}

/// Résultat de l'analyse d'un message et de ses liens, et du document
/// d'où il a été lu.
final class MessageOutcome extends AnalysisOutcome {
  /// Crée un résultat.
  const new(this.result, {super.online, super.destinations, this.document});

  /// Analyse combinée.
  final CombinedResult result;

  /// Examen du document d'où le texte a été lu, s'il y en a un.
  final DocumentAnalysisResult? document;

  @override
  RiskLevel get ownLevel =>
      RiskLevel.mostSevere([result.level, ?document?.level]);

  @override
  DateTime get analyzedAt => result.analyzedAt;

  @override
  MessageOutcome withOnline(OnlineStatus online) => MessageOutcome(
    result,
    online: online,
    destinations: destinations,
    document: document,
  );

  @override
  MessageOutcome withDestinations(
    Map<String, UrlAnalysisResult> destinations,
  ) => MessageOutcome(
    result,
    online: online,
    destinations: destinations,
    document: document,
  );

  /// Copie avec l'examen du document [document].
  MessageOutcome withDocument(DocumentAnalysisResult? document) =>
      MessageOutcome(
        result,
        online: online,
        destinations: destinations,
        document: document,
      );
}

/// Analyse un lien ou un message.
abstract interface class AnalysisService {
  /// Analyse [request] ; avec [online], consulte aussi les sources en
  /// ligne. [onProgress] est appelé à chaque étape commencée ou finie,
  /// jamais avant la première attente (l'avancement de départ est
  /// [AnalysisProgress.start]).
  Future<AnalysisOutcome> analyze(
    AnalysisRequest request, {
    bool online = false,
    void Function(AnalysisProgress progress)? onProgress,
  });
}

/// Analyse sur le téléphone, complétée si demandé par une vérification en
/// ligne du seul nom des sites.
///
/// Les analyses tournent hors du fil d'affichage ([useIsolates]) pour que
/// l'écran reste fluide même avec un message de 10 000 caractères.
final class DeviceAnalysisService implements AnalysisService {
  /// Crée le service.
  new({
    OnlineChecker? checker,
    this.shortLinks,
    this.useIsolates = true,
    this.onlineBudget = const Duration(seconds: 45),
    this.brands,
  }) : checker = checker ?? OnlineChecker();

  /// Marques de référence reçues (issue #78) ; `null` : marques embarquées.
  final List<Brand>? brands;

  /// Durée maximale de l'étape en ligne : au-delà, le résultat du
  /// téléphone est affiché avec « Pas de connexion » (aucune attente sans
  /// fin, même si un service ne répond jamais).
  final Duration onlineBudget;

  /// Vérificateur en ligne.
  final OnlineChecker checker;

  /// Résolveur des liens raccourcis ; `null` : destinations non cherchées.
  final ShortLinkResolver? shortLinks;

  /// Faux dans les tests de l'interface, qui n'ont pas de vrais isolats.
  final bool useIsolates;

  /// Lance [computation] hors du fil d'affichage.
  ///
  /// Le calcul part dans un autre isolat avec tout ce que sa fermeture
  /// retient. Il doit donc être créé par une fonction statique
  /// ([_localTask], [_onlineTask]) : une fermeture écrite dans [analyze]
  /// emporterait aussi le suivi des étapes, qui tient l'écran et ne peut
  /// pas être copié (l'analyse échouerait à chaque fois).
  ///
  /// Dans un navigateur, il n'y a pas d'isolat : le calcul est lancé au
  /// tour suivant de la boucle, après l'affichage de l'écran d'attente.
  Future<AnalysisOutcome> _run(AnalysisOutcome Function() computation) =>
      switch ((useIsolates, kIsWeb)) {
        (_, true) => Future(computation),
        (true, false) => Isolate.run(computation),
        (false, false) => Future.value(computation()),
      };

  /// Analyse sur le téléphone seulement.
  static AnalysisOutcome Function() _localTask(
    AnalysisKind kind,
    String text,
    List<Brand>? brands,
  ) =>
      () => analyzeNow(kind, text, brands: brands);

  /// Analyse avec les éléments recueillis en ligne ([evidence]) et la
  /// vraie destination de chaque lien raccourci ([resolved], par adresse
  /// du lien).
  static AnalysisOutcome Function() _onlineTask(
    AnalysisKind kind,
    String text,
    Map<String, OnlineEvidence> evidence,
    Map<String, String> resolved,
    List<Brand>? brands,
  ) =>
      () => analyzeNow(kind, text, evidence: evidence, brands: brands)
          .withDestinations({
            for (final MapEntry(key: link, value: destination)
                in resolved.entries)
              link: (analyzeNow(
                AnalysisKind.link,
                destination,
                evidence: evidence,
                brands: brands,
              ) as LinkOutcome).result,
          });

  @override
  Future<AnalysisOutcome> analyze(
    AnalysisRequest request, {
    bool online = false,
    void Function(AnalysisProgress progress)? onProgress,
  }) async {
    final kind = request.kind;
    final text = request.text;
    // L'avancement de départ est connu de l'écran : rien à signaler ici,
    // d'autant que ce code s'exécute pendant la construction du
    // fournisseur.
    final local = await _run(_localTask(kind, text, brands));
    if (!online) return local;
    final links = onlineUrls(local);
    bool isCheckable(ParsedUrl url) =>
        checker.safeBrowsing != null || OnlineLookupTarget.of(url) != null;
    if (!links.any(isCheckable)) {
      return local.withOnline(OnlineStatus.notApplicable);
    }

    // Lecture et pièges finis ; les étapes en ligne réellement prévues.
    final shortened =
        shortLinks != null && links.any(ShortLinkResolver.isShortener);
    final registry = links.any((url) => OnlineLookupTarget.of(url) != null);
    final next = shortened ? StepStatus.pending : StepStatus.working;
    var progress = AnalysisProgress({
      AnalysisStep.read: StepStatus.done,
      AnalysisStep.traps: StepStatus.done,
      if (shortened) AnalysisStep.shortLinks: StepStatus.working,
      AnalysisStep.blocklists: next,
      if (registry) AnalysisStep.siteAge: next,
    });
    void report(AnalysisStep step, StepStatus state) {
      final updated = progress.update(step, state);
      if (updated == progress) return;
      progress = updated;
      onProgress?.call(progress);
    }

    onProgress?.call(progress);
    return await _online(kind, text, links, isCheckable, report).timeout(
      onlineBudget,
      onTimeout: () => local.withOnline(OnlineStatus.unreachable),
    );
  }

  Future<AnalysisOutcome> _online(
    AnalysisKind kind,
    String text,
    List<ParsedUrl> links,
    bool Function(ParsedUrl url) isCheckable,
    void Function(AnalysisStep step, StepStatus state) report,
  ) async {
    // Vraie destination des liens raccourcis : seul le raccourcisseur est
    // contacté. Les destinations sont ensuite vérifiées comme les liens.
    final resolver = shortLinks;
    final resolved = <String, String>{};
    if (resolver != null && links.any(ShortLinkResolver.isShortener)) {
      await Future.wait([
        for (final link in links)
          if (ShortLinkResolver.isShortener(link))
            resolver.resolve(link).then((destination) {
              if (destination != null && destination.href != link.href) {
                resolved[link.href] = destination.href;
              }
            }),
      ]);
    }
    final parser = UrlParser();
    final checkable = {
      for (final url in [
        ...links,
        for (final href in resolved.values)
          if (parser.parse(href) case final ParsedUrl parsed) parsed,
      ])
        if (isCheckable(url)) url.href: url,
    }.values.toList();

    report(AnalysisStep.shortLinks, StepStatus.done);
    report(AnalysisStep.blocklists, StepStatus.working);
    report(AnalysisStep.siteAge, StepStatus.working);
    final evidence = await checker.checkAll(
      checkable,
      onDone: (part) => report(switch (part) {
        OnlineCheckPart.registry => AnalysisStep.siteAge,
        OnlineCheckPart.blocklists => AnalysisStep.blocklists,
      }, StepStatus.done),
    );
    final answered = evidence.values.any(
      (e) =>
          e.reputation.any((r) => r.status != ProviderStatus.unavailable) ||
          e.resolution?.status != LookupStatus.unavailable ||
          e.registration?.status != LookupStatus.unavailable,
    );
    final used = answered ? evidence : const <String, OnlineEvidence>{};
    final outcome = await _run(_onlineTask(kind, text, used, resolved, brands));
    return outcome.withOnline(
      answered ? OnlineStatus.done : OnlineStatus.unreachable,
    );
  }

  /// Analyse immédiate, dans le fil courant, avec les éléments recueillis
  /// en ligne pour chaque nom de site ([evidence]) et les marques de
  /// référence reçues ([brands], sinon celles embarquées).
  static AnalysisOutcome analyzeNow(
    AnalysisKind kind,
    String text, {
    Map<String, OnlineEvidence> evidence = const {},
    List<Brand>? brands,
  }) {
    const context = AnalysisContext();
    final urlAnalyzer = brands == null
        ? UrlAnalyzer()
        : UrlAnalyzer(
            rules: UrlRules(
              brandMatcher: BrandMatcher(registry: BrandRegistry(brands)),
            ),
          );
    final parser = UrlParser();
    OnlineEvidence evidenceFor(String url) {
      final parsed = parser.parse(url);
      if (parsed is! ParsedUrl) return OnlineEvidence.none;
      return evidence[parsed.href] ?? OnlineEvidence.none;
    }

    return switch (kind) {
      AnalysisKind.link => LinkOutcome(
        urlAnalyzer.analyzeOnline(text, context, evidenceFor(text)),
      ),
      AnalysisKind.message => MessageOutcome(
        CombinedAnalyzer(urlAnalyzer: urlAnalyzer)
            .analyze(text, context, online: (link) => evidenceFor(link.url)),
      ),
    };
  }

  /// Liens à vérifier en ligne pour un résultat local, sans doublon.
  static List<ParsedUrl> onlineUrls(AnalysisOutcome outcome) {
    final urls = switch (outcome) {
      LinkOutcome(:final result) => [?result.url],
      MessageOutcome(:final result) => [
        for (final link in result.links) ?link.result.url,
      ],
    };
    return {for (final url in urls) url.href: url}.values.toList();
  }
}

/// Service d'analyse ; remplacé dans les tests.
final Provider<AnalysisService> analysisServiceProvider = Provider(
  (ref) => DeviceAnalysisService(
    checker: ref.watch(onlineCheckerProvider),
    shortLinks: ref.watch(shortLinkResolverProvider),
    brands: ref.watch(referenceBrandsProvider),
  ),
);

/// Étape en cours de l'analyse d'une demande.
// Le type de famille n'est pas exporté par Riverpod.
// ignore: specify_nonobvious_property_types
final analysisProgressProvider = NotifierProvider.autoDispose
    .family<AnalysisProgressController, AnalysisProgress, AnalysisRequest>(
      AnalysisProgressController.new,
    );

/// Retient l'avancement de l'analyse d'une demande.
class AnalysisProgressController extends Notifier<AnalysisProgress> {
  /// Crée le contrôleur pour [request].
  new(this.request);

  /// Demande analysée.
  final AnalysisRequest request;

  @override
  AnalysisProgress build() => AnalysisProgress.start;

  /// Passe à l'avancement [progress].
  void set(AnalysisProgress progress) {
    if (ref.mounted) state = progress;
  }
}

/// Analyse d'une demande. Aucune nouvelle tentative automatique : en cas
/// d'erreur, l'écran l'affiche et propose « Réessayer ». Activer la
/// vérification en ligne relance l'analyse.
// Le type de famille n'est pas exporté par Riverpod.
// ignore: specify_nonobvious_property_types
final analysisProvider = FutureProvider.autoDispose
    .family<AnalysisOutcome, AnalysisRequest>((ref, request) {
      final online = ref.watch(onlineChoiceProvider) == OnlineChoice.enabled;
      final progress = ref.read(analysisProgressProvider(request).notifier);
      final document = request.document?.result;
      return ref
          .watch(analysisServiceProvider)
          .analyze(request, online: online, onProgress: progress.set)
          .then(
            (outcome) => document != null && outcome is MessageOutcome
                ? outcome.withDocument(document)
                : outcome,
          );
    }, retry: (_, _) => null);
