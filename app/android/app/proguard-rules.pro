# Tesseract4Android (issue #74) : le code natif de Tesseract et de Leptonica
# lit et appelle ces classes par leur nom (champs mNativeData, mNativePix…).
-keep class com.googlecode.tesseract.android.** { *; }
-keep class com.googlecode.leptonica.android.** { *; }
