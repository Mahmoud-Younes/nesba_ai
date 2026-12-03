# nesba_ai

A new Flutter project.

## Android release builds

Debug builds use the App Check debug provider. Register its token for the
matching Android app in Firebase Console; never include a debug token in a
release build.

Firebase AI Logic requests use limited-use App Check tokens. To get replay
protection, enable it for Firebase AI Logic in Firebase Console after verifying
the updated client; the client setting alone does not enforce replay checks.

Release builds use Play Integrity and require a private signing configuration
in `android/key.properties`. The properties file and keystore are ignored by
Git. Create `android/key.properties` with values for the release key:

```properties
storePassword=<keystore-password>
keyPassword=<key-password>
keyAlias=<key-alias>
storeFile=<keystore-file-relative-to-android-directory>
```

Then build with `flutter build appbundle --release` for Google Play.
`flutter build apk --release` signs the APK with this local key.

For distribution through both Google Play and outside Play, configure the
Play Integrity advanced settings for both channels in Firebase App Check.
Register the Play signing certificate's SHA-256 fingerprint and link the
Play Integrity API to the same Firebase project. Review App Check metrics
before enabling enforcement. See Firebase's
[Play Integrity provider guide](https://firebase.google.com/docs/app-check/android/play-integrity-provider)
and [Flutter debug-provider guide](https://firebase.google.com/docs/app-check/flutter/debug-provider).

For both Play and outside-Play distribution, the APK must use a signing
certificate recognized for the same Play app. If Play App Signing uses a
Google-managed app-signing key, the local upload key is not a substitute.
Use the signed universal APK from Play Console for outside-Play distribution,
or use the same app-signing key for both channels. Otherwise, use a separately
registered application ID for the external distribution.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Flutter learning resources](https://docs.flutter.dev/reference/learning-resources)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.
