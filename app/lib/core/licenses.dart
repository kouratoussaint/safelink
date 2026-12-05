import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Composants embarqués hors packages Dart, avec le fichier de leur licence.
const embeddedLicenseAssets = [
  ('Plus Jakarta Sans', 'assets/fonts/OFL-PlusJakartaSans.txt'),
  ('Phosphor Icons', 'assets/licenses/phosphor-mit.txt'),
  ('Public Suffix List', 'assets/licenses/public_suffix_list.txt'),
  ('Unicode', 'assets/licenses/unicode.txt'),
  // Code natif du lecteur de QR code (flutter_zxing), compilé dans l'APK.
  ('zxing-cpp', 'assets/licenses/zxing-cpp.txt'),
  ('Zint (zxing-cpp)', 'assets/licenses/zint.txt'),
  ('stb_image (flutter_zxing)', 'assets/licenses/stb_image.txt'),
  // Lecture du texte des captures d'écran (issue #74), code natif et
  // modèle français compilés ou embarqués dans l'APK.
  ('Tesseract OCR', 'assets/licenses/apache-2.0.txt'),
  ('Tesseract4Android', 'assets/licenses/apache-2.0.txt'),
  (
    'Modèle français tessdata_fast (Tesseract)',
    'assets/licenses/apache-2.0.txt',
  ),
  ('Leptonica (Tesseract)', 'assets/licenses/leptonica.txt'),
  ('libjpeg (Independent JPEG Group)', 'assets/licenses/ijg-libjpeg.txt'),
  ('libpng', 'assets/licenses/libpng.txt'),
  // Phrases françaises de « Écouter », voix Piper « siwis ».
  ('Voix française « siwis » (Piper)', 'assets/licenses/voix-siwis.txt'),
];

/// Ajoute les licences des polices et des données embarquées à la page
/// « Licences des composants », à côté de celles que Flutter collecte pour
/// les packages.
void registerAssetLicenses() {
  LicenseRegistry.addLicense(() async* {
    for (final (component, asset) in embeddedLicenseAssets) {
      final text = await rootBundle.loadString(asset);
      yield LicenseEntryWithLineBreaks([component], text);
    }
  });
}
