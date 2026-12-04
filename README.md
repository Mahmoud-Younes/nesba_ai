# Nesba — نِسْبَة

**Arabic-first AI meal intelligence for Android.**

Describe a meal in plain words → get calorie and macro estimates → correct before saving → review your day and week → swap for lighter alternatives. Fully bilingual (Arabic / English), both languages first-class with full RTL. The core loop is **Describe → Analyze → Correct → Save → Review → Swap**.

Package: `nesba_ai` · Version: 1.0.0+1 · Platform: Android

---

| | | |
|---|---|---|
| ![Splash](handoff/screenshots/01-splash.png) | ![Onboarding](handoff/screenshots/02-onboarding-1.png) | ![Log meal](handoff/screenshots/09-log-typed.png) |
| ![Analysis result](handoff/screenshots/10-log-result.png) | ![Correction sheet](handoff/screenshots/12-correction-sheet.png) | ![Review day](handoff/screenshots/14-review-day.png) |
| ![Review week](handoff/screenshots/15-review-week.png) | ![Meal swaps](handoff/screenshots/16-swaps.png) | ![Settings](handoff/screenshots/17-settings.png) |

---

## At a Glance

**Problem.** Nutrition tracking fails because users either never log, or log inaccurately and abandon. Conventional trackers force users to hunt a food database and enter quantities manually.

**Solution.** Nesba lets users describe a meal in natural language ("two eggs, toast, black coffee"), receives a structured AI estimate (kcal, protein, carbs, fat, per-item breakdown), and requires the user to correct anything before it hardens into history. Meals persist to a daily calorie ring, a weekly chart, and a ledger — synced via Cloud Firestore.

**Scope.** Android-only application (Firebase configured for Android). Email/password and Google sign-in. Offline-degrading UI: analysis failures resolve into honest error states, designed to avoid crashes or silent data loss. Photo recognition, barcode scanning, and wearables are planned as future features — not in v1.

**Technical differentiators.** Review-before-save invariant (user edits AI output before persistence), typed error handling across repository boundaries, a documented design system with WCAG AA contrast and ≥48dp touch targets, and a clean feature-first architecture with repo interfaces, GetIt DI, and Bloc cubits.

---

## Key Features

**Log a meal**
- Natural-language meal description; rough amounts acceptable.
- AI analysis via Firebase AI Logic (Gemini) returning structured kcal/macro estimates.
- Skeleton placeholder during analysis — no layout jump, no blank flash.
- Progress steps (reading → estimating → noting) with translated copy.

**Correct before saving**
- Inline item editor: adjust amount, unit, or remove any item; totals recompute live.
- Undo snackbar on delete and on save — nothing is lost without consent.
- Stale guard: editing after analysis flags the result as stale; re-analyze or keep.

**Review your day and week**
- Daily calorie ring with goal progress (consumed vs. goal).
- Mini ledger of today's meals with sync status badges (synced / pending / failed).
- Weekly view: last 7 days, daily average, highest and lowest day, weekly macros.
- Empty states for first-run, no meals today, and no suggestions.

**Swaps**
- Lighter or more filling alternatives ranked against the meal's goal and restrictions.
- Dietary restrictions (gluten, dairy, eggs, nuts, peanuts, sesame, fish, shellfish, soy) and health goal (fat loss, muscle gain, maintenance).
- Applied swaps land back in today's meals.

**Account & settings**
- Email/password registration and sign-in; Google sign-in.
- Daily calorie goal: calculated estimate or manual override, editable at any time.
- Language toggle (Arabic / English) and theme toggle (light / dark), both persisted.

---

## Product & UX Decisions

**Arabic-first, fully bilingual.** Arabic and English are designed, copywritten, and tested equally — no locale is a fallback. The app mirrors for RTL (`EdgeInsetsDirectional`, start/end alignment throughout). Typography pairs IBM Plex Sans (Latin) with IBM Plex Sans Arabic (Arabic), both bundled as font assets so rendering never depends on network font fetching. Mixed-script runs (English food names inside Arabic advice) use `fontFamilyFallback` so each script draws in its own face.

**Review-before-save trust invariant.** AI estimates are never saved as-is. The user reviews the result card, edits items, adjusts quantities, or removes items; only the corrected version is persisted. This is the core trust mechanism: the human stays in the loop before data hardens into history and charts.

**Graceful degradation.** Analysis timeouts, rate limits, network errors, and malformed responses all resolve into typed, translated error states (error card, snackbar, or inline notice). The `AppError` enum classifies failures (network, timeout, quotaExceeded, malformedResponse, unknown) and maps Firebase Auth and Firestore error codes onto them. Transient errors can be retried; saved meals remain available when the service is down.

**Design system (Bustan).** Single documented theme direction (seed `#2E7D32`, green). Material 3 `ColorScheme.light()` / `ColorScheme.dark()` built with explicit hex values — not `fromSeed` alone — so code matches Figma token-for-token. Full M3 type scale with Arabic-specific weights (+100/+200 for non-body text, zero letter-spacing on Arabic). 4dp spacing grid (`{4, 8, 12, 16, 24, 32, 48}`), shape ladder (4→28dp), stadium buttons with 48dp minimum touch target, tint-first elevation (cards elevation 0; shadows only on dialogs and bottom sheets). WCAG AA contrast targeted for every text/surface pair (≥4.5:1) and graphic pairs (≥3:1); color is never the sole signal (every chip pairs label + icon). Reduced-motion is respected (`MediaQuery.disableAnimationsOf`).

**Reusable component library.** 24+ components in `lib/core/widgets/` and `lib/core/common/widgets/`: `NesAppBar`, `NesNavigationBar`, `NesSectionCard`, `NesScreenBody`, `SummaryStrip`, `CalorieRing`, `ErrorCard`, `SkeletonCard`, `UndoSnackbar`, chips (sync badge, verdict, edited, fit, estimate, example), rows (ledger row, macro grid, item row), and `TextApp` — the single text primitive used across the UI (`context.textStyle.copyWith(...)` pattern, no centralized static style class).

---

## Architecture

```mermaid
graph TD
    subgraph UI ["UI layer (features/<name>/ui)"]
        LS[LogScreen]
        RS[ReviewScreen]
        WS[SwapsScreen]
        AuS[Auth / Settings screens]
    end

    subgraph Logic ["Logic layer (features/<name>/logic)"]
        LC[LogCubit]
        RC[ReviewCubit]
        SC[SwapCubit]
        AC[AppCubit — theme + language]
    end

    subgraph Data ["Data layer (features/<name>/data + core/firebase)"]
        LRepo[FirebaseLogRepo]
        RRepo[FirebaseReviewRepo]
        SRepo[MealsSwapRepo]
        FRepo[FirebaseAuthRepo]
        MRepo[FirebaseMealsRepo]
    end

    subgraph Platform ["Platform / external services"]
        FA[Firebase Auth]
        FS[Cloud Firestore]
        FAI[Firebase AI Logic — Gemini]
        FAC[Firebase App Check — Play Integrity]
        SP[SharedPreferences]
    end

    UI --> Logic
    Logic --> Data
    Data --> Platform
    AC -.-> UI
    SP -.-> AC

    style UI fill:#f9f,stroke:#333
    style Logic fill:#bbf,stroke:#333
    style Data fill:#bfb,stroke:#333
    style Platform fill:#fbb,stroke:#333
```

**Dependency rules.** UI depends only on Logic (cubits via `BlocProvider`). Logic depends only on Data (repository interfaces). Data depends only on platform services (Firebase, SharedPreferences). Core modules (`core/firebase`, `core/di`, `core/style`, `core/language`, `core/routes`) are imported by features but never depend on them — dependency direction always flows inward toward `core`, never outward.

**Why this structure.** Feature-first keeps each screen's models, cubit, and UI collocated, so a single feature can be touched without touching unrelated screens. Repository interfaces live in `core/firebase` so the UI and cubits depend on abstractions, not Firestore implementations — swapping a mock or alternate data source requires no UI changes. GetIt is the service locator: factories for cubits (fresh instance per screen entry), lazy singletons for repositories and sessions. Navigation uses named routes (`AppRoutes.onGenerateRoute` + animated `BaseRoute`) for auth/settings screens, and an `IndexedStack` shell for the three main gates so tab state (scroll position, unsaved drafts) survives switches.

---

## Tech Stack

| Area | Choice | Why it was chosen |
|---|---|---|
| Framework | Flutter / Dart SDK ^3.12.2 | Single codebase for Android; declarative UI matching the design system. |
| State management | flutter_bloc ^9.1.1 | Explicit events/states, testable cubits, matches the review-before-save state machine. |
| Immutable data | freezed ^4.0.3 + freezed_annotation ^3.1.0 | Value types with `copyWith`, exhaustiveness-friendly `when`/`switch` on state status. |
| Dependency injection | get_it ^9.3.0 | Service locator; factories for cubits, singletons for repos/sessions. |
| Authentication | firebase_auth ^7.1.0 + google_sign_in ^7.2.0 | Email/password and Google sign-in on Android. |
| Database | cloud_firestore ^7.2.0 | User-scoped meal ledger, live streams for day/week views, offline-capable. |
| AI analysis | firebase_ai ^5.2.0 | Gemini meal analysis returning structured JSON estimates. |
| App integrity | firebase_app_check ^0.5.2 | Play Integrity on release builds; DebugProvider on debug — request integrity before Firestore/AI calls. |
| Local storage | shared_preferences ^2.5.6 | Theme mode and language persisted across launches. |
| Responsive sizing | flutter_screenutil ^5.9.3 | Design size 390×844dp per `design/screen-specs.md`; `.w/.h/.sp` tokens throughout. |
| Localization | intl ^0.20.3 + flutter_localizations | Arabic and English locale support with plural-aware copy. |
| Animation | animate_do ^5.1.0 | Entrance fades and staggered transitions; disabled under reduced-motion. |
| Code generation | build_runner ^2.17.1 | Generates freezed and JSON serialization code. |
| Linting | flutter_lints ^6.0.0 | Baseline Dart/Flutter lint rules via `analysis_options.yaml`. |

---

## Engineering Highlights

**1. Typed error boundary across repositories.**
- Context: Failures from Firebase Auth, Firestore, and Firebase AI Logic surface as different error types; the UI needs consistent, translated, actionable messages.
- Decision: A single `AppError` enum (`invalidCredentials`, `network`, `timeout`, `quotaExceeded`, `malformedResponse`, `unknown`, …) with `appErrorFromAuthCode` and `appErrorFromFirestoreCode` mappers. Each error carries a translation key and an `isTransient` flag for retry decisions.
- Trade-off: Centralizing error classification adds one mapping layer, but prevents raw Firebase exceptions from leaking into the UI and guarantees every failure shows a translated, user-facing state.

**2. Review-before-save invariant.**
- Context: AI meal estimates can be wrong; persisting them uncorrected pollutes history, charts, and goals.
- Decision: The `LogCubit` holds analysis results in memory (`LogStatus.result`) and only writes to Firestore on explicit `saveMeal()`. The composer resets after save, but the result stays stashed so an undo can restore the card exactly as it was.
- Trade-off: More state transitions (draft → analyzing → result → saved) and more UI states to maintain; the cost is a slower first save, but trust and data quality improve.

**3. Repository interfaces in core, implementations in features.**
- Context: Multiple features (log, review, swaps, onboarding, settings) read/write meals and goals; the UI must not depend on Firestore directly.
- Decision: Abstract interfaces (`MealsRepo`, `GoalRepo`, `ReviewRepo`, `SwapRepo`, `AuthRepo`) defined in `core/firebase`; Firebase implementations live in `features/*/data`. Injected via GetIt.
- Trade-off: Indirection adds files per feature; the payoff is testable cubits with mock repos and no Firestore calls in UI logic.

**4. IndexedStack shell for the three main gates.**
- Context: Log, Review, and Swaps are always one tap apart via the bottom nav; users expect drafts and scroll position to survive tab switches.
- Decision: `HomeScreen` hosts an `IndexedStack` of the three gate screens; each gate refreshes its data on appearance (`loadTodayMeals`, `refreshIfDayChanged`).
- Trade-off: All three gate trees stay in memory simultaneously; acceptable for three screens on Android, but would need lazy loading if the shell grows.

**5. Design tokens as code, not scattered hex.**
- Context: The design system (Bustan) defines colors, type scale, spacing, and shapes in `design/brand-directions.md`.
- Decision: `ColorScheme.light()` / `ColorScheme.dark()` built with explicit hex values; `AppSpacing` constants; shape ladder in `app_radius.dart`; typography via `context.textStyle.copyWith(...)` with font helpers. Custom font assets (IBM Plex Sans + Arabic) bundled in the app.
- Trade-off: Maintaining token files by hand (no automated Figma→Dart pipeline); the payoff is one source of truth and zero magic numbers in widgets.

**6. RTL-native layout with reduced-motion support.**
- Context: Arabic is a first-class audience, not a localization afterthought.
- Decision: `EdgeInsetsDirectional` and `start`/`end` alignment everywhere; no hardcoded `left`/`right`. Animations skipped when `MediaQuery.disableAnimationsOf(context)` is true. Touch targets ≥48dp (stadium buttons, `MaterialTapTargetSize.padded`).
- Trade-off: Every layout must be audited in both LTR and RTL; no platform defaults are trusted for directionality.

---

## Project Structure

```
lib/
├── core/                          # Shared modules (no feature dependency)
│   ├── app/                       # AppCubit + BlocObserver (theme, language, logging)
│   ├── common/                    # Reusable screens & widgets (text_app, buttons)
│   ├── di/                        # GetIt injection container
│   ├── extensions/                # BuildContext helpers (translate, navigation)
│   ├── firebase/                  # Repo interfaces + AppError + mappers + schema
│   ├── helpers/                   # Logger, spacing tokens, format helpers
│   ├── language/                  # AppLocalizations + LangKeys + delegate
│   ├── routes/                    # Named routes + animated BaseRoute
│   ├── service/                   # SharedPreferences wrapper
│   ├── style/                     # Theme (light/dark), colors, type scale, fonts
│   └── widgets/                   # Component library: app bar, nav bar, cards,
│                                  # chips, rows, feedback, summary strip, calorie ring
├── features/
│   ├── auth/                      # Auth repository (data only)
│   ├── home/                      # Shell: IndexedStack of 3 gates (data, ui)
│   ├── log/                       # Describe → analyze → correct → save (data, logic, ui)
│   ├── login/                     # Email/password sign-in (logic, ui)
│   ├── onboarding/                # 3-page walkthrough + profile goal (data, logic, ui)
│   ├── review/                    # Day & week view, calorie ring, chart (data, logic, ui)
│   ├── settings/                  # Theme, language, goal, restrictions (data, ui)
│   ├── sign_up/                   # Account creation (logic, ui)
│   ├── splash/                    # Splash screen (ui)
│   └── swaps/                     # Meal alternatives & restrictions (data, logic, ui)
├── firebase_options.dart          # Firebase project config (Android)
├── main.dart                      # Entry: Firebase, App Check, SharedPreferences, DI
└── nesba_app.dart                 # MaterialApp root: theme, locale, routes

test/                              # Unit + widget tests (core + features)
android/                           # Android platform config (Gradle, manifest)
handoff/                           # Tracked screenshots + per-person notes
design/                            # Design specs, brand tokens, and UI screenshots (reference only)
```

---

## Quality & Maintainability

**Conventions.** Code organization follows a layered core/features pattern: `lib/core/` for shared modules, `lib/features/<name>/{data,logic,ui}` for features. Widgets live in individual files (`calorie_ring.dart`, `nes_section_card.dart`, …). Text uses `TextApp` with `context.textStyle.copyWith(...)` — no centralized static style class. Dimensions use `flutter_screenutil` (`.w/.h/.sp`) against design size 390×844. Layout is RTL-native (`EdgeInsetsDirectional`, start/end). All user-facing strings go through `LangKeys` (`ar.json` + `en.json`).

**Linting.** `analysis_options.yaml` includes `package:flutter_lints/flutter.yaml` with no custom rule overrides. Build output (`build/`, `.dart_tool/`, platform folders) is excluded from analysis.

**Testing.** 39 test files cover unit tests (cubits, repos, auth flows, swap constraints, calorie calculations) and widget tests (component library: rings, strips, chips, cards, locale direction). Tests live alongside the units they cover (`test/features/<feature>/logic/`, `test/features/<feature>/ui/`, `test/core/widgets/…`).

**Error handling.** Every repository failure is translated to a typed `AppError` and shown as a translated error card, snackbar, or inline notice — no raw exceptions reach the user. Transient errors (network, timeout, quota) are retryable.

**Performance.** Tint-first elevation (cards at elevation 0; shadows only on dialogs/bottom sheets) keeps overdraw low on lower-tier Android screens. Skeleton cards hold layout footprint during analysis so the UI never jumps. `IndexedStack` keeps gate state alive across tab switches to avoid re-fetching.

**Security.** Firebase App Check is configured: Play Integrity provider for release builds and the DebugProvider for debug builds (token never committed). App Check enforcement is currently in Monitoring mode, not Enforced; outside-Play distribution targets Device integrity level only. Release signing requires a configured keystore; keystore and passwords are not committed. No API keys or secrets are stored in this README.

**Not present (honest).** No CI/CD pipeline (no `.github` directory). No code coverage thresholds enforced. iOS, web, and desktop folders are `flutter create` scaffolding — Android is the only committed platform.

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

