//
//  File:      build.gradle.kts
//  Created:   2027-01-01
//  Updated:   2027-01-01
//  Developer: Kennt Kim / Calida Lab
//  Overview:  Plugins shared by the Android build.
//  Notes:     The Android plugin compiles Kotlin itself. The classpath entry picks the compiler version, which has
//             to be the one the Compose and serialization plugins are made for.
//
buildscript {
    dependencies { classpath(libs.kotlin.gradle) }
}

plugins {
    alias(libs.plugins.android.application) apply false
    alias(libs.plugins.compose.compiler) apply false
    alias(libs.plugins.serialization) apply false
}
