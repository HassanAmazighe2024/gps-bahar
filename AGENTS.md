# GPS Bahar — Agent Instructions

These instructions apply to the entire repository. Read this file before changing any code, configuration, workflow, or documentation. They are mandatory for AI coding agents and human contributors.

## 1. Project context and source of truth

GPS Bahar is a Flutter/Dart Android application intended to help a small-boat fisher view GPS information, work with saved locations, and record actual trips. The current repository is an early prototype, not certified marine navigation equipment.

Before starting work, read:
1. `DEVELOPMENT_RULES.md` — required engineering workflow and change restrictions.
2. `ARCHITECTURE.md` — verified current implementation and its limitations.
3. `DEVELOPMENT_HISTORY.md` — chronological technical history and the owner's approved product requirements.
4. `README.md` and `pubspec.yaml`.
5. The source files and workflow directly related to the requested change.

For implementation facts, the current source code and configuration take precedence over older descriptions. For product decisions, the owner's explicit instructions recorded in `DEVELOPMENT_HISTORY.md` take precedence over assumptions made by a contributor. If code and documentation disagree, report the discrepancy and correct the relevant documentation; do not silently pretend that a planned feature is implemented.

## 2. Non-negotiable working rules

- Inspect the current branch, latest commit, working tree, relevant source files, dependencies, and CI workflow before editing.
- Understand the existing data flow and widget/state lifecycle before changing behavior.
- Make the smallest targeted change that fully addresses the request.
- Do not replace an entire file to make a local fix. Do not remove working code, rename public items, reorganize folders, or introduce a new architecture unless the task requires it and the owner has agreed.
- Do not change the visual design, colors, layout, navigation, labels, or interaction model unless the owner explicitly requests that change.
- Preserve working GPS behavior and existing screens while making a change.
- Do not add a dependency for functionality that can reasonably be implemented with the existing dependencies.
- Never claim that code was built, tested, installed, or field-tested unless that exact check was actually performed. State unavailable checks clearly.
- Review the complete diff before committing. Do not include unrelated formatting or generated-file churn.
- Never commit API keys, passwords, signing keys, private certificates, personal location histories, or other secrets.

## 3. Approved product requirements

The owner's approved target structure is:

### Main pages
1. Satellites — GPS reception/fix status.
2. Map — map, current boat position, and saved points.
3. Compass — four independently configurable information fields at the top and a large compass below.

### Secondary menus
1. Waypoints.
2. Tracks.
3. Setup.

Do not add the following: Routes, Meter, Highway, or Track Back. The owner wants one selected destination and a GOTO action, not route-building through multiple waypoints.

### Compass screen
- Keep exactly four information fields above the compass.
- Each field must be configurable independently; changing one must not change the other three.
- Default fields: speed, distance to the selected destination, estimated/remaining time to that destination, and direction.
- The compass pointer must be a large, filled, softly shaped triangle. Do not replace it with a thin needle or a long double-ended arrow.
- Keep the dial readable and uncluttered, with clear N, E, S, W labels and restrained degree markings.
- Speed should default to knots (kn); distance should default to nautical miles (nm).
- Distinguish GPS course over ground (COG) from vessel heading (HDG). Never label COG as HDG. HDG requires a suitable heading sensor or external data source.
- Show an unavailable value as a clear placeholder such as “—”; never fabricate a reading.

### Waypoints
Waypoints are individually saved, named locations such as fishing spots, hazards, harbour locations, and other places selected by the owner. The user must be able to select one waypoint as the GOTO destination. This is not a Routes feature.

### Tracks
Tracks means recording the boat's actual GPS path, stopping the recording, saving it (preferably with a user-selected name), viewing saved tracks, and deleting them. Track Back is explicitly excluded. Recording state must survive navigation between screens; persistence across app restarts must be implemented and tested before it is claimed.

### Setup
The approved settings include Arabic and English language selection only, speed in knots, display brightness, and independent selection of each compass information field. Save and restore settings when implemented. Arabic is the primary/default language.

These are approved product requirements, not proof that the features already exist. Check the current source before modifying or describing implementation status.

## 4. Marine safety and data integrity

- The current OpenStreetMap tile layer is online map imagery, not an offline marine chart.
- A straight line to a point is not a safe navigable route and does not avoid land, rocks, restricted areas, currents, or other hazards.
- Do not claim chart depth, bathymetry, restricted-zone coverage, buoy data, route safety, or offline availability unless the data source, geographic coverage, licensing, update time, implementation, and tests are documented.
- Do not invent GPS coordinates, satellite counts, accuracy, depth, heading, or ETA values.
- Validate missing, stale, invalid, non-finite, or unavailable sensor readings before displaying or calculating with them.
- Do not present this prototype as a replacement for official nautical charts, dedicated navigation equipment, or prudent seamanship.

## 5. Flutter and Dart implementation discipline

- Follow the Dart and Flutter versions and dependency constraints currently declared or used by CI. The Android build workflow is being upgraded to Flutter 3.50.4 (Dart 3.14.4), Java 17, AGP 9.5.3, Gradle 9.9.4, and KGP 2.4.20. Verify the latest workflow run before describing the upgrade as successful.
- Keep UI widgets, state updates, GPS services, persistence, and map/track logic understandable and testable. Introduce separate files only when the feature or requested change justifies it.
- Handle asynchronous work safely: check `mounted` before UI updates after awaits or stream callbacks; handle permission denial, disabled location services, stream errors, and disposal.
- Retain and cancel stream subscriptions when their owning State is disposed or the stream is no longer needed.
- Keep unit conversions explicit and centralized where practical. Do not mix metres, kilometres, knots, and nautical miles.
- Treat `Position.heading` as GPS course information; do not imply it is a magnetic compass sensor.
- Keep every user-visible string localizable through the project's localization system. Support Arabic and English only; Arabic is the default/primary locale. Do not hard-code user-facing text in widgets when a localization resource is appropriate.
- Avoid broad exception swallowing. Provide a useful, safe state or diagnostic path without crashing the UI.

## 6. Required change workflow

1. Inspect the latest repository state and relevant files.
2. Summarize the existing behavior and identify the smallest safe change.
3. Make the requested change only.
4. Format changed Dart files.
5. Run the available checks: `flutter pub get` when dependency metadata changes, `flutter analyze`, relevant tests, and an Android release build when appropriate.
6. Review `git diff --check`, the complete diff, and the final changed-file list.
7. Update `CHANGELOG.md` for user-visible or technical changes. Update `DEVELOPMENT_HISTORY.md` when architecture, product decisions, known errors, build behavior, or verified project status changes.
8. Report exactly what changed, what checks passed, what could not be run, and any remaining risk.

Do not create a test suite result by inference. If no tests exist, say so and recommend adding focused tests alongside the feature.

## 7. CI and generated Android files

The current workflow is `.github/workflows/build.yml`. Its approved target is Java 17, Flutter 3.50.4 / Dart 3.14.4, AGP 9.5.3, Gradle 9.9.4, and KGP 2.4.20 (with AGP built-in Kotlin and the new DSL held in compatibility mode for the current plugins). It runs `flutter pub get`, builds `flutter build apk --release`, then runs `flutter analyze` and `flutter test`. Verify CI before claiming the upgrade is successful.

The workflow currently runs `flutter create --platforms=android ... --overwrite .` before the build and explicitly preserves/restores only `lib/main.dart` and `pubspec.yaml`. Therefore:
- Inspect this workflow before making Android-specific configuration changes.
- Do not assume an Android configuration change will survive CI regeneration.
- Do not change the workflow or build toolchain as a side effect of an unrelated UI fix.
- Verify a successful Actions run and the uploaded APK artifact when claiming CI build success.

## 8. Documentation responsibilities

- `AGENTS.md`: mandatory instructions for agents.
- `DEVELOPMENT_RULES.md`: detailed engineering and verification procedure.
- `ARCHITECTURE.md`: current implementation, actual data flow, and explicitly separate target architecture.
- `DEVELOPMENT_HISTORY.md`: chronological technical history and approved product requirements. Preserve prior history; append dated updates.
- `CHANGELOG.md`: concise summary of meaningful repository changes.

Keep documentation factual and dated. A requirement, mock-up, proposal, or TODO must never be described as a completed feature.


## 9. Agent Skills

Selected upstream Flutter and Dart Agent Skills are stored in `.agents/skills/`. Read the relevant `SKILL.md` before performing a task it covers. The directory index is `.agents/skills/README.md`.

- Use skills as technical guidance, not as permission to expand the requested scope.
- The project-specific rules in this file and `DEVELOPMENT_RULES.md` take precedence over generic skill advice.
- Verify every API, command, package, and example against this repository's actual Flutter/Dart versions and dependencies before applying it.
- Do not copy example dependencies or architecture blindly, and do not perform broad refactors unless explicitly approved.
- If a skill recommends a tool unavailable in the current environment, state the limitation and use an available verification path; never claim an unavailable command was run.

## 10. Visual identity, text direction, and control layout

These rules apply to every screen and both supported languages (Arabic and English). Arabic is the primary interface language. They are mandatory unless the owner explicitly approves a specific exception.

- Preserve the established visual identity. Do not change the color palette, theme, fonts, font weights, text sizes, component dimensions, padding, margins, spacing, borders, corner radii, shadows, alignment, placement, icon style, or navigation/interaction design unless the owner explicitly requests and approves that visual change.
- A localization or RTL fix is not permission to redesign a screen. Make the smallest direction-only change and compare the result with the existing layout.
- Separate text direction from layout/control direction at the smallest appropriate widget level. Arabic labels and prose must render RTL. Numeric/technical values, coordinates, units, and identifiers must remain LTR where appropriate.
- Keep control rows, button groups, navigation controls, and other explicitly LTR control sequences in their established left-to-right order, including when the surrounding language is Arabic. Do not apply a blanket app-wide Directionality.ltr or Directionality.rtl; scope directionality to the relevant text or component.
- Preserve Western digits `0–9` in both Arabic and English interfaces, including dates, times, coordinates, GPS readings, distances, speeds, and satellite information. Do not localize digits to Arabic-Indic forms unless the owner explicitly asks.
- Do not change the order, labels, size, spacing, or behavior of controls merely to make Arabic text RTL. Text alignment/direction and control sequence are separate concerns.
- When changing directionality, add or update focused widget tests that verify both the text direction and the control/layout order in the affected screen(s).
- Do not fabricate or estimate GPS coordinates, satellite counts, fix status, accuracy, heading, speed, or other sensor readings. If the real source value is unavailable or invalid, show the established unavailable placeholder/state.

## 11. Supported languages and localization policy

- Supported languages are **Arabic (`ar`) and English (`en`) only**. Arabic is the primary/default language. Do not add any additional language without the owner's explicit approval.
- Every user-facing label, button, menu item, dialog, validation message, status, accessibility label, and empty/error state must have Arabic and English translations. Do not leave a mixed-language screen or silently fall back to untranslated keys.
- Keep translation keys stable and descriptive. Avoid using translated sentences as keys. Keep language selection, persistence, and locale restoration consistent with the existing settings architecture.
- Arabic prose and labels must use RTL text direction and suitable right alignment where the existing design calls for it. English prose uses LTR.
- Keep control sequences, button rows, icon/action groups, and navigation controls in their established LTR order in both locales. Apply directionality locally; never reverse control order just because the surrounding text is Arabic.
- Numeric and technical content—including Western digits `0–9`, coordinates, latitude/longitude, units, GPS values, identifiers, and codes—must remain LTR where appropriate, even inside Arabic screens. Use explicit directional isolation/widgets where needed to prevent punctuation and numbers from reordering.
- Localization must not change the established visual design: colors, typography, font sizes/weights, dimensions, spacing, padding, margins, borders, radii, shadows, icon style, alignment, control order, navigation, or behavior. Any visual exception requires the owner's explicit approval.
- Add/update tests for both locales, including Arabic RTL text, LTR control order, Western digits, and English LTR. Verify long translations do not overflow without changing the approved design.
- Do not claim localization is complete until all visible strings are covered and the language switch/persistence and relevant tests have been verified.


Implementation progress (2026-12-31): the account sheet, Google/Firebase controller, Firestore local-first sync service, UID-scoped rules, Android Add Account intent, and GitHub build configuration are now present on `feature/google-account-sync`. The external Firebase project configuration and real-device sign-in/sync verification are still outstanding. Do not equate source presence or a CI build with a verified cloud integration.

## 12. Optional Google account and cloud synchronization

This section records the owner's approved target behavior. It is a requirement, not proof that authentication or synchronization has been implemented. Check the source code and `ARCHITECTURE.md` before describing implementation status.

### Optional account entry and account selection
- A Google account is completely optional. The app must start and all existing GPS, map, compass, waypoint, track-recording, and local-settings functions must continue to work without signing in and without an internet connection.
- The user-account entry point is the existing user avatar in the shared GPS bar. Open account management only after the user taps that avatar. Do not show a login screen, account picker, login prompt, or account-required gate at startup.
- Preserve the avatar's approved appearance, size, position, spacing, and GPS-bar layout. Add interaction without redesigning the bar.
- When signed out, show a normal Google sign-in action and a separate, explicit **Add another Google account** action.
- The **Add another Google account** action must remain visible and usable even when one or more Google accounts are already available on the phone or already listed by the system account chooser. It must start an interactive user-driven flow that lets the user choose a different account or add an account to Android. Never silently choose an account, replace an account, or add an account to the device.
- When already signed in, show the currently linked account and keep a visible **Switch or add another Google account** action. Also provide sync status, manual sync when available, and sign-out.
- Use the supported Google account chooser/credential flow. If its system UI does not expose an add-account route in a given state, the explicit in-app add-account action must provide the supported Android route to add one. Cancellation must return safely to GPS Bahar without changing the current account.
- Google sign-in is for identity only. Do not request Gmail, Google Drive, contacts, or other unrelated scopes. Showing the account name, email, and provider avatar does not grant access to mailbox or Drive content.

### Local-first data and approved sync scope
- Keep the existing local JSON persistence and its behavior as the immediate source of app data. Do not replace it with Firestore or make network access a prerequisite for reading or writing local data.
- The current local files are `gps_bahar_points.json`, `gps_bahar_tracks.json`, `gps_bahar_tracks.json.active`, and `gps_bahar_settings.json`. Inspect their current models and services before implementing synchronization.
- The approved cloud-sync scope is saved waypoints and their selected GOTO destination, completed/saved tracks after the user stops and saves them, and persisted app preferences (language, units, coordinate format, brightness, compass style, and the four compass fields).
- Do not upload live GPS position, speed, COG/heading, accuracy, satellite count, transient sensor readings, or individual samples from an active track recording. Keep active-track recording and crash recovery local; synchronize the completed track after it is saved.
- Write changes locally first. Queue cloud work separately and retry when connectivity returns. A cloud error, authentication expiry, slow network, or offline state must never freeze GPS, compass, map, waypoint saving, track recording, or navigation between pages.
- Make the first-sync scope clear to the user before uploading saved location/track data. Keep sync state and errors understandable and localizable in Arabic and English.

### Account isolation, merge, and deletion safety
- Store cloud data under the authenticated Firebase UID and enforce ownership with Firestore Security Rules. A user must not be able to read or write another UID's records.
- On the first link to an account, reconcile local-only data with that account's cloud data; do not blindly replace either side or discard existing records.
- When the active Google UID changes, never upload records known to belong to a different account into the newly selected account automatically. Keep per-account sync provenance and ask before importing genuinely device-only records into a different account. Do not silently mix two people's waypoint or track histories.
- Use stable record IDs, schema/version metadata, update timestamps, and deletion tombstones or an equivalent safe deletion mechanism. Resolve conflicts per record; do not store all waypoints or all tracks in one large last-write-wins document.
- Signing out must not delete cloud data or any local files. A user can continue using GPS Bahar locally after sign-out. Account switching must not erase the previous account's cloud records.
- Validate imported coordinates, timestamps, model versions, and payload sizes before accepting cloud data. Keep long tracks in bounded documents/chunks rather than assuming an entire track always fits in one Firestore document.

### Implementation and verification restrictions
- The intended services are Firebase Authentication with Google as the provider and Cloud Firestore for per-user data, unless the owner explicitly approves a different backend.
- Do not invent Firebase project identifiers, OAuth client IDs, SHA fingerprints, Firebase options, or configuration files. Obtain the owner's real Firebase project configuration before claiming end-to-end authentication or synchronization works.
- This repository generates its Android project in GitHub Actions. Any required Google Services/Firebase Android configuration must be integrated with that actual workflow; do not rely on an untracked local generated Android folder.
- Verify every package version against the repository's configured Flutter 3.50.4 / Dart 3.14.4, AGP 9.5.3, Gradle 9.9.4, and Java 17 toolchain; confirm a successful CI build before treating it as the verified baseline. Do not upgrade Flutter, Gradle, or the build workflow as an unapproved side effect.
- Add tests for account cancellation, explicit add-account availability, local-first writes, first-sync merging, UID switching/isolation, conflict/deletion handling, offline retry, and ensuring live GPS/active-track samples are not uploaded.
- Do not describe this feature as implemented until real Firebase configuration, Android account selection, Firestore Security Rules, CI build, automated tests, and on-device sign-in/sync/offline/account-switch checks have all been verified.

## 13. Performance, resource use, and maintainability

- Read `PERFORMANCE_ROADMAP.md` before performance, battery, memory, rendering, storage, or broad code-organization work.
- Treat that roadmap as the live backlog. Whenever an item is implemented, update its status in the same change with the date, exact files changed, tests/CI evidence, and measured device results when available. Never leave a completed item marked as pending, and never mark an item fully verified based on code inspection or CI alone.
- Distinguish **implemented**, **CI-verified**, and **real-device-verified**. State explicitly which level has been reached.
- Prioritize navigation correctness, GPS accuracy, track-point integrity, crash recovery, offline local operation, and battery safety over raw speed.
- Do not lower GPS accuracy, increase the movement filter, reduce track sampling, or delay durable writes merely to improve benchmark numbers. Any adaptive GPS policy requires a separately tested operating-state design and real-device measurements.
- Keep high-frequency GPS updates from rebuilding unrelated screen sections. Split rebuild boundaries only after tracing the current stream/state ownership; maintain one authoritative GPS stream and one source of truth for navigation values.
- Cache expensive derived map geometry (especially saved-track polylines) and recompute it only when its source track changes, not on every live position update.
- Avoid copying the complete active-track point list for every accepted GPS sample. Preserve safe immutable snapshots at UI boundaries and verify long-track behavior.
- Any batching of active-track writes must have a bounded loss window, periodic durable flush, and explicit flush on pause, stop, and disposal. Crash recovery and point integrity must pass tests before such batching is accepted.
- Avoid loading large active-track logs into multiple full-size intermediate lists when a streaming parser can be used safely.
- Keep cloud synchronization out of the live GPS/rendering path. Sync only approved saved data, do not upload live GPS or an active recording, and avoid reprocessing unchanged historical records.
- Profile in Flutter Profile mode on representative Android hardware before and after performance changes. Record frame timing, CPU, memory, battery observations, and track size; do not invent improvements or quote unmeasured percentages.
- Do not add performance/state-management packages or reorganize the repository broadly without a demonstrated bottleneck and an owner-approved, incremental plan.
- Preserve the existing visual identity and all approved navigation behavior during performance work. Do not mix optimization with UI redesign.
- See `PERFORMANCE_ROADMAP.md` for the current audit baseline, ordered backlog, proposed gradual structure, and completion record.

## 14. MapLibre and Open Waters marine map migration

Before changing the map engine, map tiles/styles, marine overlays, or offline map storage, read **[MAPLIBRE_MIGRATION_PLAN.md](MAPLIBRE_MIGRATION_PLAN.md)** in full.

The plan is an approved migration direction, not proof of implementation. Until the owner approves and the acceptance checks pass:
- Keep the current `flutter_map` screen and dependencies working. Do not replace or remove them as part of an unrelated change.
- Change only the map-rendering/integration layer. Preserve the existing GPS stream, COG semantics, waypoint/GOTO state, track recording and JSON/JSONL formats, settings, synchronization, UI layout, Arabic/English behavior, and all map interactions.
- Do not create a second GPS stream inside MapLibre. `HomeController` and `GpsService` remain the single source of live GPS and navigation values.
- Preserve boat/destination markers, waypoint details, long-press MARK, the rule that an ordinary map tap does not set GOTO, straight-line GOTO overlay, active/saved track lines, track colors, gaps, endpoint markers, and tap callbacks.
- Verify the chosen MapLibre package against the repository's actual Flutter/Dart/Java/Gradle/Android toolchain and CI. The owner has approved the dedicated Flutter/Android toolchain upgrade in the current migration work. Do not make additional toolchain changes as an incidental side effect; any further version change requires a separate compatibility review and approval.
- Do not assume `flutter_map_cache` can serve MapLibre. Keep current cache behavior until a MapLibre-compatible cache/PMTiles/MBTiles strategy is implemented and tested.
- Treat Open Waters Seamap/Seascape as auxiliary map data, not official navigation charts. Do not invent bathymetry, depth labels, coverage, datum, buoy locations, or offline availability.
- Keep all required upstream attribution visible. Review CC BY 4.0, ODbL, OpenStreetMap and individual source terms; do not claim that every source is CC BY 4.0 exclusively.
- Do not claim that numeric contour labels, high-resolution Morocco coverage, safe routing, or full offline maps work until demonstrated on the actual target area/device and documented.
- Run the focused tests, `flutter analyze`, `flutter test`, Android Release CI build, and real-device regression checks described in the plan before making MapLibre the default or deleting the old engine.

The detailed phases, source/license cautions, current baseline, and acceptance checklist in `MAPLIBRE_MIGRATION_PLAN.md` are the source of truth for this migration.
