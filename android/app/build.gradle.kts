import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
    id("com.google.gms.google-services")
}

val releaseKeyProperties = Properties()
val releaseKeyPropertiesFile = rootProject.file("key.properties")
if (releaseKeyPropertiesFile.exists()) {
    releaseKeyPropertiesFile.inputStream().use(releaseKeyProperties::load)
}

val requiredReleaseSigningProperties =
    listOf("keyAlias", "keyPassword", "storeFile", "storePassword")
val missingReleaseSigningProperties = requiredReleaseSigningProperties.filter {
    releaseKeyProperties.getProperty(it).isNullOrBlank()
}
val releaseStoreFile = releaseKeyProperties.getProperty("storeFile")
    ?.let { rootProject.file(it) }

// Outside-Play distribution uses a separate application ID in the same
// Firebase project. Default builds keep the original package name.
val outsideDistribution =
    (project.findProperty("outsideDistribution") as String?).toBoolean()

android {
    namespace = "com.example.nesba_ai"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    signingConfigs {
        create("release") {
            keyAlias = releaseKeyProperties.getProperty("keyAlias")
            keyPassword = releaseKeyProperties.getProperty("keyPassword")
            storeFile = releaseStoreFile
            storePassword = releaseKeyProperties.getProperty("storePassword")
        }
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.example.nesba_ai"
        if (outsideDistribution) {
            applicationIdSuffix = ".outside"
        }
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("release")
        }
    }
}

tasks.configureEach {
    if (name == "preReleaseBuild") {
        doFirst {
            if (missingReleaseSigningProperties.isNotEmpty() ||
                releaseStoreFile?.isFile != true
            ) {
                throw GradleException(
                    "Release signing is not configured. Add keyAlias, keyPassword, " +
                        "storeFile, and storePassword to android/key.properties, " +
                        "and ensure the keystore exists. Do not commit either file.",
                )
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
