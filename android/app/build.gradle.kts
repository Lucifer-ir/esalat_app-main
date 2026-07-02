plugins {
    id("com.android.application")
    id("kotlin-android")
    id("dev.flutter.flutter-gradle-plugin")
}

// ✅------ خواندن فایل key.properties ------✅
val keystoreProperties = java.util.Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(java.io.FileInputStream(keystorePropertiesFile))
}
val keystoreFilePath = keystoreProperties["storeFile"]?.let { rootProject.file(it as String).absolutePath }
// ✅-----------------------------------------✅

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

    // ✅------ تنظیمات امضای برنامه نویس (همون پروژه VOKABIT) ------✅
    signingConfigs {
        create("release") {
            keyAlias = keystoreProperties["keyAlias"] as String?
            keyPassword = keystoreProperties["keyPassword"] as String?
            storePassword = keystoreProperties["storePassword"] as String?
            storeFile = keystoreFilePath?.let { file(it) }
        }
    }
    // ✅--------------------------------------------------------------✅

    buildTypes {
        release {
            // ✅------ استفاده از شناسه شما به جای debug ------✅
            signingConfig = signingConfigs.getByName("release")
            // ✅-----------------------------------------------✅
            
            // این دو خط رو هم اضافه کردم تا مثل اون پروژه کدهای اضافه حذف بشن و حجم کمتر بشه
            isMinifyEnabled = true
            isShrinkResources = true
        }
    }
}

flutter {
    source = "../.."
}