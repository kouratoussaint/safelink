import 'package:material_ui/material_ui.dart';
import 'package:safelink/core/icons/safe_icons.dart';
import 'package:safelink/core/theme/lumiere_tokens.dart';
import 'package:safelink/core/theme/safelink_colors.dart';
import 'package:safelink/core/widgets/lumiere.dart';
import 'package:safelink/l10n/generated/app_localizations.dart';

// Fiche d'un contenu dans la console (maquettes « Fiches — 13/12 ») : état
// en mots, aperçu exact de ce que voient les utilisateurs, informations,
// puis la barre fixe « Modifier » et l'action d'état.

/// Couleur de l'état d'une fiche.
enum FicheTone {
  /// Visible par les utilisateurs.
  live,

  /// Programmé.
  scheduled,

  /// Brouillon, retiré ou terminé.
  hidden,
}

/// Bouton de la barre du bas d'une fiche. [run] rend `true` si l'action a
/// abouti : la fiche se ferme alors et la liste se met à jour.
@immutable
final class FicheAction {
  const new({
    required this.label,
    required this.icon,
    required this.run,
    this.destructive = false,
  });

  final String label;
  final IconData icon;
  final Future<bool> Function(BuildContext context) run;

  /// Action qui retire le contenu (couleur d'alerte).
  final bool destructive;
}

/// Fiche d'un contenu de la console.
class ContentFicheScreen extends StatelessWidget {
  const new({
    required this.title,
    required this.status,
    required this.tone,
    required this.preview,
    this.previewLabel,
    this.infos = const [],
    this.primary,
    this.secondary,
    this.after,
    super.key,
  });

  /// Titre en haut (« Annonce », « Arnaque du moment »…).
  final String title;

  /// État en mots.
  final String status;
  final FicheTone tone;

  /// Aperçu exact, encadré « Ce que voient les utilisateurs ».
  final Widget preview;

  /// Légende de l'aperçu ; par défaut « Ce que voient les utilisateurs ».
  final String? previewLabel;

  /// Lignes d'information (libellé, valeur).
  final List<(String, String)> infos;

  /// Action principale (« Modifier »).
  final FicheAction? primary;

  /// Action d'état (Retirer, Republier, Publier maintenant…).
  final FicheAction? secondary;

  /// Texte sous les informations.
  final Widget? after;

  @override
  Widget build(BuildContext context) {
    final t = LumiereTokens.of(context);
    final colors = SafeLinkColors.of(context);
    final color = switch (tone) {
      FicheTone.live => colors.success,
      FicheTone.scheduled => colors.info,
      FicheTone.hidden => colors.textSecondary,
    };
    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                LumiereSpace.screen,
                8,
                LumiereSpace.screen,
                4,
              ),
              child: Row(
                children: [
                  RoundIconButton(
                    icon: SafeIcons.arrowBack,
                    tooltip: MaterialLocalizations.of(context)
                        .backButtonTooltip,
                    onPressed: () => Navigator.of(context).maybePop(),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(title, style: LumiereType.section(context)),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                  LumiereSpace.screen,
                  8,
                  LumiereSpace.screen,
                  24,
                ),
                children: [
                  _StatusBand(text: status, color: color),
                  const SizedBox(height: 16),
                  FichePreview(label: previewLabel, child: preview),
                  if (infos.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    LumiereTile(
                      child: Column(
                        children: [
                          for (final (i, (label, value)) in infos.indexed) ...[
                            if (i > 0) Divider(height: 16, color: t.separator),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Text(
                                    label,
                                    style: LumiereType.body(
                                      context,
                                      color: t.muted,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Flexible(
                                  flex: 2,
                                  child: Text(
                                    value,
                                    textAlign: TextAlign.end,
                                    style: LumiereType.body(context),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                  if (after case final after?) ...[
                    const SizedBox(height: 12),
                    after,
                  ],
                ],
              ),
            ),
            FicheActionBar(primary: primary, secondary: secondary),
          ],
        ),
      ),
    );
  }
}

/// Aperçu encadré « Ce que voient les utilisateurs ».
class FichePreview extends StatelessWidget {
  const new({required this.child, this.label, super.key});

  final Widget child;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final t = LumiereTokens.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          label ?? AppLocalizations.of(context).ficheUsersSee,
          style: LumiereType.small(context, color: t.muted),
        ),
        const SizedBox(height: 6),
        _Dashed(
          color: t.strokeStrong,
          child: Padding(
            padding: const EdgeInsets.all(14),
            // Aperçu seulement : rien n'y est cliquable.
            child: IgnorePointer(child: child),
          ),
        ),
      ],
    );
  }
}

/// Barre fixe du bas d'une fiche : action d'état puis action principale.
class FicheActionBar extends StatelessWidget {
  const new({this.primary, this.secondary, super.key});

  final FicheAction? primary;
  final FicheAction? secondary;

  @override
  Widget build(BuildContext context) {
    final t = LumiereTokens.of(context);
    final actions = [?secondary, ?primary];
    if (actions.isEmpty) return const SizedBox.shrink();
    return DecoratedBox(
      decoration: BoxDecoration(
        color: t.tile,
        border: Border(top: BorderSide(color: t.separator)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          LumiereSpace.screen,
          10,
          LumiereSpace.screen,
          10,
        ),
        child: Row(
          spacing: 10,
          children: [
            for (final action in actions)
              Expanded(
                child: _ActionButton(
                  action: action,
                  filled: identical(action, primary),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ActionButton extends StatefulWidget {
  const new({required this.action, required this.filled});

  final FicheAction action;
  final bool filled;

  @override
  State<_ActionButton> createState() => _ActionButtonState();
}

class _ActionButtonState extends State<_ActionButton> {
  bool _busy = false;

  Future<void> _run() async {
    setState(() => _busy = true);
    final done = await widget.action.run(context);
    if (!mounted) return;
    setState(() => _busy = false);
    if (done) await Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.action;
    final danger = SafeLinkColors.of(context).danger;
    const size = Size.fromHeight(52);
    final icon = _busy
        ? const SizedBox.square(
            dimension: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : Icon(a.icon);
    final label = Text(a.label, maxLines: 2, textAlign: TextAlign.center);
    final onPressed = _busy ? null : _run;
    if (!widget.filled) {
      return OutlinedButton.icon(
        style: OutlinedButton.styleFrom(
          minimumSize: size,
          foregroundColor: a.destructive ? danger : null,
        ),
        icon: icon,
        label: label,
        onPressed: onPressed,
      );
    }
    return FilledButton.icon(
      style: FilledButton.styleFrom(minimumSize: size),
      icon: icon,
      label: label,
      onPressed: onPressed,
    );
  }
}

class _StatusBand extends StatelessWidget {
  const new({required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: LumiereType.card(context).copyWith(color: color),
            ),
          ),
        ],
      ),
    ),
  );
}

/// Cadre en pointillés autour de l'aperçu.
class _Dashed extends StatelessWidget {
  const new({required this.color, required this.child});

  final Color color;
  final Widget child;

  @override
  Widget build(BuildContext context) => CustomPaint(
    foregroundPainter: _DashPainter(color),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: ColoredBox(
        color: Theme.of(context).colorScheme.surface,
        child: child,
      ),
    ),
  );
}

class _DashPainter extends CustomPainter {
  const new(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Offset.zero & size,
          const Radius.circular(14),
        ).deflate(0.75),
      );
    for (final metric in path.computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += 10) {
        canvas.drawPath(metric.extractPath(d, d + 5), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashPainter old) => old.color != color;
}
