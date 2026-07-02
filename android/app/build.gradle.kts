plugins {
    id("com.android.application")
    id("kotlin-android")
    id("dev.flutter.flutter-gradle-plugin")
}

// ✅------ خواندن فایل key.properties (بدون ارورهای kts) ------✅
val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(keystorePropertiesFile.inputStream())
}
val keystoreFilePath = keystoreProperties["storeFile"]?.let { prop -> rootProject.file(prop.toString()).absolutePath }
// ✅--------------------------------------------------------------✅

android {
    namespace = "com.esalatcar.app"
    compileSdk = 36 
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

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
            storeFile = keystoreFilePath?.let { path -> file(path) }
        }
    }
    // ✅-----------------------------------------✅

    buildTypes {
        release {
            // ✅------ استفاده از شناسه شما به جای debug ------✅
            signingConfig = signingConfigs.getByName("release")
            // ✅-----------------------------------------------✅
            
            isMinifyEnabled = true
            isShrinkResources = true
        }
    }
}

flutter {
    source = "../.."
}