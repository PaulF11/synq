# Local testing

## Web

```powershell
cd C:\SYNQ
flutter pub get
flutter run -d chrome --web-port=8080
```

Open `http://localhost:8080`.

The Express API is available at `http://localhost:3000`.

Demo mode includes:

- Dashboard navigation
- Quiz library
- Discussion posting
- Study materials
- QR friend code
- Progress
- Global leaderboard

## Widget test

```powershell
flutter test test/widget_test.dart
```

The dashboard test uses the 1440×1200 Figma reference viewport.

## Manual test areas

- Confirm navigation switches modules.
- Confirm the quiz cards open an action dialog.
- Post a discussion question.
- Verify an uploaded/download action displays feedback.
- Confirm the friends screen shows only a QR code and does not show public student search.
- Compare desktop and mobile widths.
