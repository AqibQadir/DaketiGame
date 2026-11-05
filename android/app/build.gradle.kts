import java.util.Properties

plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val releaseKeyFile = rootProject.file("key.properties")
val releaseKeys = Properties()
if (releaseKeyFile.exists()) {
    releaseKeyFile.inputStream().use { releaseKeys.load(it) }
    listOf("storeFile", "storePassword", "keyAlias", "keyPassword").forEach { name ->
        require(!releaseKeys.getProperty(name).isNullOrBlank()) {
            "Missing $name in android/key.properties"
        }
    }
}

android {
    namespace = "com.example.daketi_phase1_modular"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    buildFeatures {
        resValues = true
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.example.daketi_phase1_modular"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        resValue("string", "facebook_app_id", providers.gradleProperty("DAKETI_FACEBOOK_APP_ID").getOrElse("0"))
        resValue("string", "facebook_client_token", providers.gradleProperty("DAKETI_FACEBOOK_CLIENT_TOKEN").getOrElse("not-configured"))
        resValue("string", "fb_login_protocol_scheme", "fb" + providers.gradleProperty("DAKETI_FACEBOOK_APP_ID").getOrElse("0"))
    }

    signingConfigs {
        if (releaseKeyFile.exists()) {
            create("production") {
                storeFile = rootProject.file(releaseKeys.getProperty("storeFile"))
                storePassword = releaseKeys.getProperty("storePassword")
                keyAlias = releaseKeys.getProperty("keyAlias")
                keyPassword = releaseKeys.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            // Local QA can still build without private distribution credentials.
            // Only the production configuration is suitable for store submission.
            signingConfig = signingConfigs.getByName(
                if (releaseKeyFile.exists()) "production" else "debug"
            )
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
