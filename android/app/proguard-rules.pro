# OwO Boss Generator release shrinker rules
# The app uses only Latin OCR, but google_mlkit_text_recognition references optional
# Chinese/Japanese/Korean/Devanagari recognizer classes. They are not needed here.
-dontwarn com.google.mlkit.vision.text.chinese.**
-dontwarn com.google.mlkit.vision.text.devanagari.**
-dontwarn com.google.mlkit.vision.text.japanese.**
-dontwarn com.google.mlkit.vision.text.korean.**
-keep class com.google.mlkit.vision.text.** { *; }
