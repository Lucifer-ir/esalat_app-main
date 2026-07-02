import java.util.Properties
import java.io.FileInputStream

plugins {
    id("com.android.application")
    id("kotlin-android")
    id("dev.flutter.flutter-gradle-plugin")
}

// ✅------ خواندن ایمن فایل key.properties ------✅
val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

val keystoreFilePath: String? = if (keystoreProperties.containsKey("storeFile")) {
    rootProject.file(keystoreProperties["storeFile"].toString()).absolutePath
} else {
    null
}
// ✅---------------------------------------------✅

android {
    namespace = "com.esalatcar.app"
    compileSdk = 36 
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    // ✅------ رفع خطای deprecation مربوط به jvmTarget ------✅
    kotlin {
        compilerOptions {
            jvmTarget.set(org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17)
        }
    }
    // ✅--------------------------------------------------------✅

    defaultConfig {
        applicationId = "com.esalatcar.app"
        minSdk = 24 
        targetSdk = 36 
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    // ✅------ تنظیمات امضای برنامه نویس ------✅
    signingConfigs {
        create("release") {
            keyAlias = keystoreProperties["keyAlias"].toString()
            keyPassword = keystoreProperties["keyPassword"].toString()
            storePassword = keystoreProperties["storePassword"].toString()
            storeFile = if (keystoreFilePath != null) file(keystoreFilePath) else null
        }
    }
    // ✅-----------------------------------------✅

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("release")
            
            isMinifyEnabled = true
            isShrinkResources = true
        }
    }
}

flutter {
    source = "../.."
}