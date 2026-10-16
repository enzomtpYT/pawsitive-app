## Flutter Local Notifications & Gson Rules
-keepattributes *Annotation*,Signature,InnerClasses,EnclosingMethod

# Gson specific rules
-keep class com.google.gson.** { *; }
-keep class com.google.gson.reflect.TypeToken { *; }
-keep class * extends com.google.gson.reflect.TypeToken
-keepclassmembers class * extends com.google.gson.reflect.TypeToken { *; }
-keep public class * implements java.lang.reflect.Type { *; }

# Keep flutter_local_notifications classes
-keep class com.dexterous.flutterlocalnotifications.** { *; }

# Prevent Gson from stripping fields
-keepclassmembers class * {
    @com.google.gson.annotations.SerializedName <fields>;
}
