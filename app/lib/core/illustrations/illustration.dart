import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

/// Illustrations de SafeLink (dessins vectoriels de
/// `assets/illustrations/`, faits pour le projet).
enum Illustrations {
  /// Téléphone protégé par un bouclier, lien et QR code : accueil.
  hero('hero', 320, 220),

  /// Téléphone et hameçon qui attrape une pièce : danger.
  danger('danger', 320, 220),

  /// Message et triangle orange : attention.
  warning('warning', 320, 220),

  /// Téléphone et loupe : incertain, illisible, limites.
  unknown('unknown', 320, 220),

  /// Téléphone et bouclier vert : rien d'évident.
  ok('ok', 320, 220),

  /// Téléphone et cadenas : confidentialité.
  privacy('privacy', 320, 220),

  /// Globe et bouclier : vérification en ligne.
  online('online', 320, 220),

  /// Mégaphone : arnaque du moment.
  alert('alert', 140, 140),

  /// Cadenas et code : codes secrets.
  code('code', 140, 140),

  /// Fausse appli masquée : applis hors Play Store.
  fakeApp('fakeapp', 140, 140),

  /// Téléphone et pièces : transferts d'argent.
  money('money', 140, 140),

  /// Mallette : faux emplois.
  job('job', 140, 140),

  /// Faux agent au casque : appels.
  agent('agent', 140, 140),

  /// Clavier : codes à composer.
  ussd('ussd', 140, 140),

  /// Maillons et hameçon : liens.
  link('link', 140, 140),

  /// QR code et loupe.
  qr('qr', 140, 140),

  /// Réveil : messages qui pressent.
  clock('clock', 140, 140),

  /// Bouée : déjà piégé.
  help('help', 140, 140),

  /// Cadeau : gains et loteries.
  gift('gift', 140, 140),

  /// Bouclier vert.
  safe('safe', 140, 140),

  /// Loupe sur une feuille vide : Historique vide.
  emptyHistory('empty_history', 180, 150),

  /// Cloche tranquille : aucune alerte.
  emptyAlerts('empty_alerts', 180, 150);

  new(this.file, this.width, this.height);

  /// Nom du fichier, sans extension.
  final String file;

  /// Taille d'origine.
  final double width;
  final double height;

  /// Chemin de l'image.
  String get asset => 'assets/illustrations/$file.svg';
}

/// Une illustration, décorative pour TalkBack : le texte à côté dit tout.
class Illustration extends StatelessWidget {
  const new(this.illustration, {this.width, this.height, super.key});

  final Illustrations illustration;

  /// Largeur voulue ; la hauteur suit les proportions.
  final double? width;

  /// Hauteur voulue, si [width] n'est pas donnée.
  final double? height;

  @override
  Widget build(BuildContext context) {
    final ratio = illustration.height / illustration.width;
    final w = width ?? (height == null ? illustration.width : height! / ratio);
    return ExcludeSemantics(
      child: SizedBox(
        width: w,
        height: w * ratio,
        child: SvgPicture.asset(
          illustration.asset,
          width: w,
          height: w * ratio,
        ),
      ),
    );
  }
}
