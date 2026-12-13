# VaultPass R8 / ProGuard keep rules

# App classes referenced by AndroidManifest, AutofillService, and MethodChannels
-keep class com.vaultpass.app.** { *; }

# Flutter embedding & plugins
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.embedding.** { *; }
-dontwarn io.flutter.embedding.**

# AndroidX Biometric & Autofill
-keep class androidx.biometric.** { *; }
-keep class androidx.autofill.** { *; }

# flutter_secure_storage & Tink
-keep class com.it_nomads.fluttersecurestorage.** { *; }
-keep class com.google.crypto.tink.** { *; }
-dontwarn com.google.crypto.tink.**

# jni / sqlite3 native bindings
-keep class com.github.dart_lang.jni.** { *; }
-keep class com.simonbinder.sqlite3.** { *; }

# Standard JNI entrypoints
-keepclasseswithmembernames,includedescriptorclasses class * {
    native <methods>;
}
