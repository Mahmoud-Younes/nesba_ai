# Nesba — screenshots (English)

Full English journey from app launch — 23 screenshots. Parent index: [../README.md](../README.md).

| # | Screenshot | Screen |
|---|---|---|
| 01 | ![Splash](./01-splash.png) | Splash |
| 02 | ![Onboarding 1](./02-onboarding-1.png) | Onboarding 1 |
| 03 | ![Onboarding 2](./03-onboarding-2.png) | Onboarding 2 |
| 04 | ![Onboarding 3](./04-onboarding-3.png) | Onboarding 3 |
| 05 | ![Sign in](./05-login.png) | Sign in |
| 06 | ![Login validation](./06-login-validation.png) | Validation |
| 07 | ![Sign up](./07-sign-up.png) | Create account |
| 08 | ![Log idle](./08-log-idle.png) | Log empty |
| 09 | ![Log typed](./09-log-typed.png) | Log typed |
| 10 | ![Analyzing](./10-analyzing.png) | Analyzing |
| 11 | ![Result](./11-result.png) | Result |
| 12 | ![Details](./12-result-details.png) | Details |
| 13 | ![Correction](./13-item-correction.png) | Correction |
| 14 | ![Saved](./14-saved-feedback.png) | Saved + Undo |
| 15 | ![Review day](./15-review-day.png) | Review day |
| 16 | ![Review week](./16-review-week.png) | Review week |
| 17 | ![Swaps](./17-swaps.png) | Alternatives |
| 18 | ![Settings](./18-settings.png) | Settings |
| 19 | ![Google accounts count](./19-google-accounts-count.png) | Google picker — 3 accounts, emails hidden |
| 20 | ![Your stats empty](./20-your-stats-empty.png) | Personal data empty |
| 21 | ![Your stats filled](./21-your-stats-filled.png) | Personal data filled |
| 22 | ![Saving stats](./22-your-stats-saving.png) | Personal data saving |
| 23 | ![Stats persisted](./23-your-stats-persisted.png) | Personal data persisted |

## Note for presenting

Gemini returned a server error during capture, so the result, details, correction and save screens (11–14) were captured with temporary local mock data (`MockLogRepo` / `MockReviewRepo`) inside the same app. The source was restored right after capture. The numbers shown (430 kcal, 22g / 55g / 13g) are mock data, not a real analysis or real user measurements. The flow and the UI are real.

Screenshot 19 is a real capture of the Google account picker on the emulator. Names and email addresses were covered locally; only the count (3 accounts) is shown. No real email appears in this folder.

Screenshots 20–23 follow a real path: open Your stats from Settings, enter demo values (70 kg / 175 cm / 30 / Male / Moderate / Maintenance), press Save, write the values to the test account on Firestore, then reopen the screen to confirm they persisted. These values are demo data, not real user data.
