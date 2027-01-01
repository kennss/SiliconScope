//
//  File:      build.gradle.kts
//  Created:   2027-01-01
//  Updated:   2027-01-02
//  Developer: Kennt Kim / Calida Lab
//  Overview:  The Android app: a view-only screen for the machines of a fleet, made to look and behave like the
//             iPhone app in ios/. Design: docs/android-viewer.md.
//  Notes:     targetSdk 37 is what makes the local network a permission the user is asked for
//             (ACCESS_LOCAL_NETWORK).
//             The release key lives outside the repository, in ~/.siliconscope-keys/. Without it the release build
//             is signed with this computer's debug key, which is good for one's own phone only;
//             scripts/build-android.sh makes the APK to publish and refuses any key but the real one.
//
import java.util.Properties

plugins {
    alias(libs.plugins.android.application)
    alias(libs.plugins.compose.compiler)
    alias(libs.plugins.serialization)
}

/** storeFile, storePassword, keyAlias and keyPassword of the release key; empty on a computer without it. */
val releaseKey = Properties().apply {
    val file = File(System.getProperty("user.home"), ".siliconscope-keys/android-release.properties")
    if (file.exists()) file.inputStream().use { load(it) }
}

android {
    namespace = "ai.calidalab.siliconscope"
    compileSdk { version = release(37) { minorApiLevel = 1 } }

    defaultConfig {
        applicationId = "ai.calidalab.siliconscope"
        minSdk = 24
        targetSdk = 37
        versionCode = 1
        versionName = "0.1.0"
    }
    signingConfigs {
        if (!releaseKey.isEmpty) create("release") {
            storeFile = File(releaseKey.getProperty("storeFile"))
            storePassword = releaseKey.getProperty("storePassword")
            keyAlias = releaseKey.getProperty("keyAlias")
            keyPassword = releaseKey.getProperty("keyPassword")
        }
    }
    buildTypes {
        release {
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"))
            signingConfig = signingConfigs.findByName("release") ?: signingConfigs.getByName("debug")
        }
    }
    buildFeatures { compose = true }
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    // The app's text is English only.
    androidResources { localeFilters += "en" }
}

dependencies {
    implementation(platform(libs.compose.bom))
    implementation(libs.compose.foundation)
    implementation(libs.compose.material3)
    implementation(libs.activity.compose)
    implementation(libs.serialization.json)
    implementation(libs.camera.camera2)
    implementation(libs.camera.lifecycle)
    implementation(libs.camera.compose)
    implementation(libs.zxing.core)
    testImplementation(libs.junit)
    testImplementation(libs.coroutines.test)
}
