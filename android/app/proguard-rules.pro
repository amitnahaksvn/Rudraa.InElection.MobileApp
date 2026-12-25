# Keep Flutter wrapper & custom native ad factories invoked via MethodChannel / AdMob
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }
-keep class com.civix.app.** { *; }

# Keep Google Mobile Ads & Play In-App Update classes
-keep class com.google.android.gms.ads.** { *; }
-keep class com.google.android.play.core.** { *; }

# Keep Firebase Messaging & Analytics models
-keep class com.google.firebase.** { *; }
-keepattributes Signature,InnerClasses,EnclosingMethod,*Annotation*

# Keep flutter_local_notifications scheduled/notification payload classes (Gson)
-keep class com.dexterous.** { *; }
-keep class com.google.gson.** { *; }
-keep class * implements com.google.gson.TypeAdapterFactory
-keep class * implements com.google.gson.JsonSerializer
-keep class * implements com.google.gson.JsonDeserializer

# Don't fail on optional transitive annotations
-dontwarn javax.annotation.**
-dontwarn org.codehaus.mojo.animal_sniffer.**
