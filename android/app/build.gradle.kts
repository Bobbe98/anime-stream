plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.bobbe98.aniwave"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.bobbe98.aniwave"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        // Numero crescente a ogni compilazione su GitHub, così Android
        // accetta il nuovo APK come aggiornamento senza disinstallare.
        versionCode = System.getenv("GITHUB_RUN_NUMBER")?.toIntOrNull()
            ?: flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        create("release") {
            // Chiave di firma fissa (incorporata in base64): ogni APK ha la
            // stessa firma, quindi si installa sopra il precedente senza
            // dover disinstallare l'app. È una chiave personale per
            // installazioni dirette, non per la pubblicazione su store.
            val keystoreFile = layout.buildDirectory.file("aniwave-release.jks").get().asFile
            keystoreFile.parentFile.mkdirs()
            keystoreFile.writeBytes(
                java.util.Base64.getDecoder().decode(
                    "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"
                )
            )
            storeFile = keystoreFile
            storePassword = "aniwave-release"
            keyAlias = "aniwave"
            keyPassword = "aniwave-release"
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("release")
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
