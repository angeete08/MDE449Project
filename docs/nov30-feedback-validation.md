# Launch Week feedback validation — November 30, 2026

Base: dev `d3463496bd937e416c103a2a6ef9e768479ad353`. Isolated checkout in `w9_updates/MDE449Project`.

## Checks

- Jac 0.37.21: `jac check .` — 83 files passed; existing dynamic-boundary and component metadata warnings remain.
- `GOOGLE_API_KEY='' GEMINI_API_KEY='' jac test --jobs 0 -x -v` — 77 tests passed in 155.28 seconds. Includes new sample/catalog coverage, energy sums, completion preservation, authenticated account isolation and offline conflict/retry checks.
- Production client build via `jac run --no-dev --port 8024 --api-port 8025` succeeded and the server reached ready.
- `git diff --check` passed.
- Initial concurrent preparation attempts were discarded after Jac reported sources changed during preparation. The completed suite and final server build ran against fixed sources.

## Browser checks

Used a synthetic local QA account; no live model calls or personal health data.

- `/sample` opens without authentication and shows seven days, three workouts, four rest days, portions, explicit example labels, profile-use disclosure and specific exercise links.
- Build my plan leads to authentication. Registration, all four onboarding steps, storage consent and plan creation work. The new profile explanation appears during setup.
- Today begins with workout completion and feedback. The final summary displays Food logged / Your daily target / Activity energy estimate as separate figures, without net-energy arrows.
- Checking Chair squat gives 18 illustrative kcal. Reload preserves the checkbox and total. Plan's calendar and Meals show the same 18 kcal.
- Adding a synthetic 400 kcal food entry in Meals produces 400 Food logged / 1900 Your daily target / 18 Activity energy estimate on returning to Today.
- Expandable secondary activity/goal/movement controls remain accessible. Photo upload visibly explains Google processing, unvalidated accuracy and correction before intake.
- Phone viewport 390×844: document width equals viewport width, with no horizontal overflow. Workout and nutrition cards visually inspected. Temporary viewport override reset afterward.
- Plan Download PDF emitted a PDF download successfully.
- Service-worker update notice required closing the old application tab and reopening before the final label revision appeared; final checks used the updated bundle.

## Limits

Full physical-device/offline installation, camera hardware, live-provider quality and clinical effectiveness were not evaluated. Offline replay is covered by automated tests; a new physical offline installation was not performed. Tutorial pages were checked against their titles/content or publisher directory; availability may change. Walking/mobility links demonstrate examples and machine leg curls use a seated variant. No saved-plan schema, adaptation rules or calorie formulas changed.
