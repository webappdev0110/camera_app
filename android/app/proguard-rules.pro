# Stripe SDK ProGuard Rules
# Keep Stripe classes from being removed by R8

# Keep all Stripe classes
-keep class com.stripe.** { *; }
-keep class com.reactnativestripesdk.** { *; }

# Suppress warnings for missing push provisioning classes
# These classes are optional and not needed for basic payment functionality
-dontwarn com.stripe.android.pushProvisioning.EphemeralKeyUpdateListener
-dontwarn com.stripe.android.pushProvisioning.PushProvisioningActivity$g
-dontwarn com.stripe.android.pushProvisioning.PushProvisioningActivityStarter$Args
-dontwarn com.stripe.android.pushProvisioning.PushProvisioningActivityStarter$Error
-dontwarn com.stripe.android.pushProvisioning.PushProvisioningActivityStarter
-dontwarn com.stripe.android.pushProvisioning.PushProvisioningEphemeralKeyProvider

# Keep push provisioning classes if they exist
-keep class com.stripe.android.pushProvisioning.** { *; }

# Keep Stripe payment sheet classes
-keep class com.stripe.android.paymentsheet.** { *; }

# Keep Stripe payment methods
-keep class com.stripe.android.model.** { *; }

# Keep native methods
-keepclasseswithmembernames class * {
    native <methods>;
}

# Keep Parcelable implementations
-keep class * implements android.os.Parcelable {
    public static final android.os.Parcelable$Creator *;
}

# Keep Serializable classes
-keepclassmembers class * implements java.io.Serializable {
    static final long serialVersionUID;
    private static final java.io.ObjectStreamField[] serialPersistentFields;
    private void writeObject(java.io.ObjectOutputStream);
    private void readObject(java.io.ObjectInputStream);
    java.lang.Object writeReplace();
    java.lang.Object readResolve();
}

