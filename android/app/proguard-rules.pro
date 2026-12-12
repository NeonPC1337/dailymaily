# kotlinx.serialization
-keepattributes *Annotation*, InnerClasses
-dontnote kotlinx.serialization.**
-keep,includedescriptorclasses class at.dailymaily.app.data.**$$serializer { *; }
-keepclassmembers class at.dailymaily.app.data.** { *** Companion; }
-keepclasseswithmembers class at.dailymaily.app.data.** { kotlinx.serialization.KSerializer serializer(...); }
