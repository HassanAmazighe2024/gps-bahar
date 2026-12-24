# GPS Bahar — Architecture and Current Implementation

> Refactor status snapshot for branch `refactor/ui-screen-extraction`, updated on 2026-12-24. This branch has not been merged into `main`; verify the branch's latest commit before relying on this snapshot. This document distinguishes the code that exists today from the owner's approved target design. Re-check the files and latest commit before relying on this snapshot.

## 1. Purpose

GPS Bahar is an early Flutter application for viewing the phone's GPS position, speed and course, displaying an online map, and marking a starting point or fishing points. It is intended to evolve into a simple marine-oriented tool for fishers.

It is not currently a certified navigation system, does not calculate a safe route, and must not be used as the sole source for navigation or safety decisions at sea.

## 2. Verified repository structure

The repository is deliberately small at this stage:

| Path | Current responsibility |
|---|---|
| `lib/main.dart` | App startup, top-level Flutter/platform error handlers, and `GpsBaharApp`. |
| `lib/pages/home_page.dart` | `HomePage`, GPS permission/stream lifecycle, in-memory state, destination/point actions, and screen selection. |
| `lib/pages/compass_page.dart` | Compass screen layout and callbacks. |
| `lib/pages/map_page.dart` | Map screen, tiles, markers, destination line, and map information panel placement. |
| `lib/widgets/compass_widget.dart` | Responsive compass drawing and `CompassPainter`. |
| `lib/widgets/data_box.dart` | Reusable configurable compass data box. |
| `lib/widgets/map_info_panel.dart` | Map speed/distance/ETA/direction information panel. |
| `lib/widgets/map_controls.dart` | Map floating action buttons. |
| `pubspec.yaml` | Flutter/Dart constraints and package dependencies. |
| `.github/workflows/build.yml` | Android Release APK build in GitHub Actions. |
| `README.md` | User-facing project overview and build instructions. |
| `DEVELOPMENT_HISTORY.md` | Detailed historical notes, previous build failures/fixes, current known limitations, and approved product requirements. |
| `AGENTS.md` | Mandatory instructions for AI agents and contributors. |
| `DEVELOPMENT_RULES.md` | Required development and verification workflow. |
| `ARCHITECTURE.md` | This architecture snapshot. |
| `CHANGELOG.md` | Concise dated change log. |

The repository does not contain a `test/` directory, a committed `android/` directory, or an assets directory. It has a few placeholder files under `lib/models/`, `lib/services/`, `lib/utils/`, and secondary pages, but those files do not yet form an implemented model/service/state-management layer. Do not treat placeholder files as working features.

## 3. Dependencies and toolchain

The current `pubspec.yaml` declares:

| Dependency | Use in the current code |
|---|---|
| Flutter SDK | Application UI and runtime. |
| `geolocator: ^11.0.0` | Location service checks, permission requests, and GPS position stream. |
| `flutter_map: ^6.0.0` | Online tiled map, markers, and straight-line overlay. |
| `latlong2: ^0.9.0` | Latitude/longitude coordinate objects. |

The Dart SDK constraint is `>=3.0.0 <4.0.0`. The current GitHub Actions workflow uses Flutter 3.27.4 stable and Java 17. Verify the actual workflow and lockfile state before changing dependencies or tool versions.

## 4. Current runtime structure

### App entry and navigation

- `main()` starts `GpsBaharApp`.
- `GpsBaharApp` creates a `MaterialApp` and opens `HomePage`.
- `HomePage` is a single `StatefulWidget` implemented in `lib/pages/home_page.dart`; `_HomePageState` remains the owner of GPS lifecycle and in-memory application state.
- Navigation between the Compass and Map page widgets is controlled by the boolean `_showCompass` in `_HomePageState`.
- `lib/main.dart` only starts the application and installs top-level Flutter/platform error handlers.
- The Compass and Map page widgets receive their values and callbacks from `HomePage`; they do not own a second GPS stream or duplicate source of truth.
- Reusable visual components are implemented in `lib/widgets/` and preserve the existing layout and interaction callbacks.
- Only the active page body is built: Compass or Map. One `MapController` is owned by `_HomePageState` and passed to `MapPage`; the current `_openMap()` only changes the active page flag and does not recreate the controller.
- The current code therefore has two visible page bodies (Compass and Map). The approved three-page target (Satellites, Map, Compass) is not yet fully implemented.

### Current state held by `_HomePageState`

The main in-memory state includes:
- `currentPos`: most recently accepted GPS coordinates.
- `startPos`: starting coordinate selected during the current app session.
- `points`: a list of map markers for the start and manually marked fishing points.
- `speed`: current speed converted from metres per second to kilometres per hour.
- `heading`: value received from the GPS position's heading field, normalized to 0–359 degrees.
- `distanceToStart`: distance from the latest position to `startPos`, in metres.
- `_fields` and `_options`: labels shown in the four compass data boxes and the current choices offered by the UI.
- `mapController`: controller used to move the map.

These values are held in widget state, not in a persistent local database. Closing or restarting the app can lose the start point and markers.

### GPS data flow

1. `initState()` calls `_startGps()`.
2. `_startGps()` checks whether the device location service is enabled.
3. It checks/request location permission and returns when permission is denied or permanently denied.
4. It listens to `Geolocator.getPositionStream()` with best accuracy and a 5-metre distance filter.
5. Valid latitude/longitude readings update `currentPos`.
6. Speed is converted from metres per second to km/h for internal state; the compass display converts that value to knots.
7. The GPS heading value updates `heading` when it is finite and non-negative.
8. If a start point exists, the code recalculates distance to that start point using `Geolocator.distanceBetween()`.
9. The UI rebuilds from the updated state.

Observed limitations in the current implementation:
- The GPS stream subscription is retained by the home-page State and cancelled in `dispose()`.
- The State observes app lifecycle resume and attempts to start GPS again if no subscription is active.
- On app resume, the compass body is recreated using a lifecycle render key while GPS and waypoint state remain in `HomePage`; this is a rendering recovery attempt, not a confirmed fix for Android surface/GPU failures.
- GPS resume waits for the previous stream cancellation before starting a fresh stream. Stream callbacks and startup errors are ignored when they belong to an invalidated lifecycle generation.
- Permission/service failures currently leave the position unavailable; stream errors are written to the debug log and do not yet have a dedicated user-facing status.
- The current code does not provide a dedicated satellite-status page or verified satellite count/accuracy display.
- GPS course is not a dedicated magnetic heading sensor. The dialog labels it as GPS COG; do not rename it HDG.

### Current compass screen

- Four data boxes are created from `_fields`; long-pressing a box opens the chooser for that box only.
- The default labels are speed, distance, time, and direction.
- Speed is shown in knots; distance is currently measured from the current position to `startPos`, not to an independently selected GOTO waypoint.
- The time value is estimated from the distance to the start and current speed. It is shown as unavailable when the required start/speed conditions are not met.
- Latitude and longitude are available as alternate fields.
- Height and depth are listed as choices but the current value function returns an unavailable placeholder for both.
- `CompassPainter` draws a circular dial with N/E/S/W, degree ticks, and a filled triangular pointer.

The owner's approved future requirement is to preserve four independently configurable fields and use the selected GOTO destination for distance/ETA. Do not claim that behavior is already implemented.

### Current map screen

- `FlutterMap` displays OpenStreetMap tiles from `tile.openstreetmap.org`.
- The tile layer requires network access to load uncached tiles; the current code does not implement an offline chart or tile-download system.
- The map shows the current position marker when a GPS reading is available.
- The `points` list supplies the start and manually marked fishing-point markers.
- When both start and current position exist, a straight red polyline is drawn between them.
- The “return to start” action moves the map camera to the start coordinate. It does not calculate a route.

### Current point actions

- `_setStart()` stores the current position as `startPos` and adds a flag marker.
- `_addPoint()` adds a marker for the current position.
- These actions operate on in-memory values and do not provide full named waypoint management or durable persistence.

## 5. Current versus approved target

| Area | Verified current implementation | Approved target / not yet confirmed as implemented |
|---|---|---|
| Main pages | Compass and Map page bodies | Satellites, Map, Compass |
| Menus | Basic bottom-sheet menu and simple actions | Waypoints, Tracks, Setup |
| Compass fields | Four independently changeable field labels in current screen | Four independently configurable fields backed by the selected GOTO destination and accurate data sources |
| Direction | GPS position heading value | Explicit COG/HDG distinction; HDG only with a real heading source |
| Waypoints | Start/fishing markers in memory | Named, editable, saved locations and one selected GOTO destination |
| Tracks | No complete track recording/persistence workflow | Start/stop/save/list/view/delete recorded GPS tracks |
| Setup | No complete persisted settings screen | Arabic/French/English, knots, brightness, and saved field configuration |
| Maps | Online OpenStreetMap tiles | Properly sourced marine chart data and a separately designed offline solution if licensed/available |
| Safety routing | No safe route calculation | Do not promise safe routing unless separately engineered and validated |

Explicitly excluded by the owner: Routes, Meter, Highway, and Track Back.

## 6. Data and safety constraints

- Coordinates use latitude and longitude; validate them before display, storage, export, or calculations.
- Keep units explicit: metres, kilometres per hour, knots, nautical miles, and degrees must not be mixed.
- An ETA/TTG is only an estimate and must use a real selected destination and valid speed. Do not calculate it from the start point unless that is explicitly the selected destination.
- A GPS course value is not proof of the boat's bow heading.
- OpenStreetMap street/map tiles must not be represented as official nautical charts or bathymetry.
- A straight line between two coordinates is only a visual reference; it does not avoid land, reefs, hazards, traffic, weather, or restricted zones.
- Do not invent depth, satellite count, GPS accuracy, or marine objects not present in the data.

## 7. Build workflow

The current `.github/workflows/build.yml`:
1. Checks out the repository.
2. Sets up Java 17.
3. Installs Flutter 3.27.4 stable.
4. Temporarily saves `lib/main.dart` and `pubspec.yaml`.
5. Runs `flutter create --platforms=android --org=com.bahar.gps --project-name=gps_bahar --overwrite .`.
6. Restores the saved Dart entry file and package manifest.
7. Runs a Python step that adds foreground coarse/fine location permissions and inserts the Android application metadata `io.flutter.embedding.android.EnableImpeller=false` into the newly generated `AndroidManifest.xml`.
8. Runs `flutter pub get`.
9. Runs `flutter build apk --release`.
10. Uploads `build/app/outputs/flutter-apk/app-release.apk` as the `gps-bahar-apk` artifact.

Because Android project files are regenerated in CI, Android-specific settings must be inserted by the workflow after `flutter create`. The Impeller setting is deliberately injected at this point so every CI-generated Android manifest receives it; do not rely on a hand-edited generated manifest that is not preserved in the repository.

## 9. Android rendering issue: Impeller workaround — 2026-12-24

- The owner reported a solid black portion of the screen and rendering problems around app resume and opening/closing UI overlays.
- Removing `CompassPainter`/`CustomPaint` temporarily did not remove the black area on the owner's device; the custom compass painter was therefore not the cause of that observed symptom.
- The owner confirmed that the black-screen problem disappeared after disabling Flutter's Impeller renderer for Android.
- The CI workflow implements this by inserting `<meta-data android:name="io.flutter.embedding.android.EnableImpeller" android:value="false" />` inside the generated application's `<application>` element.
- This is a device-confirmed workaround for the reported problem, not a guarantee about every Android GPU/device. If the symptom returns, capture Android logcat and verify that the generated manifest still contains the metadata.
- The application code still contains its normal dialog/bottom-sheet navigation. Replacing all dialogs with custom in-page overlays is not the recorded final fix.

For the chronological investigation and test distinctions, see [ANDROID_RENDERING_FIX.md](ANDROID_RENDERING_FIX.md) and [DEVELOPMENT_HISTORY.md](DEVELOPMENT_HISTORY.md).

## 8. Suggested future code organization

The current Compass and Map views now live in `lib/pages/`, and their reusable presentation components live in `lib/widgets/`. Do not create additional screens or fill placeholder services with stubs merely to complete a folder tree. Add future Waypoints, Tracks, Setup, models, or services only when implementing the corresponding approved functionality.
- `lib/screens/` for Satellites, Map, and Compass screens.
- `lib/widgets/` for reusable data boxes and compass drawing.
- `lib/services/` for GPS stream lifecycle and storage integration.
- `lib/models/` for waypoint and track data.
- `lib/repositories/` for persistence and import/export.
- `test/` for unit and widget tests.

Only create the folders/files needed by an approved feature. Keep each refactor behavior-preserving and independently verifiable.


## Follow-up: GPS permission and responsive Compass — 2026-12-24

- GPS startup requests/checks runtime permission before checking whether Android location services are enabled. The Compass GPS status surface reports permission/service/waiting/connected/error states and provides a settings shortcut.
- The Android project is generated in CI. The build workflow now inserts foreground coarse and fine location permissions into the generated manifest after `flutter create` and before `flutter pub get`/build.
- Compass layout uses available height from `LayoutBuilder` for the title, data fields, button height and spacing. The compass drawing is constrained to a square using the smaller available width/height; text can shrink within its allocated box.
- These are code-level changes; device rendering and permission-prompt behavior still require APK installation and real-device verification.


## Navigation destination and lifecycle diagnostics — 2026-12-24

- GPS COG remains the movement direction.
- A separate destination waypoint can be selected by tapping the map or choosing a saved point. Distance is calculated geodesically from current GPS position; ETA uses current GPS speed over ground and is an estimate, not a route-aware prediction.
- GPS stream is cancelled while app is inactive/hidden/paused/detached and restarted on resume.
- The complete compass body is recreated with a lifecycle key on resume; CompassPainter.shouldRepaint compares heading and is already implemented correctly.
- Flutter framework/platform errors are logged for Android logcat. This does not itself fix Android surface/texture loss; device logs are required if black screen persists.


## GPS lifecycle race guard — 2026-12-24

- GPS startup now captures a lifecycle generation before asynchronous permission and location-service checks.
- Pausing the app invalidates older startup attempts; an outdated attempt cannot attach a new position stream after the app has gone inactive.
- If a pause/resume transition invalidates an in-flight startup, startup is retried after that attempt finishes.
- Stream error/completion clears the retained subscription reference so a later user retry or app resume can start a fresh stream.
- The OpenStreetMap tile layer uses the generated Android application ID `com.bahar.gps.gps_bahar` as its package identifier.
- This reduces lifecycle races and corrects map client identification; it does not establish the root cause of the reported black rendering area or repair DNS/network failures.

## UI screen extraction — 2026-12-24

- Moved the app's stateful HomePage and its existing GPS permission, stream, lifecycle, point, and destination logic from lib/main.dart to lib/pages/home_page.dart.
- Reduced lib/main.dart to app startup, error reporting, and GpsBaharApp.
- Implemented CompassPage and MapPage by extracting the existing screen layouts without adding screens or changing the navigation model.
- Extracted the existing compass painter into CompassWidget, and implemented the existing data box, map information panel, and map action buttons as reusable widgets.
- The same widget state remains the source of truth. The GPS stream is not duplicated, the current in-memory List<Marker> is unchanged, and no persistence or new Waypoint/Tracks/Setup behavior was introduced.
- No package dependency or Android workflow change was made. The CI step that inserts io.flutter.embedding.android.EnableImpeller=false remains unchanged.
- Validation limitation: Flutter/Dart SDKs were not available in the editing environment, so dart format, flutter analyze, tests, and a local APK build were not run. The existing main branch CI run is not evidence that this refactor builds.
