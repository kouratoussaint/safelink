import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/app/router.dart';
import 'package:safelink/core/platform/platform_features.dart';
import 'package:safelink/core/settings/theme_mode_controller.dart';
import 'package:safelink/core/theme/app_theme.dart';
import 'package:safelink/core/theme/safelink_colors.dart';
import 'package:safelink/core/widgets/top_toast.dart';
import 'package:safelink/l10n/generated/app_localizations.dart';

/// Largeur maximale du contenu sur ordinateur.
const double desktopMaxWidth = 860;

/// Agrandissement des textes sur ordinateur.
const double desktopTextScale = 1.12;

/// Largeur maximale de SafeLink Web sur un grand écran : une colonne de
/// téléphone, centrée.
const double webMaxWidth = 560;

/// Racine de l'application SafeLink.
class SafeLinkApp extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: ref.watch(themeModeProvider),
      routerConfig: ref.watch(routerProvider),
      // Sur ordinateur : textes un peu plus grands (on lit plus loin de
      // l'écran) et, dans une fenêtre très large, une colonne centrée sur
      // le fond de page. Dans un navigateur : une colonne de téléphone,
      // centrée sur les grands écrans.
      // Messages brefs en haut de l'écran, dans toute l'appli.
      builder: switch (ref.watch(platformFeaturesProvider)) {
        PlatformFeatures(web: true) => (context, child) => TopToastHost(
          child: ColoredBox(
            color: SafeLinkColors.of(context).canvas,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: webMaxWidth),
                child: child,
              ),
            ),
          ),
        ),
        PlatformFeatures(desktop: true) => (context, child) {
          final media = MediaQuery.of(context);
          return TopToastHost(
            child: MediaQuery(
              data: media.copyWith(
                textScaler: TextScaler.linear(
                  media.textScaler.scale(desktopTextScale),
                ),
              ),
              child: ColoredBox(
                color: SafeLinkColors.of(context).canvas,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: desktopMaxWidth,
                    ),
                    child: child,
                  ),
                ),
              ),
            ),
          );
        },
        _ => (context, child) => TopToastHost(child: child!),
      },
      locale: const Locale('fr'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        // Matériel, Cupertino et widgets : tous traduits en français.
        ...GlobalMaterialLocalizations.delegates,
      ],
    );
  }
}
