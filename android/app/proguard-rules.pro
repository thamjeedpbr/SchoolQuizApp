# Razorpay checkout (razorpay_flutter). R8 runs on release builds
# (isMinifyEnabled), and without these rules it strips the classes and
# callbacks Razorpay reaches by reflection, so checkout crashes only in
# the store build. Rules from Razorpay's Android integration guide.
-keepattributes *Annotation*
-dontwarn com.razorpay.**
-keep class com.razorpay.** { *; }
-optimizations !method/inlining/
-keepclasseswithmembers class * {
    public void onPayment*(...);
}
