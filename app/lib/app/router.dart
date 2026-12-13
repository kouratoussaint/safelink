import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:safelink/app/routes.dart';
import 'package:safelink/app/shell.dart';
import 'package:safelink/core/motion/grow_page.dart';
import 'package:safelink/features/account/account_screen.dart';
import 'package:safelink/features/account/my_reports_screen.dart';
import 'package:safelink/features/admin/admin_console.dart';
import 'package:safelink/features/analysis/analysis_screen.dart';
import 'package:safelink/features/analysis/analysis_service.dart';
import 'package:safelink/features/apk/apk_check.dart';
import 'package:safelink/features/apk/apk_screen.dart';
import 'package:safelink/features/apps/apps_screen.dart';
import 'package:safelink/features/capture/capture_reader.dart';
import 'package:safelink/features/capture/capture_screen.dart';
import 'package:safelink/features/community/alert_detail_screen.dart';
import 'package:safelink/features/community/alerts_screen.dart';
import 'package:safelink/features/community/announcement_screen.dart';
import 'package:safelink/features/community/community_api.dart';
import 'package:safelink/features/community/push_listener.dart';
import 'package:safelink/features/data/data_updater.dart';
import 'package:safelink/features/document/document_check.dart';
import 'package:safelink/features/document/document_screen.dart';
import 'package:safelink/features/feedback/crash_report.dart';
import 'package:safelink/features/help/help_screen.dart';
import 'package:safelink/features/help/not_found_screen.dart';
import 'package:safelink/features/help/privacy_screen.dart';
import 'package:safelink/features/history/history_entry_screen.dart';
import 'package:safelink/features/history/history_screen.dart';
import 'package:safelink/features/home/home_screen.dart';
import 'package:safelink/features/install/install_sheet.dart';
import 'package:safelink/features/onboarding/onboarding_controller.dart';
import 'package:safelink/features/onboarding/onboarding_screen.dart';
import 'package:safelink/features/scanner/scanner_screen.dart';
import 'package:safelink/features/settings/about_screen.dart';
import 'package:safelink/features/settings/settings_screen.dart';
import 'package:safelink/features/share/share_handler.dart';
import 'package:safelink/features/share/share_screen.dart';
import 'package:safelink/features/share/shared_content.dart';
import 'package:safelink/features/tips/official_number_screen.dart';
import 'package:safelink/features/tips/scam_alerts.dart';
import 'package:safelink/features/tips/tips_screen.dart';
import 'package:safelink/features/update/update_screen.dart';
import 'package:safelink_engine/safelink_engine.dart';

/// Arnaque du moment (avant `:id`, qui prendrait « arnaques »).
GoRoute _scamAlertRoute() => GoRoute(
  path: 'arnaques/:id',
  builder: (context, state) => ScamAlertScreen(id: state.pathParameters['id']!),
);

/// Fiches de prévention et arnaques du moment, sous la liste des conseils.
List<RouteBase> _tipRoutes() => [
  _scamAlertRoute(),
  GoRoute(
    path: ':id',
    builder: (context, state) =>
        TipDetailScreen(id: state.pathParameters['id']!),
  ),
];

/// Mise à jour de SafeLink (ADR 0023).
GoRoute _updateRoute() => GoRoute(
  path: AppRoutes.updateSegment,
  builder: (context, state) => const UpdateScreen(),
);

/// Confidentialité, avec « À propos » sous elle.
GoRoute _privacyRoute() => GoRoute(
  path: AppRoutes.privacySegment,
  builder: (context, state) => const PrivacyScreen(),
  routes: [
    GoRoute(
      path: AppRoutes.aboutSegment,
      builder: (context, state) => const AboutScreen(),
    ),
  ],
);

/// Aide, avec les écrans vers lesquels elle mène, dans le même onglet :
/// Retour revient à l'aide, puis à l'écran d'où elle a été ouverte.
GoRoute _helpRoute() => GoRoute(
  path: 'aide',
  builder: (context, state) => const HelpScreen(),
  routes: [
    GoRoute(
      path: AppRoutes.tipsSegment,
      builder: (context, state) => const TipsScreen(),
      routes: _tipRoutes(),
    ),
    _privacyRoute(),
  ],
);

/// Routeur de l'application : quatre onglets (Accueil, Historique, Conseils,
/// Paramètres), chacun avec sa propre pile de navigation, précédés à la
/// première ouverture d'une courte présentation. Un écran ouvert depuis un
/// autre s'ouvre dans le même onglet (voir [RelativeNavigation]).
final routerProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(
    initialLocation: AppRoutes.home,
    // Adresse inconnue : page en français, retour à l'accueil.
    errorBuilder: (context, state) => const NotFoundScreen(),
    redirect: (context, state) {
      final done = ref.read(onboardingDoneProvider);
      final onOnboarding = state.matchedLocation == AppRoutes.onboarding;
      if (!done && !onOnboarding) return AppRoutes.onboarding;
      if (done && onOnboarding) return AppRoutes.home;
      return null;
    },
    routes: [
      GoRoute(
        path: AppRoutes.onboarding,
        builder: (context, state) => const OnboardingScreen(),
      ),
      GoRoute(
        path: AppRoutes.scanner,
        builder: (context, state) => const ScannerScreen(),
      ),
      GoRoute(
        path: '/annonce/:id',
        pageBuilder: (context, state) => growPage(
          state,
          AnnouncementScreen(id: state.pathParameters['id']!),
        ),
      ),
      GoRoute(
        path: '/numero/:id',
        pageBuilder: (context, state) => growPage(
          state,
          OfficialNumberScreen(id: state.pathParameters['id']!),
        ),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => ShareHandler(
          child: DataUpdater(
            child: PushListener(
              child: CrashPrompt(
                child: InstallPrompt(child: AppShell(shell: shell)),
              ),
            ),
          ),
        ),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.home,
                builder: (context, state) => const HomeScreen(),
                routes: [
                  _helpRoute(),
                  _scamAlertRoute(),
                  _updateRoute(),
                  GoRoute(
                    path: 'capture',
                    builder: (context, state) => CaptureScreen(
                      request: switch (state.extra) {
                        final CaptureRequest request => request,
                        _ => null,
                      },
                    ),
                  ),
                  GoRoute(
                    path: 'applis',
                    builder: (context, state) => const AppsScreen(),
                  ),
                  GoRoute(
                    path: 'apk',
                    builder: (context, state) => ApkScreen(
                      request: switch (state.extra) {
                        final ApkCheckRequest request => request,
                        _ => null,
                      },
                    ),
                  ),
                  GoRoute(
                    path: 'document',
                    builder: (context, state) => DocumentScreen(
                      request: switch (state.extra) {
                        final DocumentRequest request => request,
                        _ => null,
                      },
                    ),
                  ),
                  GoRoute(
                    path: 'partage',
                    builder: (context, state) => ShareScreen(
                      plan: switch (state.extra) {
                        final SharePlan plan => plan,
                        _ => null,
                      },
                    ),
                  ),
                  GoRoute(
                    path: 'analyse',
                    builder: (context, state) => AnalysisScreen(
                      request: switch (state.extra) {
                        final AnalysisRequest request => request,
                        _ => null,
                      },
                    ),
                    routes: [
                      GoRoute(
                        path: 'lien',
                        builder: (context, state) => switch (state.extra) {
                          (
                            final UrlAnalysisResult result,
                            final OnlineStatus online,
                            final UrlAnalysisResult? destination,
                          ) =>
                            LinkResultScreen(
                              result: result,
                              online: online,
                              destination: destination,
                            ),
                          (
                            final UrlAnalysisResult result,
                            final OnlineStatus online,
                          ) =>
                            LinkResultScreen(result: result, online: online),
                          final UrlAnalysisResult result => LinkResultScreen(
                            result: result,
                          ),
                          _ => const LinkResultScreen(result: null),
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.communityAlerts,
                builder: (context, state) => const CommunityAlertsScreen(),
                routes: [
                  _scamAlertRoute(),
                  GoRoute(
                    path: ':id',
                    pageBuilder: (context, state) => growPage(
                      state,
                      AlertDetailScreen(
                        alertId: state.pathParameters['id']!,
                        alert: state.extra is CommunityAlert
                            ? state.extra! as CommunityAlert
                            : null,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.history,
                builder: (context, state) => const HistoryScreen(),
                routes: [
                  GoRoute(
                    path: ':id',
                    pageBuilder: (context, state) => growPage(
                      state,
                      HistoryEntryScreen(id: state.pathParameters['id']!),
                    ),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.tips,
                builder: (context, state) => const TipsScreen(),
                routes: _tipRoutes(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.settings,
                builder: (context, state) => const SettingsScreen(),
                routes: [
                  _updateRoute(),
                  GoRoute(
                    path: AppRoutes.accountSegment,
                    builder: (context, state) => const AccountScreen(),
                    routes: [
                      GoRoute(
                        path: AppRoutes.myReportsSegment,
                        builder: (context, state) => const MyReportsScreen(),
                      ),
                    ],
                  ),
                  GoRoute(
                    path: AppRoutes.adminSegment,
                    builder: (context, state) => const AdminScreen(),
                  ),
                  GoRoute(
                    path: SettingsSegments.checks,
                    builder: (context, state) => const ChecksSettingsScreen(),
                    routes: [_privacyRoute()],
                  ),
                  GoRoute(
                    path: SettingsSegments.display,
                    builder: (context, state) => const DisplaySettingsScreen(),
                  ),
                  GoRoute(
                    path: SettingsSegments.notifications,
                    builder: (context, state) =>
                        const NotificationSettingsScreen(),
                  ),
                  GoRoute(
                    path: SettingsSegments.shortcuts,
                    builder: (context, state) => const ShortcutSettingsScreen(),
                  ),
                  GoRoute(
                    path: SettingsSegments.data,
                    builder: (context, state) => const DataSettingsScreen(),
                  ),
                  GoRoute(
                    path: SettingsSegments.info,
                    builder: (context, state) => const InfoSettingsScreen(),
                    routes: [
                      GoRoute(
                        path: AppRoutes.aboutSegment,
                        builder: (context, state) => const AboutScreen(),
                      ),
                      _privacyRoute(),
                      _helpRoute(),
                      _updateRoute(),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    ],
  );
  // Écran ouvert, pour le rapport d'erreur (identifiants masqués).
  void track() => CrashRecorder.screen = maskScreen(
    router.routeInformationProvider.value.uri.path,
  );
  router.routerDelegate.addListener(track);
  ref
    ..onDispose(() => router.routerDelegate.removeListener(track))
    ..onDispose(router.dispose);
  return router;
});
