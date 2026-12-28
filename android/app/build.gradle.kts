import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val previewBuild = providers.environmentVariable("NEARHER_PREVIEW_BUILD").orNull == "1"
val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (providers.environmentVariable("NEARHER_RELEASE_CHECK").orNull == "1") {
    check(!previewBuild && keystorePropertiesFile.isFile) {
        "NearHer production signing unavailable. No debug fallback for verified releases."
    }
}
if (!previewBuild && keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

android {
    namespace = "dev.nearher.app"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion
    if (previewBuild) {
        sourceSets.getByName("main").res.srcDir("src/preview/res")
        sourceSets.getByName("release").manifest.srcFile("src/preview/AndroidManifest.xml")
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = if (previewBuild) "dev.nearher.preview" else "dev.nearher.app"
        manifestPlaceholders["nearherLabel"] = if (previewBuild) "NearHer Preview" else "NearHer"
        manifestPlaceholders["nearherIcon"] = if (previewBuild) "@mipmap/nearher_pair" else "@drawable/nearher_mark"
        manifestPlaceholders["nearherRoundIcon"] = if (previewBuild) "@mipmap/nearher_pair_round" else "@drawable/nearher_mark"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. With --split-per-abi Flutter adds
        // 2000 for arm64-v8a and 1000 for armeabi-v7a.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        create("release") {
            if (!previewBuild && keystorePropertiesFile.exists()) {
                keyAlias = keystoreProperties.getProperty("keyAlias")
                keyPassword = keystoreProperties.getProperty("keyPassword")
                storeFile = rootProject.file(keystoreProperties.getProperty("storeFile"))
                storePassword = keystoreProperties.getProperty("storePassword")
            }
        }
    }

    buildTypes {
        release {
            // Local builds are signed with android/key.properties (not committed).
            // Without it (forks, CI without secrets) the debug key is used.
            signingConfig = if (!previewBuild && keystorePropertiesFile.exists()) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
            }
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
    implementation("androidx.core:core-ktx:1.13.1")
}
