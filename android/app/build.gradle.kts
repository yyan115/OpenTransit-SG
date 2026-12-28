plugins {
    id("com.android.application")
    id("dev.flutter.flutter-gradle-plugin")
}

// The release key stays outside the repository. Without it a build is signed with the debug key.
val keystore = providers.environmentVariable("OPENTRANSIT_KEYSTORE").orNull
val keystorePassword = providers.environmentVariable("OPENTRANSIT_KEYSTORE_PASSWORD").orNull

android {
    namespace = "io.github.yyan115.opentransitsg"
    compileSdk {
        version = release(37) { minorApiLevel = 2 }
    }
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_21
        targetCompatibility = JavaVersion.VERSION_21
    }

    defaultConfig {
        applicationId = "io.github.yyan115.opentransitsg"
        minSdk = 29
        targetSdk = 37
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    // The dependency list that Google Play reads is encrypted and not needed.
    dependenciesInfo {
        includeInApk = false
        includeInBundle = false
    }

    signingConfigs {
        if (keystore != null && keystorePassword != null) {
            create("release") {
                storeFile = file(keystore)
                storePassword = keystorePassword
                keyAlias = "opentransit"
                keyPassword = keystorePassword
            }
        }
    }

    buildTypes {
        release {
            signingConfig =
                signingConfigs.findByName("release") ?: signingConfigs.getByName("debug")
        }
    }

    lint {
        warningsAsErrors = true
        abortOnError = true
        checkDependencies = false
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_21
        allWarningsAsErrors = true
    }
}

flutter {
    source = "../.."
}
