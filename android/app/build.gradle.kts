plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// بارگذاری فایل key.properties برای اطلاعات امضا
def keystoreProperties = new Properties()
def keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(new FileInputStream(keystorePropertiesFile))
}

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

    signingConfigs {
        create("release") {
            // اگر key.properties وجود داشت، از اون استفاده کن
            if (keystorePropertiesFile.exists()) {
                keyAlias = keystoreProperties["keyAlias"] as String
                keyPassword = keystoreProperties["keyPassword"] as String
                storeFile = keystoreProperties["storeFile"] ? file(keystoreProperties["storeFile"] as String) : null
                storePassword = keystoreProperties["storePassword"] as String
            } else {
                // برای حالت توسعه، از دیباگ استفاده کن
                // توجه: این فقط برای تست محلی هست
                keyAlias = "androiddebugkey"
                keyPassword = "android"
                storeFile = file("../debug.keystore")
                storePassword = "android"
            }
        }
    }

    buildTypes {
        release {
            // استفاده از تنظیمات Release برای امضا
            signingConfig = signingConfigs.getByName("release")
            
            // فعال‌سازی بهینه‌سازی‌ها
            minifyEnabled = true
            shrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro"
            )
        }
        debug {
            signingConfig = signingConfigs.getByName("debug")
        }
    }
}

flutter {
    source = "../.."
}