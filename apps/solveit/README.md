# Reasonmint Flutter application

The Android and web client lives in this directory. For the product overview,
roadmaps, current limitations, and project documentation, start with the
[repository README](../../README.md).

## Run the app

Install Flutter with Dart 3.12 or newer, then:

```sh
flutter pub get
flutter run -d chrome
```

For Android, start an emulator or connect a device and run `flutter run`.

Progress is self-reviewed, not a verified judge result. Accounts are optional; see
[accounts](../../docs/ACCOUNTS.md) and [the in-app coach](../../docs/ON_DEVICE_COACH.md).
See the root [local development guide](../../docs/LOCAL_DEVELOPMENT.md) and
[reference runner notes](../../docs/REFERENCE_RUNNER.md).

The Android application ID remains `dev.solveit.solveit` to retain existing
local installs and their workbook data. Configure a new release identity only
as part of the planned migration and store-release work.
