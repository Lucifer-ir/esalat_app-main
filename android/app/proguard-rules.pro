-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.**  { *; }
-keep class io.flutter.util.**  { *; }
-keep class io.flutter.view.**  { *; }
-keep class io.flutter.**  { *; }
-keep class io.flutter.plugins.**  { *; }

-keep class com.ryanheise.audioservice.** { *; }
-dontwarn com.ryanheise.audioservice.**

-keep class com.vokabit.app.** { *; }

-dontwarn java.**
-dontwarn javax.**
-dontwarn org.jetbrains.**
-dontwarn android.**
-dontnote **

-dontwarn com.google.android.play.core.**
-keep class com.google.android.play.core.** { *; }

-keep class com.android.vending.billing.** { *; }
-keep class ir.mservices.market.** { *; }

-keep class ir.myket.billingclient.** { *; }
-keep class com.google.android.gms.** { *; }
-keep class com.google.android.material.** { *; }

-dontwarn com.google.android.gms.ads.identifier.**
-dontwarn com.google.android.gms.common.**
-dontwarn com.google.android.material.**