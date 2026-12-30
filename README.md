<p align="center">
  <img src="docs/logo-preview.png" alt="Reasonmint" width="640" />
</p>

<h1 align="center">Think it through. Then write the code.</h1>

Reasonmint is a coding interview coach for Android and the web. It helps you work out an approach one step at a time instead of jumping to the answer. (Formerly LoopLoom.)

## What you can do

- **Today:** one clear next thing to practice.
- **Learn:** 18 patterns with animated dry runs and code in C++, Python, JavaScript and TypeScript. Watch, or guess each step before you see it.
- **Practice:** eight paths, from three warm-ups to all 300 problems. Each problem is three steps: understand, plan, code. Switch to five to add a hand trace and a look back.
- **Progress:** attempts, takeaways, and reviews that come back on a schedule.
- **A coach inside the app:** a small model reads your answer on your device and asks about what's missing. It works offline and never claims your answer is right. [How it works](docs/ON_DEVICE_COACH.md)
- **An admin panel:** choose what learners see, and write or edit problems without a new release. [How it works](docs/ADMIN.md)
- **An optional account:** back up your work and use it on any device. [How it works](docs/ACCOUNTS.md)

## Good to know

- 53 lessons on databases, backend and frontend are finished but hidden in this version. An admin can turn them on.
- Progress is self-reviewed. The app does not judge code unless you set up the optional [code runner](docs/REFERENCE_RUNNER.md) on your own computer.
- 34 problems have reference code in all four languages. Full problem statements for the longer paths open on LeetCode, which is not affiliated with this project.
- 135 of the 300 problems still use general pattern guidance rather than hints written for that problem.

## Run locally

### Requirements

- Flutter SDK with Dart 3.12 or newer
- Android SDK for Android builds
- A browser for Flutter web

### Start the app

```bash
cd apps/solveit
flutter pub get
flutter run -d chrome
```

For Android, start an emulator or connect a device, then run:

```bash
flutter run
```

A fresh checkout works fully as a guest. Sign-in needs a Firebase config; see [accounts](docs/ACCOUNTS.md). The Android application ID stays `dev.solveit.solveit` so existing installs keep their work.

## Repository map

```text
apps/solveit/       Flutter app, Android project, and web assets
docs/               Product, architecture, curriculum, and release documentation
firestore.rules     Who can reach which cloud data
services/           Coach training, access-rule tests, code runner
scripts/            Local development helpers and brand asset generator
```

Useful guides:

- [Product roadmap](docs/PRODUCT_ROADMAP.md)
- [Software Essentials course scope](docs/SOFTWARE_ESSENTIALS.md)
- [Architecture and data model](docs/ARCHITECTURE.md)
- [UX and visual direction](docs/UX_SPEC.md)
- [Brand and colours](docs/BRAND.md)
- [Accounts and sync](docs/ACCOUNTS.md)
- [Admin panel](docs/ADMIN.md)
- [The in-app coach](docs/ON_DEVICE_COACH.md)
- [What helps people learn](docs/LEARNING_RESEARCH.md)
- [Curriculum: Interview Mastery 300](docs/MASTER_300_CURRICULUM.md)
- [Local development and backup](docs/LOCAL_DEVELOPMENT.md)
- [Gemini AI setup and App Check](docs/AI_SETUP.md)
- [Local AI evaluation](docs/LOCAL_AI_VALIDATION.md)
- [Code runner scope](docs/REFERENCE_RUNNER.md)
- [Release and monetization plan](docs/RELEASE_MONETIZATION.md)
- [Google Play release preparation](docs/PLAY_RELEASE.md)
- [Play listing draft](docs/PLAY_STORE_LISTING.md)
- [Public privacy policy](https://looploom-coach-2026.web.app/privacy.html)

## Project status

Under active development, not yet publicly released. Before launch: name clearance, the [Firebase setup](docs/ACCOUNTS.md), real-phone and accessibility checks, more curriculum review, and the [Play Store steps](docs/PLAY_RELEASE.md).

## License

No open-source license has been added yet. Until the project publishes one, public visibility does not grant permission to reuse or distribute the code.
