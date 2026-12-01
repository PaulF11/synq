# Android APK build

## Requirements

- Windows
- Android SDK
- Android Studio JDK 21 or Android-compatible JDK
- Accepted Android licenses

## Accept licenses

```powershell
flutter doctor --android-licenses
flutter doctor -v
```

## Build a release APK

```powershell
cd C:\SYNQ
flutter build apk --release
```

Output:

`build\app\outputs\flutter-apk\app-release.apk`

The current release build uses the generated Flutter debug signing configuration. It is suitable for local testing but not Google Play publication.

## Install

1. Copy the APK to the Android phone.
2. Open the APK.
3. Allow installation from the selected file source.
4. Open SYNQ.

## Permissions

The app requests:

- Internet
- Camera for future QR scanning
- Media/file-read permission for study-material uploads
