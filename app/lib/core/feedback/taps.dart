import 'package:flutter/services.dart';

// Vibrations légères de confirmation (choix du porteur du 10/12/2026) :
// copier, appui long, interrupteur. Android les coupe si l'utilisateur a
// désactivé le retour tactile.

/// Petite vibration : l'action a été prise en compte.
void confirmTap() => HapticFeedback.selectionClick().ignore();

/// Copie [text] dans le presse-papiers avec une petite vibration.
Future<void> copyWithTap(String text) async {
  confirmTap();
  await Clipboard.setData(ClipboardData(text: text));
}

/// [onChanged] précédé d'une petite vibration ; `null` reste `null`
/// (interrupteur désactivé).
ValueChanged<bool>? withTap(ValueChanged<bool>? onChanged) => onChanged == null
    ? null
    : (value) {
        confirmTap();
        onChanged(value);
      };
