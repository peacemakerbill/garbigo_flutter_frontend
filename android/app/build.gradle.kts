import java.util.Base64

// Values passed with --dart-define arrive here as a comma separated list of base64 strings.
val dartDefines: Map<String, String> = run {
    val out = mutableMapOf<String, String>()
    if (project.hasProperty("dart-defines")) {
        (project.property("dart-defines") as String).split(",").forEach { entry ->
            val decoded = String(Base64.getDecoder().decode(entry), Charsets.UTF_8)
            val parts = decoded.split("=", limit = 2)
            if (parts.size == 2) out[parts[0]] = parts[1]
        }
    }
    out
}

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.garbigo.frontend.garbigo_frontend"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_11.toString()
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.garbigo.frontend.garbigo_frontend"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        manifestPlaceholders["MAPS_API_KEY"] = dartDefines["GOOGLE_MAPS_ANDROID_KEY"] ?: ""
    }

    buildTypes {
        release {
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = signingConfigs.getByName("debug")
        }
    }
}

flutter {
    source = "../.."
}
