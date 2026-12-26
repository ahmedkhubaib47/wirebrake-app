import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Release signing. Play Store builds need your own upload key: create
// android/key.properties (never commit it; it is gitignored) with
//   storeFile=/absolute/path/to/upload-keystore.jks
//   storePassword=...
//   keyAlias=upload
//   keyPassword=...
// In CI, write the file from repository secrets before building.
// Without the file, release builds fall back to the debug key so local
// `flutter run --release` still works, and Gradle prints a warning.
val keystorePropertiesFile = rootProject.file("key.properties")
val keystoreProperties = Properties().apply {
    if (keystorePropertiesFile.exists()) {
        FileInputStream(keystorePropertiesFile).use { load(it) }
    }
}
val hasReleaseKey = keystorePropertiesFile.exists()

android {
    namespace = "com.wirebrake.app"
    compileSdk = 36
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    defaultConfig {
        applicationId = "com.wirebrake.app"
        minSdk = 24
        targetSdk = 36
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        // A test copy next to an installed app, with its own data. For a
        // phone where the update is refused because the signing key differs.
        if (System.getenv("WIREBRAKE_TEST_COPY") == "1") applicationIdSuffix = ".test"

        // Optional instant family alerts. These four values identify a
        // Firebase project and are not secrets. Without them the app
        // checks for alerts every 15 minutes instead. See
        // docs/family-alerts.md.
        val firebase = mapOf(
            "google_app_id" to "WIREBRAKE_FIREBASE_APP_ID",
            "gcm_defaultSenderId" to "WIREBRAKE_FIREBASE_SENDER_ID",
            "google_api_key" to "WIREBRAKE_FIREBASE_API_KEY",
            "project_id" to "WIREBRAKE_FIREBASE_PROJECT_ID",
        ).mapValues { System.getenv(it.value).orEmpty().trim() }
        if (firebase.values.all { it.isNotEmpty() }) {
            firebase.forEach { (name, value) -> resValue("string", name, value) }
        }
    }

    signingConfigs {
        if (hasReleaseKey) {
            create("release") {
                storeFile = keystoreProperties.getProperty("storeFile")?.let { file(it) }
                storePassword = keystoreProperties.getProperty("storePassword")
                keyAlias = keystoreProperties.getProperty("keyAlias")
                keyPassword = keystoreProperties.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = if (hasReleaseKey) {
                signingConfigs.getByName("release")
            } else {
                logger.warn(
                    "WireBrake: android/key.properties not found; the " +
                        "release build is signed with the DEBUG key and " +
                        "cannot be uploaded to Google Play."
                )
                signingConfigs.getByName("debug")
            }
        }
    }
}

dependencies {
    // On-device QR scanner and text reader, delivered by Google Play
    // services. Used only in ImageTools.kt.
    implementation("com.google.android.gms:play-services-code-scanner:16.1.0")
    implementation("com.google.android.gms:play-services-mlkit-text-recognition:19.0.1")
    // Wakes the phone for a family alert. Used only in FamilyPush.kt.
    implementation("com.google.firebase:firebase-messaging:25.0.2")
}

flutter {
    source = "../.."
}
