# Nesba — نِسْبَة

**Arabic-first meal intelligence for Android.**

Describe what you ate in plain words → get calorie and macro estimates → correct before saving → review your day and week. Fully bilingual (Arabic / English). The core loop is **Describe → Analyze → Correct → Save → Review → Swap**.

---

## Preview

| | | |
|---|---|---|
| ![Splash](handoff/screenshots/01-splash.png) | ![Onboarding](handoff/screenshots/02-onboarding-1.png) | ![Sign in](handoff/screenshots/05-login.png) |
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
