import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/app/routes.dart';
import 'package:safelink/core/settings/preferences.dart';
import 'package:safelink/core/widgets/top_toast.dart';
import 'package:safelink/features/account/account_screen.dart';
import 'package:safelink/features/account/rewards_views.dart';
import 'package:safelink/features/community/account_session.dart';
import 'package:safelink/features/community/alerts_screen.dart';
import 'package:safelink/features/community/push_alerts.dart';
import 'package:safelink/l10n/generated/app_localizations.dart';

/// Démarre les alertes de la communauté et ouvre la liste des alertes
/// quand une notification est touchée. Placé autour des onglets : rien ne
/// se passe avant la fin de la présentation (l'autorisation des
/// notifications est demandée après).
class PushListener extends ConsumerStatefulWidget {
  const new({required this.child, super.key});

  final Widget child;

  @override
  ConsumerState<PushListener> createState() => _PushListenerState();
}

class _PushListenerState extends ConsumerState<PushListener> {
  StreamSubscription<PushEvent>? _events;

  @override
  void initState() {
    super.initState();
    final platform = ref.read(pushPlatformProvider);
    _events = platform.events.listen(_onEvent);
    unawaited(_start(platform));
  }

  /// Compte dont le téléphone reçoit les « Bravo ».
  static const _followedKey = 'push_followed_account';

  Future<void> _follow(String? userId) async {
    final prefs = ref.read(sharedPreferencesProvider);
    final previous = prefs.getString(_followedKey);
    if (previous == userId) return;
    await ref.read(pushPlatformProvider).follow(userId, previous: previous);
    if (userId == null) {
      await prefs.remove(_followedKey);
    } else {
      await prefs.setString(_followedKey, userId);
    }
  }

  Future<void> _start(PushPlatform platform) async {
    await platform.start(enabled: ref.read(pushChoiceProvider));
    ref.listenManual(
      accountProvider.select((s) => s.value?.userId),
      (_, userId) => unawaited(_follow(userId)),
      fireImmediately: true,
    );
    final initial = await platform.initialEvent();
    if (initial != null) _onEvent(initial);
  }

  void _onEvent(PushEvent event) {
    if (!mounted) return;
    if (event.type == 'points') {
      _onPoints(event);
      return;
    }
    if (event.type == 'examen') {
      _onReviewed(event);
      return;
    }
    if (event.type == 'equipe') {
      _onTeam(event);
      return;
    }
    ref.invalidate(communityAlertsProvider);
    if (event.opened) {
      GoRouter.of(context).go(AppRoutes.communityAlerts);
      return;
    }
    // L'appli est ouverte : le système n'affiche pas la notification, un
    // bandeau la remplace.
    final l10n = AppLocalizations.of(context);
    Toaster.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 8),
          content: Text(event.title ?? l10n.alertsTitle),
          action: SnackBarAction(
            label: l10n.alertsSee,
            onPressed: () => GoRouter.of(context).go(AppRoutes.communityAlerts),
          ),
        ),
      );
  }

  /// Notification de l'équipe (signalement à examiner, retour…) : ouvre la
  /// console.
  void _onTeam(PushEvent event) {
    if (event.opened) {
      GoRouter.of(context).go(AppRoutes.admin);
      return;
    }
    final l10n = AppLocalizations.of(context);
    Toaster.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 8),
          content: Text(event.title ?? l10n.consoleTitle),
          action: SnackBarAction(
            label: l10n.pushPointsSee,
            onPressed: () => GoRouter.of(context).go(AppRoutes.admin),
          ),
        ),
      );
  }

  /// Un signalement du compte a été examiné sans alerte : la réponse de
  /// l'équipe est dans « Mes signalements ».
  void _onReviewed(PushEvent event) {
    ref.invalidate(myReportsProvider);
    if (event.opened) {
      GoRouter.of(context).go(AppRoutes.myReports);
      return;
    }
    final l10n = AppLocalizations.of(context);
    Toaster.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 8),
          content: Text(event.title ?? l10n.pushReviewedTitle),
          action: SnackBarAction(
            label: l10n.pushPointsSee,
            onPressed: () => GoRouter.of(context).go(AppRoutes.myReports),
          ),
        ),
      );
  }

  /// « Bravo » : un signalement du compte est validé.
  void _onPoints(PushEvent event) {
    ref.invalidate(rewardsProvider);
    if (event.opened) {
      GoRouter.of(context).go(AppRoutes.account);
      return;
    }
    final l10n = AppLocalizations.of(context);
    Toaster.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 8),
          content: Text(event.title ?? l10n.bravoTitle),
          action: SnackBarAction(
            label: l10n.pushPointsSee,
            onPressed: () => GoRouter.of(context).go(AppRoutes.account),
          ),
        ),
      );
  }

  @override
  void dispose() {
    unawaited(_events?.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
