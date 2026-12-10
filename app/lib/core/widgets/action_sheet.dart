import 'package:material_ui/material_ui.dart';
import 'package:safelink/core/feedback/taps.dart';
import 'package:safelink/core/theme/lumiere_tokens.dart';

// Appui long (maquette « Retours du 09/12 », validée le 09/12/2026) : la
// même feuille partout, avec l'élément en tête puis ses actions.

/// Une action de la feuille d'appui long.
final class SheetAction {
  const new({
    required this.icon,
    required this.label,
    required this.onSelected,
    this.destructive = false,
  });

  final IconData icon;
  final String label;

  /// Appelée une fois la feuille fermée.
  final VoidCallback onSelected;

  /// En rouge (Supprimer…).
  final bool destructive;
}

/// Ouvre la feuille d'actions de [title] (appui long).
Future<void> showActionSheet(
  BuildContext context, {
  required String title,
  required List<SheetAction> actions,
  String? subtitle,
}) async {
  // Appui long : petite vibration à l'ouverture de la feuille.
  confirmTap();
  final chosen = await showModalBottomSheet<SheetAction>(
    context: context,
    showDragHandle: true,
    builder: (context) {
      final theme = Theme.of(context);
      final t = LumiereTokens.of(context);
      return SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: MergeSemantics(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (subtitle != null && subtitle.isNotEmpty)
                        Text(
                          subtitle,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const Divider(height: 1),
              for (final action in actions)
                ListTile(
                  leading: Icon(
                    action.icon,
                    color: action.destructive ? t.danger : null,
                  ),
                  title: Text(
                    action.label,
                    style: action.destructive
                        ? TextStyle(color: t.danger)
                        : null,
                  ),
                  onTap: () => Navigator.pop(context, action),
                ),
            ],
          ),
        ),
      );
    },
  );
  chosen?.onSelected();
}
