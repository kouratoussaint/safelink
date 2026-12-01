import 'package:safelink/features/apk/apk_check.dart';

/// Android simulé pour les fichiers APK : jamais de vrai sélecteur ni de
/// vraie lecture dans les tests.
class FakeApkPlatform implements ApkPlatform {
  new({this.picked, Map<String, ApkInspection>? files, this.failure})
    : files = files ?? {};

  /// Adresse que rend le sélecteur ; `null` : l'utilisateur n'a rien choisi.
  String? picked;

  /// Description rendue pour chaque adresse ; illisible par défaut.
  final Map<String, ApkInspection> files;

  /// Erreur levée par la lecture, une seule fois.
  Exception? failure;

  /// Ouvertures du sélecteur.
  int picks = 0;

  /// Adresses lues, dans l'ordre.
  final inspected = <String>[];

  @override
  Future<String?> pick() async {
    picks++;
    return picked;
  }

  @override
  Future<ApkInspection> inspect(String uri) async {
    inspected.add(uri);
    if (failure case final error?) {
      failure = null;
      throw error;
    }
    return files[uri] ?? const ApkUnreadable();
  }
}
