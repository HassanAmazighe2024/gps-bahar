# GPS Bahar — Development Rules

This document defines the required process for every code or configuration change. Read it together with `AGENTS.md`, `ARCHITECTURE.md`, and `DEVELOPMENT_HISTORY.md`.

## 1. Before editing

1. Confirm the repository, current branch, latest commit, and working-tree status.
2. Read the current versions of `AGENTS.md`, `ARCHITECTURE.md`, `DEVELOPMENT_HISTORY.md`, `README.md`, and `pubspec.yaml`.
3. Inspect the exact screen, widget, service, model, or workflow being changed. Follow all callers and data dependencies that can be affected.
4. Read the latest relevant GitHub Actions result and workflow configuration when the task affects builds, dependencies, Android, or release output.
5. Compare the code to the documented requirement. Identify what is already implemented, what is missing, and what is merely a proposal.
6. State the smallest intended change before making it. Do not begin a broad redesign when the request is a local fix.

Never assume an old commit, screenshot, generated build, or history entry describes the current code. Verify it.

## 2. Scope control

- Implement only what the owner asked for.
- Do not change the style, color palette, component placement, text direction, dimensions, navigation, or interaction pattern during a bug fix unless the owner requested a design change.
- Do not remove a working feature to make a new feature easier.
- Do not replace `lib/main.dart` or another whole file when a targeted edit is sufficient.
- Do not perform drive-by refactoring, dependency upgrades, renaming, or formatting of untouched files.
- Keep changes small enough that their purpose can be explained and reviewed.
- If a requested change has a necessary side effect, explain it and keep it limited to that side effect.


### Visual identity and multilingual directionality

Supported languages are Arabic and English only; Arabic is the primary/default language. Do not introduce any additional locale without explicit approval.

- Preserve the existing visual identity unless the owner explicitly requests a design change: colors/theme, fonts and weights, text sizes, component dimensions, padding, margins, spacing, borders, corner radii, shadows, alignment, placement, icon styling, navigation, and interaction patterns must remain unchanged.
- Localization and RTL corrections must not become redesigns. Make only the smallest necessary directionality change.
- Treat text direction and control/layout direction as separate properties. Arabic labels and prose are RTL; technical values, coordinates, numeric readings, units, and identifiers are LTR where appropriate.
- Keep control rows, button groups, and navigation/control sequences LTR in their established order even when Arabic is selected. Scope Directionality to individual text or component regions; never force a blanket app-wide LTR/RTL direction.
- Keep Western digits `0–9` in Arabic and English. Do not switch to Arabic-Indic digits unless explicitly requested by the owner.
- A directionality change must not alter control order, labels, dimensions, spacing, colors, or behavior. Add focused widget tests for Arabic text direction and LTR control order when affected.
- Never invent GPS coordinates, satellite counts, accuracy, fix state, heading, speed, or other sensor data. Display an unavailable placeholder when a real valid reading is not available.

## 3. Flutter and Dart code quality

- Follow the existing Dart style and the Flutter/Dart versions used by the repository.
- Format changed Dart files with `dart format`.
- Keep widgets focused and avoid putting unrelated business logic in `build()`.
- Do not add a state-management package or architecture layer without a concrete need.
- Keep state ownership clear. Avoid duplicate sources of truth for the same GPS value.
- Handle asynchronous callbacks safely. After an `await`, check whether the State is still mounted before calling `setState` or using its context.
- Store stream subscriptions and cancel them in `dispose()` when owned by a widget State.
- Handle location-service disabled, denied permission, permanently denied permission, stream errors, and unavailable/stale GPS readings explicitly.
- Avoid empty catch blocks and silent exception swallowing. Report errors in a useful but non-sensitive way and keep the app usable where possible.
- Validate numeric values with finite/range checks before calculations.
- Avoid unnecessary rebuilds and avoid mutating collections in ways that bypass the intended state update.

## 4. GPS, direction, time, and units

- Treat latitude/longitude as coordinates, not arbitrary numbers. Validate legal ranges.
- Geolocator speed is supplied in metres per second. Convert explicitly before presenting it in km/h or knots.
- One knot is one nautical mile per hour. Use explicit conversions; do not mix km, m, nm, km/h, and kn.
- GPS Position.heading is the sole approved source for the compass course (COG); it is not the bow direction (HDG).
- Do not use the phone magnetometer, gyroscope, or true_compass as a heading fallback.
- Keep the last valid COG displayed during stationary periods and brief GPS dropouts; update it when a new valid moving-course reading arrives. Never fabricate a new heading.
- Request frequent location updates with the smallest practical movement filter; on Android use a one-second interval where supported. The device/provider still controls the actual delivered cadence.
- If the active location stream ends unexpectedly or reports an error, retry it automatically while the app is active; cancel retry timers when the app pauses or is disposed.
- Do not add a horizontal heading tape. The compass rose itself rotates from GPS COG; the existing large centre triangle remains the destination pointer.
- Preserve the existing screen design exactly: do not change colours, opacity/transparency, fonts, sizes, spacing, dimensions, or existing component placement. Do not add a horizontal heading tape.
- Distance and ETA must refer to the currently selected destination. A start point is not automatically a destination.
- ETA/TTG requires a valid destination and a defensible speed estimate. At zero speed or invalid speed, show an unavailable state rather than a misleading time.
- Do not infer satellite count, fix quality, altitude, depth, or sensor availability from data that is not actually supplied.

## 5. Approved UX and functional boundaries

Keep the target structure to three main screens: Satellites, Map, Compass; and three secondary menus: Waypoints, Tracks, Setup.

Compass:
- Keep exactly four information boxes above the compass.
- Each box must be configured independently.
- Default choices are speed, distance, time to destination, and direction.
- Offer a selectable `الوجهة` (Target bearing) field with a navigation icon. Its value is the GPS bearing from the current position to the selected GOTO waypoint, in degrees; show `—` when either position or destination is unavailable.
- The compass pointer is a large filled triangle with a soft visual treatment.
- Keep N/E/S/W and degree markings legible and uncluttered.

Waypoints:
- Support individual named locations and one selected GOTO destination.
- Do not turn this into a Routes builder.

Tracks:
- Recording, stopping, saving, listing/viewing, and deleting actual recorded GPS tracks only.
- Do not implement Track Back.
- Do not lose a recording merely because the user switches screens.
- Test saved data after app restart before claiming persistence works.

Setup:
- Approved languages: Arabic and English only, with Arabic as the primary/default language. Do not add any additional language without explicit owner approval.
- Other approved settings: speed unit knots, display brightness, and independent compass-field selection.
- Persist and restore settings when implemented.

Do not add Routes, Meter, Highway, or Track Back.

These are requirements for future implementation. They must not be described as present features unless verified in the current code.

## 6. Maps and marine safety

- The default `main` baseline used online OpenStreetMap tiles. The experimental MapLibre branch renders Open Waters Seamap through a hybrid `MapLibreLayer`; it is still online and is not a certified chart.
- MapLibre 0.5 requires Android 7.0 / API 24 and OpenGL ES 3.0. Do not merge the API 23 to 24 minimum-SDK change without the owner's acceptance of dropping Android 6.0 support.
- Do not describe OSM, Seamap, or any unverified style as an official marine chart.
- Do not invent bathymetry, depths, buoys, harbours, restricted zones, or hazard layers.
- A straight polyline is not a navigable route and does not avoid hazards.
- Before adding any nautical data, record its source, licence/usage restrictions, geographic coverage, update date, and known gaps.
- Do not imply that this prototype guarantees safe navigation or replaces approved charts and marine equipment.

## 7. Dependencies and Android build

Before changing a dependency:
1. Explain why the current packages cannot meet the requirement.
2. Check compatibility with the current Dart/Flutter constraints.
3. Make the smallest pubspec change.
4. Run `flutter pub get`.
5. Run analysis, relevant tests, and the Android release build.
6. Inspect lockfile and dependency changes; avoid unrelated upgrades.

The toolchain-upgrade branch configures Flutter 3.50.4 / Dart 3.14.4, Java 17, AGP 9.5.3, Gradle 9.9.4, and KGP 2.4.20. The MapLibre migration branch adds `maplibre ^0.5.0` and `flutter_map_maplibre ^0.2.0`, upgrades `flutter_map` to ^8.4.0, and raises minSdk to 24 (Android 7.0) because that MapLibre release requires it. The current CI regenerates the Android project with `flutter create --overwrite` and restores only `lib/main.dart` and `pubspec.yaml`; any Android-specific change must be made persistent in the workflow and validated by CI. Do not merge the minSdk change without accepting the loss of Android 6.0 support, and do not claim the migration is complete until CI and real-device checks pass.

## 8. Verification checklist

Run the checks that are available in the active environment:

- [ ] `dart format` on changed Dart files.
- [ ] `flutter pub get` if package metadata changed.
- [ ] `flutter analyze`.
- [ ] Relevant unit/widget tests; add tests for new calculations and state behavior where practical.
- [ ] `flutter build apk --release` for Android changes or release readiness.
- [ ] `git diff --check`.
- [ ] Review the complete diff and changed-file list.
- [ ] Confirm no secrets, generated output, or unrelated files were included.
- [ ] Confirm any claimed CI build by checking the actual GitHub Actions run and artifact.

If a command cannot be run because Flutter/Android tooling or the project checkout is unavailable, state that explicitly. Never convert “not run” into “passed”. If the repository has no tests, state that and do not invent a passing test result.

## 9. Debugging and bug fixes

When the user reports a blank screen, black screen, disappearing widget, crash, or broken control:
1. Reproduce or inspect the exact current code path and capture the actual error/log when available.
2. Check widget lifecycle, async callbacks, stream listeners, null/invalid data, layout constraints, and navigation state.
3. Identify the root cause before changing the visual design.
4. Fix the root cause with the smallest safe patch.
5. Verify the affected flow and the overall app build.
6. Confirm that unrelated screens and styling remain unchanged.

Do not guess at a fix by deleting widgets, replacing the whole screen, or switching the theme.

## 10. Review, commits, and documentation

Before a commit:
- Review the entire diff, not just the intended lines.
- Check for unintended UI, dependency, generated-file, or configuration changes.
- Ensure code and documentation tell the same truth.

Update:
- `CHANGELOG.md` for meaningful functional, technical, or documentation changes.
- `DEVELOPMENT_HISTORY.md` when a new issue, root cause, fix, verified build, architectural decision, or owner-approved requirement needs a permanent historical record.
- `ARCHITECTURE.md` when the real structure or data flow changes.
- `README.md` when user-facing setup, purpose, or build instructions change.

Keep old history. Append a dated entry rather than rewriting the past. A successful build does not prove that the app has been field-tested or is safe for navigation.

## 11. Localization acceptance checklist

- [ ] The application supports Arabic (`ar`) and English (`en`) only; Arabic is the primary/default locale.
- [ ] All visible strings—including controls, dialogs, errors, empty states, status text, and accessibility labels—have both Arabic and English translations.
- [ ] Arabic text is RTL; English text is LTR.
- [ ] Control rows, button groups, action icons, and navigation sequences retain their established LTR order in both languages.
- [ ] Western digits `0–9` remain unchanged in both locales. Coordinates, numeric readings, units, and identifiers are explicitly LTR where appropriate.
- [ ] Switching language and restoring the selected language after restart work correctly, if language selection is implemented.
- [ ] Focused widget tests verify Arabic RTL text, LTR control order, English LTR text, and Western digits.
- [ ] Localization has not altered the approved visual identity, spacing, sizing, component order, navigation, or behavior.
- [ ] No unsupported locale, untranslated key, or mixed-language screen remains.

A localization task is not complete merely because locale files exist or the app compiles. Verify actual rendered screens and language switching.

## 12. Optional Google account and sync acceptance checklist

- [ ] The user can run all existing GPS Bahar features without an account and without internet access.
- [ ] Account management opens only when the user taps the existing GPS-bar avatar; there is no startup login prompt or account-required gate.
- [ ] The signed-out account sheet presents Google sign-in and a separate **Add another Google account** action.
- [ ] **Add another Google account** remains visible even when Google accounts already exist on the phone or are returned by the account chooser.
- [ ] The add/switch action is interactive: the user chooses the account or explicitly adds one through Android. No account is silently selected, added, or replaced. Cancelling leaves the active account and local data unchanged.
- [ ] When connected, the UI identifies the linked account and offers an add/switch account action, sync status, manual sync (when implemented), and sign-out.
- [ ] The shared GPS-bar avatar keeps its existing visual dimensions, spacing, color, and position.
- [ ] Local files and current services remain authoritative for immediate app behavior: points, completed tracks, active-track recovery, and app settings are not replaced by a remote-only store.
- [ ] Only saved waypoints/GOTO selection, completed tracks, and persisted preferences are synchronized. Live GPS readings and samples from an active recording remain local.
- [ ] First sync merges local-only and cloud records safely. Switching UID never silently transfers another account's records; device-only records require an explicit import decision.
- [ ] Cloud records are isolated by Firebase UID with deployed/tested Firestore Security Rules. Stable IDs, per-record conflict handling, schema versioning, and deletion propagation are tested.
- [ ] Local writes and navigation continue during offline operation. Pending changes retry after reconnection; authentication/network failures do not interrupt GPS or track recording.
- [ ] Sign-out preserves both local files and cloud records.
- [ ] Every new visible string is translated in Arabic and English and follows existing RTL text/LTR control-order rules.
- [ ] Firebase configuration and Android CI generation are handled without committing secrets or relying on untracked generated files.
- [ ] Package/toolchain compatibility is verified against the repository's actual Flutter/Dart versions before changing dependencies.
- [ ] Tests cover cancellation, add-account availability, merging, account switching, isolation, deletion/conflicts, offline retry, and exclusion of live GPS data.
- [ ] CI build/analyze/tests and real-device sign-in, account-add/switch, sync, offline, and sign-out checks pass before the feature is called complete.

A Firebase package compiling successfully is not evidence that OAuth, account selection, Firestore rules, cross-device synchronization, or offline recovery works.

## 13. Performance and maintainability workflow

Before an optimization or structural cleanup:
1. Read `PERFORMANCE_ROADMAP.md` and inspect the current implementation again; the roadmap is a dated audit baseline, not a substitute for source inspection.
2. Identify the measured or code-proven bottleneck and the smallest safe change. Do not optimize based only on intuition.
3. Record the intended item and acceptance checks in the roadmap before implementation when the work is not already listed.
4. Keep GPS data flow and navigation state single-owned. A screen must not open a second location stream just to simplify rendering.
5. Separate fast-changing values (position, course, accuracy, satellite count) from widgets that do not need those values. Prefer narrow rebuild boundaries over rebuilding a complete page.
6. Reuse prepared map geometry and avoid recalculating saved-track polylines when only the live boat marker changes.
7. For active track recording, avoid an O(n) full-list copy on every accepted GPS sample. Any data-structure change must preserve ordered samples, timestamps, accuracy filtering, crash recovery, and safe UI snapshots.
8. Treat storage durability as a navigation-data requirement. If writes are batched, set a bounded flush interval and flush on app pause, recording stop, and disposal; test simulated interruption and restoration before accepting the change.
9. For large active logs, prefer bounded/streaming reads over loading several copies of the entire file into memory.
10. Tune GPS cadence or accuracy only after measuring real-device CPU/battery behavior. Never trade away useful location precision or track fidelity without explicit owner approval.
11. Keep Firestore/cloud work asynchronous and incremental; local GPS, map, compass, waypoints, and recording must remain usable offline.
12. Run focused tests, `flutter analyze`, the relevant full test suite, and the Android release build when appropriate. Profile the affected screen/track flow on a real Android device when claiming a performance improvement.

### Mandatory roadmap update after every fix

- Update `PERFORMANCE_ROADMAP.md` in the same pull request/commit as each completed optimization or organization item.
- Record the item ID, status, date, summary, changed files, test/CI evidence, and real-device measurements (or explicitly write **not measured / pending**).
- Use these status levels: **Proposed**, **In progress**, **Implemented**, **CI verified**, and **Real-device verified**. Do not skip levels or describe an unmeasured change as a measured speed/battery improvement.
- A performance item is fully complete only when its stated acceptance checks pass. A CI pass is not a real-device performance test.
- Update `CHANGELOG.md` for meaningful improvements. Update `ARCHITECTURE.md` only when the actual code structure/data flow changes; update `DEVELOPMENT_HISTORY.md` for important root causes, decisions, or verified findings.

## 9. MapLibre / Open Waters migration

Read `MAPLIBRE_MIGRATION_PLAN.md` before modifying the map engine, tile providers, marine styles/data, attribution, or offline map storage.

The migration must be incremental and map-layer-only. Preserve the existing GPS stream and calculations, COG meaning, waypoint/GOTO persistence, track recording and JSON/JSONL formats, settings, sync, screen design, controls, and map gestures/callbacks. Do not add a second GPS stream or let MapLibre own navigation/business logic.

Keep `flutter_map` available until MapLibre reaches functional parity and passes CI plus real-Android-device checks. Validate the exact package release against the configured Flutter 3.50.4 / Dart 3.14.4, Java 17, AGP 9.5.3, Gradle 9.9.4, and KGP 2.4.20 CI toolchain before adding it. The owner has approved this dedicated toolchain upgrade; further upgrades to Flutter, Dart, Gradle, Kotlin, Java, AGP, or workflow require a separate compatibility review and approval.

The current `flutter_map_cache` provider is not automatically reusable by MapLibre. Do not remove it until a compatible cache/offline design is implemented and tested. Do not promise labelled depth contours, detailed Morocco bathymetry, complete buoy coverage, or offline regions without direct tests of the intended coast and zoom levels.

Open Waters data is supplementary and explicitly not a replacement for official nautical charts. Preserve all TileJSON/source attribution and review the CC BY 4.0 / ODbL discrepancy and each underlying source's terms before distribution. Follow the complete phases and acceptance checklist in `MAPLIBRE_MIGRATION_PLAN.md`.
