plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.example.receipt_keeper"

    compileSdk = 35              // ✅ Güncel SDK
    ndkVersion = "27.0.12077973" // ✅ Uyumlu NDK

    defaultConfig {
        applicationId = "com.example.receipt_keeper"
        minSdk = flutter.minSdkVersion
        targetSdk = 35           // ✅ Güncel target
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17   // ✅ Modern Java
        targetCompatibility = JavaVersion.VERSION_17
        isCoreLibraryDesugaringEnabled = true          // ✅ Desugaring açık
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()  // ✅ Kotlin JVM hedefi eşleşiyor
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

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}
