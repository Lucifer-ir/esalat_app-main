# Flutter specific
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.**  { *; }
-keep class io.flutter.util.**  { *; }
-keep class io.flutter.view.**  { *; }
-keep class io.flutter.**  { *; }
-keep class io.flutter.plugins.**  { *; }

# Play Core - برای رفع خطا
-keep class com.google.android.play.core.** { *; }
-keep class com.google.android.play.core.splitcompat.** { *; }
-keep class com.google.android.play.core.splitinstall.** { *; }
-keep class com.google.android.play.core.tasks.** { *; }
-dontwarn com.google.android.play.core.**

# Keep our app
-keep class com.vokabit.app.** { *; }

# AndroidX
-keep class androidx.exifinterface.** { *; }
-keep class androidx.core.** { *; }
-keep class androidx.media.** { *; }

# Keep generated classes
-keep class **.R { *; }
-keep class **.R$* { *; }
-keep class **.Manifest { *; }
-keep class **.Manifest$* { *; }