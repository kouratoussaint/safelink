import 'package:material_ui/material_ui.dart';
import 'package:safelink/core/illustrations/illustration.dart';
import 'package:safelink/core/motion/appear.dart';
import 'package:safelink/core/theme/safelink_colors.dart';

/// Écran vide illustré (maquettes du 10/12/2026) : un dessin, une phrase
/// courte, une explication et, si utile, le geste suivant.
class EmptyState extends StatelessWidget {
  const new({
    required this.illustration,
    required this.title,
    required this.body,
    this.actionLabel,
    this.actionIcon,
    this.onAction,
    super.key,
  });

  final Illustrations illustration;
  final String title;
  final String body;
  final String? actionLabel;
  final IconData? actionIcon;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = SafeLinkColors.of(context);
    final label = actionLabel;
    final icon = actionIcon;
    return Appear(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Illustration(illustration, width: 180),
            const SizedBox(height: 14),
            Semantics(
              header: true,
              child: Text(
                title,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                  fontSize: 20,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              body,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyLarge?.copyWith(
                color: colors.textSecondary,
              ),
            ),
            if (label != null && onAction != null) ...[
              const SizedBox(height: 18),
              if (icon == null)
                FilledButton(
                  style: FilledButton.styleFrom(minimumSize: const Size(0, 52)),
                  onPressed: onAction,
                  child: Text(label),
                )
              else
                FilledButton.icon(
                  style: FilledButton.styleFrom(minimumSize: const Size(0, 52)),
                  icon: Icon(icon),
                  onPressed: onAction,
                  label: Text(label),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
