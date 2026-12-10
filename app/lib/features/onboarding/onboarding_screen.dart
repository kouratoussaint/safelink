import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/app/routes.dart';
import 'package:safelink/core/icons/duo_icon.dart';
import 'package:safelink/core/icons/safe_icons.dart';
import 'package:safelink/core/illustrations/illustration.dart';
import 'package:safelink/core/motion/appear.dart';
import 'package:safelink/core/speech/speaker.dart';
import 'package:safelink/core/theme/brand_palette.dart';
import 'package:safelink/core/theme/safelink_colors.dart';
import 'package:safelink/core/widgets/surfaces.dart';
import 'package:safelink/features/analysis/analysis_service.dart';
import 'package:safelink/features/data/reference_data.dart';
import 'package:safelink/features/onboarding/onboarding_controller.dart';
import 'package:safelink/features/online/online_controller.dart';
import 'package:safelink/features/results/listen_button.dart';
import 'package:safelink/features/results/verdict_hero.dart';
import 'package:safelink/features/results/verdict_presentation.dart';
import 'package:safelink/l10n/generated/app_localizations.dart';

/// Présentation de première ouverture, en cinq étapes : mission, limites,
/// confidentialité, choix de la vérification en ligne, puis un premier essai
/// guidé sur un faux message, vérifié par le vrai moteur (recommandations
/// du 10/12/2026). Aucun compte, aucune autorisation Android demandée.
class OnboardingScreen extends ConsumerStatefulWidget {
  const new({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  static const _pageCount = 5;

  /// Résultat du premier essai, une fois « Vérifier ce message » touché.
  MessageOutcome? _trial;

  final _controller = PageController();
  int _page = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _next() => _controller.nextPage(
    duration: const Duration(milliseconds: 250),
    curve: Curves.easeOut,
  );

  /// Retient le choix pour la vérification en ligne, puis passe à l'essai.
  Future<void> _chooseOnline({required bool online}) async {
    await ref.read(onlineChoiceProvider.notifier).select(enabled: online);
    await _next();
  }

  /// Premier essai : le message d'exemple passe par le vrai moteur, sur le
  /// téléphone (il ne contient aucun lien).
  void _verifyTrial(String message) {
    setState(() {
      _trial = DeviceAnalysisService.analyzeNow(
        AnalysisKind.message,
        message,
        brands: ref.read(referenceBrandsProvider),
      ) as MessageOutcome;
    });
  }

  /// Fin de la présentation (essai fait ou passé).
  Future<void> _finish() async {
    await ref.read(onboardingDoneProvider.notifier).complete();
    if (mounted) context.go(AppRoutes.home);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final pages = [
      _OnboardingPage(
        illustration: Illustrations.hero,
        title: l10n.onboardingMissionTitle,
        body: l10n.onboardingMissionBody,
        points: [
          l10n.onboardingMissionPoint1,
          l10n.onboardingMissionPoint2,
          l10n.onboardingMissionPoint3,
        ],
        footnote: l10n.onboardingByline,
      ),
      _OnboardingPage(
        illustration: Illustrations.unknown,
        title: l10n.onboardingLimitsTitle,
        body: l10n.onboardingLimitsBody,
        points: [
          l10n.onboardingLimitsPoint1,
          l10n.onboardingLimitsPoint2,
          l10n.onboardingLimitsPoint3,
        ],
      ),
      _OnboardingPage(
        illustration: Illustrations.privacy,
        title: l10n.onboardingPrivacyTitle,
        body: l10n.onboardingPrivacyBody,
        points: [
          l10n.onboardingPrivacyPoint1,
          l10n.onboardingPrivacyPoint2,
          l10n.onboardingPrivacyPoint3,
        ],
      ),
      _OnboardingPage(
        illustration: Illustrations.online,
        title: l10n.onboardingOnlineTitle,
        body: l10n.onboardingOnlineBody,
        points: ref.watch(googleEnabledProvider)
            ? [
                l10n.onboardingOnlineGooglePoint1,
                l10n.onboardingOnlineGooglePoint2,
                l10n.onboardingOnlinePoint3,
              ]
            : [
                l10n.onboardingOnlinePoint1,
                l10n.onboardingOnlinePoint2,
                l10n.onboardingOnlinePoint3,
              ],
      ),
      _TrialPage(outcome: _trial, onSkip: _finish),
    ];
    final online = _page == _pageCount - 2;
    final last = _page == _pageCount - 1;
    return PopScope<Object?>(
      // Retour revient à l'étape précédente ; sur la première, il ferme
      // l'application comme d'habitude.
      canPop: _page == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _controller.previousPage(
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      },
      child: Scaffold(
        backgroundColor: Theme.of(context).colorScheme.surface,
        body: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: PageView(
                  controller: _controller,
                  onPageChanged: (page) => setState(() => _page = page),
                  children: pages,
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _Dots(
                      page: _page,
                      count: _pageCount,
                      label: l10n.onboardingStep(_page + 1, _pageCount),
                    ),
                    const SizedBox(height: 16),
                    if (online) ...[
                      FilledButton(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(56),
                        ),
                        onPressed: () => _chooseOnline(online: true),
                        child: Text(l10n.onboardingOnlineEnable),
                      ),
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: () => _chooseOnline(online: false),
                        child: Text(l10n.onboardingOnlineDecline),
                      ),
                    ] else if (last)
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(56),
                        ),
                        icon: _trial == null
                            ? const Icon(SafeIcons.verifiedUser)
                            : null,
                        onPressed: _trial == null
                            ? () => _verifyTrial(l10n.onboardingTrialMessage)
                            : _finish,
                        label: Text(
                          _trial == null
                              ? l10n.onboardingTrialVerify
                              : l10n.onboardingStart,
                        ),
                      )
                    else
                      FilledButton(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(56),
                        ),
                        onPressed: _next,
                        child: Text(l10n.onboardingNext),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Étapes de la présentation : un point par étape, l'étape courante
/// allongée ; « Étape 1 sur 4 » en petit dessous.
class _Dots extends StatelessWidget {
  const new({required this.page, required this.count, required this.label});

  final int page;
  final int count;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = SafeLinkColors.of(context);
    final duration = reduceMotion(context)
        ? Duration.zero
        : const Duration(milliseconds: 250);
    return Column(
      children: [
        ExcludeSemantics(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < count; i++)
                AnimatedContainer(
                  duration: duration,
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: i == page ? 24 : 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: i == page
                        ? theme.colorScheme.primary
                        : theme.colorScheme.outlineVariant,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Text(
          label,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: colors.textSecondary,
          ),
        ),
      ],
    );
  }
}

class _OnboardingPage extends StatelessWidget {
  const new({
    required this.illustration,
    required this.title,
    required this.body,
    required this.points,
    this.footnote,
  });

  final Illustrations illustration;
  final String title;
  final String body;
  final List<String> points;

  /// Petite ligne sous les points (développeur, gratuité).
  final String? footnote;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = SafeLinkColors.of(context);
    final primary = theme.colorScheme.primary;
    final footnote = this.footnote;
    final speech = [
      title,
      body,
      ...points,
      ?footnote,
    ].map(spokenSentence).join(' ');
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
      children: [
        Appear(
          child: LayoutBuilder(
            builder: (context, constraints) => Center(
              child: Illustration(
                illustration,
                width: constraints.maxWidth.clamp(0, 300).toDouble(),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Semantics(
          header: true,
          child: Text(
            title,
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineSmall?.copyWith(letterSpacing: -0.3),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          body,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyLarge?.copyWith(
            color: colors.textSecondary,
          ),
        ),
        const SizedBox(height: 14),
        Center(child: ListenButton(text: speech)),
        const SizedBox(height: 18),
        Container(
          decoration: BoxDecoration(
            color: colors.canvas,
            borderRadius: BorderRadius.circular(14),
          ),
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 2),
          child: Column(
            children: [
              for (final point in points)
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ExcludeSemantics(
                        child: Container(
                          width: 26,
                          height: 26,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: theme.colorScheme.primaryContainer,
                          ),
                          child: Icon(
                            SafeIcons.check,
                            size: 18,
                            color: primary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(point, style: theme.textTheme.bodyLarge),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        if (footnote != null) ...[
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ExcludeSemantics(
                child: DuoIcon(
                  SafeIcons.verifiedUser,
                  size: 18,
                  color: colors.textSecondary,
                  accent: BrandPalette.turquoise.withValues(alpha: 0.5),
                ),
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  footnote,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colors.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

/// Dernière étape : un faux message à vérifier, puis son verdict.
class _TrialPage extends StatelessWidget {
  const new({required this.outcome, required this.onSkip});

  /// Résultat du moteur ; `null` tant que l'essai n'est pas fait.
  final MessageOutcome? outcome;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = SafeLinkColors.of(context);
    final outcome = this.outcome;
    final children = <Widget>[];
    if (outcome == null) {
      children.addAll([
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            onPressed: onSkip,
            child: Text(l10n.onboardingTrialSkip),
          ),
        ),
        Semantics(
          header: true,
          child: Text(
            l10n.onboardingTrialTitle,
            style: theme.textTheme.headlineSmall?.copyWith(letterSpacing: -0.3),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          l10n.onboardingTrialBody,
          style: theme.textTheme.bodyLarge?.copyWith(
            color: colors.textSecondary,
          ),
        ),
        const SizedBox(height: 20),
        SoftCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  ExcludeSemantics(
                    child: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: colors.canvas,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        SafeIcons.sms,
                        size: 18,
                        color: colors.textSecondary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.onboardingTrialSender,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        l10n.onboardingTrialSample,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                decoration: BoxDecoration(
                  color: colors.canvas,
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(4),
                    topRight: Radius.circular(14),
                    bottomLeft: Radius.circular(14),
                    bottomRight: Radius.circular(14),
                  ),
                ),
                child: Text(
                  l10n.onboardingTrialMessage,
                  style: theme.textTheme.bodyLarge?.copyWith(height: 1.5),
                ),
              ),
            ],
          ),
        ),
      ]);
    } else {
      final result = outcome.result;
      final presentation = VerdictPresentation.forCombined(result.level, l10n);
      children.addAll([
        const SizedBox(height: 8),
        VerdictHero(
          presentation: presentation,
          compact: true,
          speech: verdictSpeech(
            l10n,
            presentation,
            signals: result.message.signals,
            actions: result.recommendedActions,
          ),
        ),
        const SizedBox(height: 16),
        SoftCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.onboardingTrialBravo,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                l10n.onboardingTrialBravoBody,
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: colors.textSecondary,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SoftCard(
          color: Color.alphaBlend(
            BrandPalette.turquoise.withValues(alpha: 0.12),
            theme.colorScheme.surface,
          ),
          child: Row(
            children: [
              ExcludeSemantics(
                child: Icon(SafeIcons.lock, color: theme.colorScheme.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  l10n.onboardingTrialReminder,
                  style: theme.textTheme.bodyLarge,
                ),
              ),
            ],
          ),
        ),
      ]);
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
      children: children,
    );
  }
}
