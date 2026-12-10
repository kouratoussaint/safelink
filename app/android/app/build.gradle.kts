plugins {
    id("com.android.application")
    // Le plugin Flutter doit être appliqué après les plugins Android et Kotlin.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    // Identifiant définitif de l'application (décision du 26/11/2026, nom
    // de domaine inversé de FasoSoft) : ne jamais le modifier après la
    // première publication, sinon les mises à jour deviennent impossibles.
    namespace = "com.fasosoft.safelink"

    // Versions explicites plutôt que les valeurs par défaut de Flutter, pour
    // qu'une mise à jour du SDK ne les change pas à notre insu.
    // targetSdk 36 : exigence Google Play depuis le 31 août 2026.
    compileSdk = 36
    ndkVersion = flutter.ndkVersion

    // Bibliothèques natives compressées dans l'APK (décision du porteur du
    // 01/12/2026) : le fichier à télécharger est environ deux fois plus
    // léger (Tesseract, zxing-cpp, Flutter), au prix d'une copie extraite
    // à l'installation, donc de plus de place une fois installé. Le
    // contrôle des 16 Ko porte alors sur les segments ELF seulement.
    packaging {
        jniLibs {
            useLegacyPackaging = true
        }
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    // « SafeLink Dév » (10/12/2026) : les APK de développement (dev-apk.yml,
    // SAFELINK_APP_VARIANT=dev) ont leur propre identifiant, pour
    // s'installer à côté de la version du Play Store (signée par Google, que
    // la clé safelink-dev ne peut pas remplacer). Nom, couleur de l'icône et
    // appli Firebase à part : src/dev/res. Le Play Store et release.yml
    // gardent com.fasosoft.safelink.
    val devApp = System.getenv("SAFELINK_APP_VARIANT") == "dev" &&
        System.getenv("SAFELINK_STORE") != "play"

    defaultConfig {
        applicationId = if (devApp) "com.fasosoft.safelink.dev" else "com.fasosoft.safelink"
        manifestPlaceholders["appLabel"] = if (devApp) "SafeLink Dév" else "SafeLink"
        minSdk = 24
        targetSdk = 36
        // Repris de pubspec.yaml. Pour les APK par architecture, Flutter
        // ajoute automatiquement 1000 × l'identifiant de l'ABI.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        // Signature de développement stable : les APK publiés par
        // dev-apk.yml sont tous signés avec la même clé, pour qu'une mise à
        // jour s'installe par-dessus la précédente. La clé vient des secrets
        // GitHub, via ces variables d'environnement ; sans elles (build
        // local, CI des pull requests), Android utilise la clé de débogage
        // de la machine. Ce n'est pas la clé de distribution (lot D).
        getByName("debug") {
            val devKeystore = System.getenv("SAFELINK_DEV_KEYSTORE")
            if (!devKeystore.isNullOrEmpty()) {
                storeFile = file(devKeystore)
                storeType = "PKCS12"
                storePassword = System.getenv("SAFELINK_DEV_KEYSTORE_PASSWORD")
                keyAlias = "safelink-dev"
                keyPassword = System.getenv("SAFELINK_DEV_KEYSTORE_PASSWORD")
            }
        }
        // Signature de distribution : seulement dans release.yml, depuis les
        // secrets de l'environnement protégé « release » (clé créée et
        // gardée par le mainteneur, docs/RELEASE.md). Format PKCS12 : le mot
        // de passe de la clé est celui du fichier.
        create("distribution") {
            val keystore = System.getenv("SAFELINK_RELEASE_KEYSTORE")
            if (!keystore.isNullOrEmpty()) {
                storeFile = file(keystore)
                storeType = "PKCS12"
                storePassword = System.getenv("SAFELINK_RELEASE_KEYSTORE_PASSWORD")
                keyAlias = System.getenv("SAFELINK_RELEASE_KEY_ALIAS")
                keyPassword = System.getenv("SAFELINK_RELEASE_KEYSTORE_PASSWORD")
            }
        }
    }

    // Version du Play Store (ADR 0025) : SAFELINK_STORE=play, avec
    // --dart-define=SAFELINK_CHANNEL=play. Le manifeste src/play retire la
    // permission d'installer : Google Play interdit à une appli de se mettre
    // à jour elle-même. Les APK de développement (GitHub) la gardent.
    if (System.getenv("SAFELINK_STORE") == "play") {
        sourceSets.getByName("release").manifest.srcFile("src/play/AndroidManifest.xml")
    }
    if (devApp) {
        sourceSets.getByName("release").res.srcDir("src/dev/res")
    }

    buildTypes {
        release {
            // Tesseract4Android n'embarque pas de règles R8 : ses classes
            // appelées par le code natif doivent garder leur nom.
            proguardFiles("proguard-rules.pro")
            // Versions publiques (release.yml) : clé de distribution. Partout
            // ailleurs (contrôles, pré-versions de développement, builds
            // locaux) : clé de développement, ou clé de débogage de la
            // machine sans les secrets ; ces APK ne sont jamais des versions
            // publiques.
            val distribution =
                !System.getenv("SAFELINK_RELEASE_KEYSTORE").isNullOrEmpty()
            signingConfig =
                signingConfigs.getByName(if (distribution) "distribution" else "debug")
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}

dependencies {
    // Tesseract 5 et Leptonica (Apache-2.0, BSD), modèle français embarqué
    // dans src/main/assets/tessdata : lecture des captures sur le téléphone.
    implementation("cz.adaptech.tesseract4android:tesseract4android:4.9.0")
    // FileProvider : image du résultat partagée par l'utilisateur (issue #75).
    implementation("androidx.core:core:1.18.0")
    // Notifications des arnaques du moment (issue #79) : vérification
    // quotidienne en arrière-plan, et signature Ed25519 vérifiée avec Tink,
    // déjà présent (même version que flutter_secure_storage).
    implementation("androidx.work:work-runtime:2.10.1")
    implementation("com.google.crypto.tink:tink-android:1.23.0")
}
