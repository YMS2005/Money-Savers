# Money Savers

An offline money management app built with Flutter. Data stays on the device, with no backend or API.

## Features

- Track one-time and recurring expenses
- Deposit to and withdraw from savings
- Set a salary and monthly budget
- View spending statistics
- Lock the app with a PIN
- Export and import backups
- English and Arabic, with a configurable currency symbol
- Dark theme

## Storage

- Salary, expenses, savings, budget and the PIN hash use `flutter_secure_storage`.
- Profile details and preferences use `shared_preferences`.

## Run

Requires Flutter with Dart SDK `^3.11.4`.

```bash
git clone https://github.com/YMS2005/Money-Savers
cd Money-Savers
flutter pub get
flutter run
```

## Test

```bash
flutter test
```

## Build for Android

```bash
flutter build apk --release
```

For release signing, see `android/key.properties.example`.
