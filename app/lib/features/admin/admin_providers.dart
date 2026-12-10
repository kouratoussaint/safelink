import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/core/widgets/top_toast.dart';
import 'package:safelink/features/account/rewards.dart';
import 'package:safelink/features/admin/admin_models.dart';
import 'package:safelink/features/admin/reauth_sheet.dart';
import 'package:safelink/features/community/account_session.dart';
import 'package:safelink/features/community/community_api.dart';
import 'package:safelink/features/community/remote_catalog.dart';
import 'package:safelink/features/community/remote_content.dart';
import 'package:safelink/features/tips/official_numbers.dart';
import 'package:safelink/l10n/generated/app_localizations.dart';

// État de la console d'administration (ADR 0033) : période du tableau de
// bord, filtres des listes, chargements, et actions envoyées à la fonction
// `admin`.

Future<AccountSession> _session(Ref ref) async {
  final session = await ref.read(accountProvider.notifier).fresh();
  if (session == null || !session.isStaff) throw const CommunityException(401);
  return session;
}

/// Capture d'un signalement « photo » (dossier privé, administrateurs).
// Le type de famille n'est pas exporté par Riverpod.
// ignore: specify_nonobvious_property_types
final adminReportImageProvider = FutureProvider.autoDispose
    .family<Uint8List?, String>((ref, path) async {
      final session = await _session(ref);
      return await ref.watch(communityApiProvider).reportImage(session, path);
    }, retry: (_, _) => null);

/// Valeur simple modifiable (période, filtres).
class ValueController<T> extends Notifier<T> {
  new(this._initial);

  final T _initial;

  @override
  T build() => _initial;

  /// Remplace la valeur.
  // ignore: use_setters_to_change_properties
  void set(T value) => state = value;
}

/// Période du tableau de bord, en jours.
final NotifierProvider<ValueController<int>, int> adminPeriodProvider =
    NotifierProvider.autoDispose(() => ValueController(30));

/// Statistiques du tableau de bord.
final FutureProvider<AdminStats> adminStatsProvider =
    FutureProvider.autoDispose((ref) async {
      final days = ref.watch(adminPeriodProvider);
      final session = await _session(ref);
      return await ref
          .watch(communityApiProvider)
          .adminStats(session, days: days);
    }, retry: (_, _) => null);

/// Filtre des signalements.
@immutable
final class ReportFilter {
  const new({this.status = 'pending', this.kind, this.search = ''});

  /// « pending », « validated », « rejected » ou `null` (tous).
  final String? status;

  /// Type (`ReportKind.code`) ou `null` (tous).
  final String? kind;
  final String search;

  ReportFilter copyWith({
    String? Function()? status,
    String? Function()? kind,
    String? search,
  }) => ReportFilter(
    status: status == null ? this.status : status(),
    kind: kind == null ? this.kind : kind(),
    search: search ?? this.search,
  );

  @override
  bool operator ==(Object other) =>
      other is ReportFilter &&
      other.status == status &&
      other.kind == kind &&
      other.search == search;

  @override
  int get hashCode => Object.hash(status, kind, search);
}

/// Filtre courant des signalements.
final NotifierProvider<ValueController<ReportFilter>, ReportFilter>
adminReportFilterProvider = NotifierProvider.autoDispose(
  () => ValueController(const ReportFilter()),
);

/// Signalements selon le filtre.
final FutureProvider<List<PendingReport>> adminReportsProvider =
    FutureProvider.autoDispose((ref) async {
      final filter = ref.watch(adminReportFilterProvider);
      final session = await _session(ref);
      return await ref
          .watch(communityApiProvider)
          .adminReports(
            session,
            status: filter.status,
            kind: filter.kind,
            search: filter.search,
            limit: 100,
          );
    }, retry: (_, _) => null);

/// Toutes les alertes, retirées comprises.
final FutureProvider<List<CommunityAlert>> adminAlertsProvider =
    FutureProvider.autoDispose((ref) async {
      final session = await _session(ref);
      return await ref
          .watch(communityApiProvider)
          .alerts(limit: 200, token: session.accessToken);
    }, retry: (_, _) => null);

/// Recherche dans les comptes.
final NotifierProvider<ValueController<String>, String>
adminUserSearchProvider = NotifierProvider.autoDispose(
  () => ValueController(''),
);

/// Comptes selon la recherche.
final FutureProvider<List<AdminUser>> adminUsersProvider =
    FutureProvider.autoDispose((ref) async {
      final search = ref.watch(adminUserSearchProvider);
      final session = await _session(ref);
      return await ref
          .watch(communityApiProvider)
          .adminUsers(session, search: search);
    }, retry: (_, _) => null);

/// Journal des actions.
final FutureProvider<List<AdminLogEntry>> adminLogProvider =
    FutureProvider.autoDispose((ref) async {
      final limit = ref.watch(adminLogLimitProvider);
      final session = await _session(ref);
      return await ref
          .watch(communityApiProvider)
          .adminLog(session, limit: limit);
    }, retry: (_, _) => null);

/// Nombre de lignes du journal chargées (« Afficher plus » en ajoute 100).
final NotifierProvider<ValueController<int>, int> adminLogLimitProvider =
    NotifierProvider.autoDispose(() => ValueController(100));

/// Vie d'une alerte (console du 10/12/2026).
// Le type de famille n'est pas exporté par Riverpod.
// ignore: specify_nonobvious_property_types
final adminAlertLifeProvider = FutureProvider.autoDispose
    .family<AlertLife, String>((ref, id) async {
      final session = await _session(ref);
      return await ref.watch(communityApiProvider).adminAlertLife(session, id);
    }, retry: (_, _) => null);

/// Évènements notifiés sur le téléphone du membre connecté.
final FutureProvider<Set<String>> myTeamPushProvider =
    FutureProvider.autoDispose((ref) async {
      final session = await _session(ref);
      return await ref.watch(communityApiProvider).myTeamPush(session);
    }, retry: (_, _) => null);

/// Connexion à confirmer avant une action sensible (rôle, suppression,
/// réglages de l'appli) : rend vrai si la personne s'est reconnectée.
/// Fourni par la console (feuille « Confirmez que c'est vous »).
typedef Reauthenticate = Future<bool> Function(BuildContext context);

/// Feuille de reconnexion de la console ; remplacée dans les tests.
final Provider<Reauthenticate?> reauthenticateProvider = Provider(
  (ref) => null,
);

/// Arnaques du moment, publiées ou retirées (onglet Contenus).
final FutureProvider<List<RemoteScam>> adminScamsProvider =
    FutureProvider.autoDispose((ref) async {
      final session = await _session(ref);
      return await ref
          .watch(communityApiProvider)
          .scamAlerts(token: session.accessToken);
    }, retry: (_, _) => null);

/// Annonces, en cours ou passées (onglet Contenus).
final FutureProvider<List<Announcement>> adminAnnouncementsProvider =
    FutureProvider.autoDispose((ref) async {
      final session = await _session(ref);
      return await ref
          .watch(communityApiProvider)
          .announcements(token: session.accessToken);
    }, retry: (_, _) => null);

/// Retours « résultat faux » : traités ou non.
final NotifierProvider<ValueController<bool>, bool>
adminFeedbackHandledProvider = NotifierProvider.autoDispose(
  () => ValueController(false),
);

/// Retours « Ce résultat est faux ? » (étape 4b).
final FutureProvider<List<AdminFeedback>> adminFeedbackProvider =
    FutureProvider.autoDispose((ref) async {
      final handled = ref.watch(adminFeedbackHandledProvider);
      final session = await _session(ref);
      return await ref
          .watch(communityApiProvider)
          .adminFeedback(session, handled: handled);
    }, retry: (_, _) => null);

/// Courriels de l'équipe (administrateurs).
final FutureProvider<AdminMailSettings> adminMailProvider =
    FutureProvider.autoDispose((ref) async {
      final session = await _session(ref);
      return await ref.watch(communityApiProvider).adminMailSettings(session);
    }, retry: (_, _) => null);

/// Numéros officiels, masqués compris (administrateurs).
final FutureProvider<List<OfficialNumber>> adminNumbersProvider =
    FutureProvider.autoDispose((ref) async {
      final session = await _session(ref);
      final rows = await ref
          .watch(communityApiProvider)
          .contentRows(TeamTables.numbers, token: session.accessToken);
      return [for (final row in rows) ?OfficialNumber.fromRow(row)]
        ..sort((a, b) => a.sort.compareTo(b.sort));
    }, retry: (_, _) => null);

/// Fonction SQL de la console [name] ; puis relit les numéros (console et
/// fiche d'urgence). Lève une erreur si l'appel échoue.
Future<void> runNumbersRpc(
  WidgetRef ref,
  String name,
  Map<String, Object?> body,
) async {
  final session = await ref.read(accountProvider.notifier).fresh();
  if (session == null || !session.isAdmin) throw const CommunityException(401);
  await ref.read(communityApiProvider).adminRpc(session, name, body);
  ref.invalidate(adminNumbersProvider);
  await ref.read(teamNumberRowsProvider.notifier).refresh();
}

/// Enregistre le réglage des courriels, sans recharger la console.
Future<void> saveMailSettings(WidgetRef ref, AdminMailSettings settings) async {
  final session = await ref.read(accountProvider.notifier).fresh();
  if (session == null || !session.isAdmin) throw const CommunityException(401);
  await ref.read(communityApiProvider).adminMailSave(session, settings);
}

/// Photos de profil à modérer (étape 4b).
final FutureProvider<List<AdminAvatar>> adminAvatarsProvider =
    FutureProvider.autoDispose((ref) async {
      final session = await _session(ref);
      return await ref
          .watch(communityApiProvider)
          .adminAvatars(session, limit: 200);
    }, retry: (_, _) => null);

/// Photos de profil connues de la console, par compte et par e-mail
/// (auteurs du journal, examens par membre) ; vide tant qu'elles se
/// chargent.
final Provider<AvatarIndex> adminAvatarIndexProvider = Provider((ref) {
  final avatars = ref.watch(adminAvatarsProvider).value ?? const [];
  return (
    byUser: {for (final a in avatars) a.userId: a},
    byEmail: {
      for (final a in avatars)
        if (a.email case final email?) email.toLowerCase(): a,
    },
  );
});

/// Photos de profil par compte et par e-mail.
typedef AvatarIndex = ({
  Map<String, AdminAvatar> byUser,
  Map<String, AdminAvatar> byEmail,
});

/// Points, niveau et badges d'un compte, pour sa fiche.
// ignore: specify_nonobvious_property_types
final adminRewardsProvider = FutureProvider.autoDispose
    .family<RewardStats, String>((ref, userId) async {
      final session = await _session(ref);
      return await ref
          .watch(communityApiProvider)
          .adminRewards(session, userId);
    }, retry: (_, _) => null);

/// Envoie [action] à la fonction `admin`, montre le résultat et recharge
/// la console. Rend la réponse du serveur, ou `null` en cas d'échec.
Future<Map<String, Object?>?> runAdminAction(
  BuildContext context,
  WidgetRef ref,
  Map<String, Object?> action, {
  String Function(Map<String, Object?> reply)? message,
  bool retry = true,
}) async {
  final l10n = AppLocalizations.of(context);
  final messenger = Toaster.of(context);
  void show(String text) => messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
  try {
    final session = await ref.read(accountProvider.notifier).fresh();
    if (session == null) {
      show(l10n.adminSessionEnded);
      return null;
    }
    final reply = await ref
        .read(communityApiProvider)
        .adminAction(session, action);
    show(message?.call(reply) ?? l10n.consoleDone);
    ref
      ..invalidate(adminStatsProvider)
      ..invalidate(adminReportsProvider)
      ..invalidate(adminAlertsProvider)
      ..invalidate(adminUsersProvider)
      ..invalidate(adminLogProvider)
      ..invalidate(adminScamsProvider)
      ..invalidate(adminAnnouncementsProvider)
      ..invalidate(adminFeedbackProvider)
      ..invalidate(adminAvatarsProvider)
      ..invalidate(adminMailProvider)
      ..invalidate(adminRewardsProvider)
      ..invalidate(remoteScamRowsProvider)
      ..invalidate(announcementsProvider);
    if (action['action'] == 'reglage') {
      await ref.read(remoteSettingsProvider.notifier).refresh();
    }
    return reply;
  } on CommunityException catch (e) {
    // Action sensible avec une connexion trop ancienne : on demande de
    // confirmer que c'est bien la personne, puis on réessaie une fois.
    if (e.code == 'REAUTH' && retry) {
      final reauth = ref.read(reauthenticateProvider) ?? showReauthSheet;
      if (context.mounted && await reauth(context) && context.mounted) {
        return await runAdminAction(
          context,
          ref,
          action,
          message: message,
          retry: false,
        );
      }
      show(l10n.reauthCancelled);
      return null;
    }
    show(e.code == 'SELF' ? l10n.consoleSelf : l10n.adminActionFailed);
    return null;
  }
}
