# Nesba — نِسْبَة

**Arabic-first meal intelligence for Android.**

Describe what you ate in plain words → get calorie and macro estimates → correct before saving → review your day and week. Fully bilingual (Arabic / English). The core loop is **Describe → Analyze → Correct → Save → Review → Swap**.

---

## Preview

| | | |
|---|---|---|
| ![Onboarding](handoff/screenshots/03-onboarding-2.png) | ![Onboarding](handoff/screenshots/02-onboarding-1.png) | ![Sign in](handoff/screenshots/05-login.png) |
| ![Log meal](handoff/screenshots/09-log-typed.png) | ![Analysis result](handoff/screenshots/10-log-result.png) | ![Review day](handoff/screenshots/14-review-day.png) |
| ![Review week](handoff/screenshots/15-review-week.png) | ![Meal swaps](handoff/screenshots/16-swaps.png) | ![Settings](handoff/screenshots/17-settings.png) |

---

## The problem we solve

Nutrition tracking fails in the real world because users either (a) don't log meals at all, or (b) log them inaccurately and abandon the process. Nesba closes the gap between **plain-language input** and **structured, reviewable output** — while keeping the human in the loop for correction.

## What the app does

- **Describe** a meal in natural language. Rough amounts are acceptable.
- **Analyze** via Firebase AI Logic (Gemini) → structured JSON estimates.
- **Correct** before saving: item swaps, quantity adjustments, removals.
- **Save** and review across daily / weekly views.
- **Swap** alternatives ranked against the user's goal and restrictions.

## Quality bar

- `flutter analyze` — clean
- `flutter test` — 245 passing
- `dart format --output=none --set-exit-if-changed .` — clean
- `flutter build apk --debug` / `flutter build apk --release` — green

## Technical highlights

- **Flutter** (Dart) — declarative UI, BLoC pattern via `flutter_bloc`
- **Firebase Auth** — Google sign-in
- **Cloud Firestore** — ledger persistence
- **Firebase AI Logic** — meal analysis (Gemini)
- **Firebase App Check** — request integrity (Play Integrity in release)

### App Check status

Release builds activate App Check through Play Integrity. The Firebase AI Logic row must be `Enforced` in the Firebase Console for production requests to pass. ReCAPTCHA Enterprise and Replay Protection enforcement are not part of the current release scope.

## Repository

```text
lib/             Flutter application source
test/            Unit and widget tests
android/         Android platform configuration
handoff/         Release scripts and tracked screenshots
```

Maintained by the Nesba team.

---

## Presentation notes (technical showcase)

- Audience: mobile engineering teams, review committees, design + engineering stakeholders, recruiting panels.
- Visual focus: before/after of the meal flow, correction affordances, swap ranking UI.
- Engineering focus: clean architecture separation (core/features), typed AI responses, review-before-save invariant.

---

## About

No description, website, or topics provided.

## Resources

Readme

---

Maintained by the Nesba team.

---

## Getting Started

Prerequisites: Flutter SDK (^3.12.2 compatible) and an Android target (emulator or device).

1. Get dependencies:
   ```
   flutter pub get
   ```

2. Run the analyzer and formatter:
   ```
   flutter analyze
   dart format --output=none --set-exit-if-changed .
   ```

3. Run tests:
   ```
   flutter test
   ```

4. Run the app on Android:
   ```
   flutter run
   ```

5. Build a release APK (outside-Play distribution):
   ```
   flutter build apk --release --android-project-arg=outsideDistribution=true
   ```

Note: Release builds require a configured keystore (signing credentials not part of the repository).

**Running the project as a stranger.** This app requires its own Firebase project. Before it will run, you must:
- Create a Firebase project and enable Authentication (email/password + Google), Cloud Firestore, Firebase AI Logic (Gemini), and App Check.
- Download your project's `google-services.json` and place it in `android/app/`.
- Replace `lib/firebase_options.dart` with your own generated Firebase options (the current file contains the original project's public identifiers).
- Enable Firebase AI Logic in the Firebase Console; without it, meal analysis will not return results.

Without these steps the app builds but analysis and persistence will not work.

---

## Roadmap

- Complete unit and widget test coverage across all feature cubits and screens.
- Wire the review and swaps gates as named routes alongside the existing shell navigation.
- Add a CI/CD pipeline (analyze, format, test on push).
- Evaluate iOS support (Firebase configuration currently targets Android only).
- Add notifications and background sync for meal reminders and offline write reconciliation.
- Finalize and lock the design system tokens (Bustan theme direction).

---

## Ownership & Role

**Role:** Flutter Developer

This README and the accompanying code were produced with the assistance of an AI coding agent. Every file in the repository can be explained in detail; claims about implementation are drawn from the source code, not from metrics or third-party validation.

Scope owned end to end: product concept and core loop (Describe → Analyze → Correct → Save → Review → Swap), UI screens, cubits and state management, repository interfaces and Firebase integration (Auth, Firestore, AI Logic, App Check), Arabic/English localization with RTL layout, and the local unit/widget test suite.

---

© 2026 Mahmoud Younes. All rights reserved. This repository is published for viewing and portfolio purposes only. No permission is granted to copy, modify, or distribute the code.
