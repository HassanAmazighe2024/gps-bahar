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

- Follow the Dart and Flutter versions and dependency constraints currently declared or used by CI. The documented successful Android workflow uses Flutter 3.27.4 stable and Java 17; verify the workflow before changing these.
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

The current workflow is `.github/workflows/build.yml`. It uses Java 17 and Flutter 3.27.4 stable, runs `flutter pub get`, builds `flutter build apk --release`, and uploads `gps-bahar-apk`.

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
