# CampusCare (Flutter)

A Flutter version of the CampusCare Android app for BMSIT. It talks to the same server as the website
(`https://campuscare-dln.pages.dev`), so accounts, complaints and permissions are shared.

What it does:
- Sign in with a BMSIT email and a 6-digit code (no password).
- See open, fixed and your own complaints, with search and pull-to-refresh.
- Open a complaint: photo, location, history, and the next steps your role allows.
- Report a problem in three steps: check you're on campus, say what and where, take a photo.

Build it:

```sh
flutter pub get
flutter test
flutter build apk --release --split-per-abi
```

The phone APK is `build/app/outputs/flutter-apk/app-arm64-v8a-release.apk`. It is signed with a
development key, so it is for testing, not the Play Store.
