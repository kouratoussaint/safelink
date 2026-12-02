# Tesseract4Android (issue #74) : le code natif de Tesseract et de Leptonica
# lit et appelle ces classes par leur nom (champs mNativeData, mNativePix…).
-keep class com.googlecode.tesseract.android.** { *; }
-keep class com.googlecode.leptonica.android.** { *; }

# WorkManager (notifications des arnaques du moment, issue #79) : sa base
# Room est créée par réflexion (constructeur sans argument), que R8 retirait
# (« NoSuchMethodException: WorkDatabase_Impl.<init> » au lancement).
-keep class * extends androidx.room.RoomDatabase { <init>(); }
-keep class androidx.work.impl.WorkDatabase_Impl { <init>(); }
