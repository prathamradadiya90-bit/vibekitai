import java.util.Properties
import java.io.FileInputStream

plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
    id("dev.flutter.flutter-gradle-plugin")
}

val keystorePropertiesFile = rootProject.file("key.properties")
val keystoreProperties = Properties()
if (keystorePropertiesFile.exists()) {
    FileInputStream(keystorePropertiesFile).use { stream ->
        keystoreProperties.load(stream)
    }
}

android {
    namespace = "com.vibekit.vibekit_ai"
    compileSdk = 36
    ndkVersion = "28.2.13676358"

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.vibekit.vibekit_ai"
        minSdk = 24
        targetSdk = 36
        versionCode = flutter.versionCode
        versionName = flutter.versionName

        // MobileAdsInitProvider runs before Flutter can report an invalid ID.
        val configuredAppId = keystoreProperties.getProperty("admobAppId")?.trim()
        val isReleaseTask = gradle.startParameter.taskNames.any {
            it.contains("Release", ignoreCase = true) || it.contains("bundle", ignoreCase = true)
        }
        val testAdMobAppId = "ca-app-pub-3940256099942544~3347511713"
        if (isReleaseTask && (configuredAppId.isNullOrEmpty() || configuredAppId == testAdMobAppId)) {
            throw GradleException(
                "Release builds require a live non-test admobAppId in android/key.properties."
            )
        }
        val appId = configuredAppId ?: testAdMobAppId
        require(Regex("ca-app-pub-[0-9]{16}~[0-9]{10}").matches(appId)) {
            "Invalid admobAppId in android/key.properties. Use the Android app ID containing ~."
        }
        manifestPlaceholders["admobAppId"] = appId
    }

    signingConfigs {
        create("release") {
            val storeFilePath = keystoreProperties.getProperty("storeFile")
            if (storeFilePath != null) {
                val candApp = file(storeFilePath)
                val candRoot = rootProject.file(storeFilePath)
                storeFile = if (candApp.exists()) candApp else candRoot
                storePassword = keystoreProperties.getProperty("storePassword")
                keyAlias = keystoreProperties.getProperty("keyAlias")
                keyPassword = keystoreProperties.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            val isReleaseRequested = gradle.startParameter.taskNames.any {
                it.contains("Release", ignoreCase = true)
            }
            signingConfig = if (keystorePropertiesFile.exists()) {
                signingConfigs.getByName("release")
            } else if (isReleaseRequested) {
                throw GradleException("Missing app/android/key.properties for release signing.")
            } else {
                signingConfigs.getByName("debug")
            }
            isMinifyEnabled = true
            isShrinkResources = true
            ndk {
                debugSymbolLevel = "SYMBOL_TABLE"
            }
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro"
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

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}
