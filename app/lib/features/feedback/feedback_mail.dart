import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safelink/core/widgets/top_toast.dart';
import 'package:safelink/features/results/share_card.dart';
import 'package:safelink/l10n/generated/app_localizations.dart';

// E-mails écrits à l'équipe (issues #76 et #77) : SafeLink prépare le
// message, le montre tel quel, puis ouvre l'appli d'e-mail ; c'est
// l'utilisateur qui l'envoie. Rien ne part sans lui.

/// Adresse e-mail de contact du projet, choisie par le porteur le
/// 02/12/2026 : « Ce résultat est faux ? » et « Signaler un problème ».
const contactAddress = 'contact@fasosoft.com';

/// Adresse e-mail de contact de SafeLink ; `null` : les boutons qui
/// écrivent un e-mail sont cachés (tests).
final contactAddressProvider = Provider<String?>((ref) => contactAddress);

/// Adresse `mailto:` d'un e-mail (espaces codés `%20`, pas `+`).
Uri feedbackMail({
  required String to,
  required String subject,
  required String body,
}) => Uri(
  scheme: 'mailto',
  path: to,
  query:
      'subject=${Uri.encodeComponent(subject)}'
      '&body=${Uri.encodeComponent(body)}',
);

/// Montre [body] sous [intro], puis, si l'utilisateur confirme, ouvre son
/// appli d'e-mail avec le message prêt pour [to].
Future<void> writeFeedbackMail(
  BuildContext context,
  WidgetRef ref, {
  required String to,
  required String title,
  required String intro,
  required String subject,
  required String body,
}) async {
  final l10n = AppLocalizations.of(context);
  final messenger = Toaster.of(context);
  final platform = ref.read(outgoingShareProvider);
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: SingleChildScrollView(child: Text('$intro\n\n$body')),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l10n.reportCancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(l10n.falseResultWrite),
        ),
      ],
    ),
  );
  if (confirmed != true) return;
  final mail = feedbackMail(to: to, subject: subject, body: body);
  if (!await platform.openMail(mail)) {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(l10n.mailFailed)));
  }
}
