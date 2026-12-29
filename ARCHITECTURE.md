# GPS Bahar — Architecture and Current Implementation

> Verified against the working branch on 2026-12-28. This document distinguishes the code that exists today from the owner's approved target design. Re-check the files and latest commit before relying on this snapshot.

## 1. Purpose

GPS Bahar is an early Flutter application for viewing the phone's GPS position, speed and course, displaying an online map, and marking fishing points or selecting a destination on the map. It is intended to evolve into a simple marine-oriented tool for fishers.

It is not currently a certified navigation system, does not calculate a safe route, and must not be used as the sole source for navigation or safety decisions at sea.

## 2. Verified repository structure

The repository is deliberately small at this stage:

| Path | Current responsibility |
|---|---|
| `lib/main.dart` | App entry point, HomePage, shared GPS/navigation state, direct MENU-to-dashboard navigation, and GOTO routing. |
| `lib/pages/general_page.dart` | General dashboard opened directly from MENU; routes to app sections or back to the live compass/map. |
| `lib/pages/locations_page.dart` | Empty GOTO placeholder page for locations to be added later. |
| `lib/pages/compass_page.dart`, `lib/pages/map_page.dart` | Existing live compass and map screens. |
| `lib/pages/settings_page.dart`, `data_page.dart`, `calendar_page.dart`, `system_info_page.dart` | Separate top-level dashboard sections. |
| `lib/pages/menu_list_page.dart`, `menu_detail_page.dart` | Shared presentation for the secondary section lists and their current placeholder detail pages. |
| `pubspec.yaml` | Flutter/Dart constraints and package dependencies. |
| `.github/workflows/build.yml` | Android Release APK build in GitHub Actions. |
| `README.md` | User-facing project overview and build instructions. |
| `DEVELOPMENT_HISTORY.md` | Detailed historical notes, previous build failures/fixes, current known limitations, and approved product requirements. |
| `AGENTS.md` | Mandatory instructions for AI agents and contributors. |
| `DEVELOPMENT_RULES.md` | Required development and verification workflow. |
| `ARCHITECTURE.md` | This architecture snapshot. |
| `CHANGELOG.md` | Concise dated change log. |

At the time of this inspection, the root listing did not contain a `test/` directory, a committed `android/` directory, an assets directory, or a separate service/model/state-management layer. Do not assume that those paths exist; inspect the current branch before using them.

## 3. Dependencies and toolchain

The current `pubspec.yaml` declares:

| Dependency | Use in the current code |
|---|---|
| Flutter SDK | Application UI and runtime. |
| `geolocator: ^11.0.0` | Location service checks, permission requests, GPS position stream, distance, and initial bearing. |
| `flutter_map: ^6.0.0` | Online tiled map, markers, and straight-line overlay. |
| `latlong2: ^0.9.0` | Latitude/longitude coordinate objects. |
| `heading_sensor: ^0.1.0` | Android phone orientation heading from device rotation-vector / magnetic sensors. |
| `geomag: ^0.3.0` | WMM2025 magnetic declination, used to convert sensor heading to true north. |

The Dart SDK constraint is `>=3.0.0 <4.0.0`. The current GitHub Actions workflow uses Flutter 3.27.4 stable and Java 17. Verify the actual workflow and lockfile state before changing dependencies or tool versions.

## 4. Current runtime structure

### App entry and navigation

- `main()` starts `GpsBaharApp`.
- `GpsBaharApp` creates a `MaterialApp` and opens `HomePage`.
- `HomePage` is a single `StatefulWidget`; most application behavior currently lives in `_HomePageState`.
- Navigation between the compass and map is controlled by the boolean `_showCompass`.
- Pressing MENU on either live screen opens `GeneralPage` directly; there is no intermediate bottom sheet.
- Pressing GOTO opens `LocationsPage`, which is currently an empty placeholder for the future saved-locations list.
- Only the active page body is built: Compass or Map. The map controller is recreated when opening the map so a disposed map view is not reused.
- The current code therefore has two visible page bodies (Compass and Map). The approved three-page target (Satellites, Map, Compass) is not yet fully implemented.

### Current state held by `_HomePageState`

The main in-memory state includes:
- `currentPos`: most recently accepted GPS coordinates.
- `points`: a list of map markers added with MARK during the current app session.
- `destinationPos`: the currently selected destination, which can be chosen by tapping the map.
- `distanceToDestination`: distance from the latest position to the selected destination, in metres.
- `speed`: current speed converted from metres per second to kilometres per hour.
- `heading`: GPS course over ground (COG) received from the position stream, normalized to 0–359 degrees; it is not phone or vessel heading.
- `_deviceHeading`: phone orientation from the Android compass sensor. When a valid GPS position exists, WMM2025 declination converts magnetic heading to true heading.
- `_magneticDeclination`: local WMM2025 magnetic declination calculated from the latest GPS coordinates.
- `_targetBearing`: initial true bearing from the current GPS position to the map-selected destination.
- `_fields` and `_options`: labels shown in the four compass data boxes and the current choices offered by the UI.
- `mapController`: controller used to move the map.

These values are held in widget state, not in a persistent local database. Closing or restarting the app can lose the selected destination and markers.

### GPS data flow

1. `initState()` calls `_startGps()`.
2. `_startGps()` checks whether the device location service is enabled.
3. It checks/request location permission and returns when permission is denied or permanently denied.
4. It listens to `Geolocator.getPositionStream()` with best accuracy and a 5-metre distance filter.
5. Valid latitude/longitude readings update `currentPos`.
6. Speed is converted from metres per second to km/h for internal state; the compass display converts that value to knots.
7. The GPS heading value updates `heading` when it is finite and non-negative; this remains GPS COG.
8. The GPS position is also used to calculate local magnetic declination with WMM2025 and the initial true bearing to the selected destination.
9. If a destination exists, the code recalculates distance to that destination using `Geolocator.distanceBetween()`.
10. The UI rebuilds from the updated state.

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
- Speed is shown in knots; distance is measured from the current position to `destinationPos` when a destination has been selected on the map.
- GOTO currently opens the empty locations page; selecting a saved location as the destination is not implemented yet.
- The time value is estimated from the distance to the selected destination and current speed. It is shown as unavailable when a destination or valid speed is not available.
- Latitude and longitude are available as alternate fields.
- Height and depth are listed as choices but the current value function returns an unavailable placeholder for both.
- `CompassPainter` draws a circular dial with N/E/S/W, degree ticks, and the existing filled triangular pointer. The dial rotates from the phone's orientation sensor; WMM2025 declination is applied when GPS coordinates are available so the displayed north is true north.
- The triangle rotates by the relative angle from the phone heading to the true bearing of the selected map destination. If no destination or no valid declination is available, it retains its original straight-ahead position.
- If the phone sensor is unavailable or reports unreliable readings, the screen falls back to the GPS COG value; this is movement direction, not HDG or phone orientation.
- The compass sensor subscription is active only while the app is foregrounded on the Compass screen and is cancelled when leaving that screen or pausing the app.
- The Android sensor can be affected by nearby metal, magnets, electronics, or an uncalibrated device. WMM corrects the Earth's modeled magnetic declination; it cannot remove local magnetic interference.

The selected destination bearing is a straight geodetic direction only. It is not a safe route and does not avoid hazards.

### Current map screen

- `FlutterMap` displays OpenStreetMap tiles from `tile.openstreetmap.org`.
- The tile layer requires network access to load uncached tiles; the current code does not implement an offline chart or tile-download system.
- The map shows the current position marker when a GPS reading is available.
- The `points` list supplies markers added with MARK.
- When both current position and a selected destination exist, a straight red polyline is drawn between them. It does not calculate a safe route.

### Current point and destination actions

- `_addPoint()` adds a marker for the current position when MARK is pressed.
- Tapping the map sets the current destination and updates the displayed distance.
- GOTO currently opens an empty `LocationsPage`; named waypoint management and destination selection from a saved list are not implemented yet.
- Markers and the selected destination operate on in-memory values and do not provide durable persistence.

## 5. Current versus approved target

| Area | Verified current implementation | Approved target / not yet confirmed as implemented |
|---|---|---|
| Main pages | Compass and Map page bodies | Satellites, Map, Compass |
| Menus | Basic bottom-sheet menu and simple actions | Waypoints, Tracks, Setup |
| Compass fields | Four independently changeable field labels in current screen | Four independently configurable fields backed by the selected GOTO destination and accurate data sources |
| Direction | Phone compass sensor corrected to true north with WMM2025; GPS COG fallback if the sensor is unavailable | COG remains distinct from phone heading and HDG; magnetic interference and sensor calibration still affect readings |
| Destination pointer | Triangle rotates toward the true bearing of the currently map-selected destination | Straight bearing only; no hazard avoidance or safe route |
| Waypoints | Start/fishing markers in memory | Named, editable, saved locations and one selected GOTO destination |
| Tracks | No complete track recording/persistence workflow | Start/stop/save/list/view/delete recorded GPS tracks |
| Setup | No complete persisted settings screen | Arabic/French/English, knots, brightness, and saved field configuration |
| Maps | Online OpenStreetMap tiles | Properly sourced marine chart data and a separately designed offline solution if licensed/available |
| Safety routing | No safe route calculation | Do not promise safe routing unless separately engineered and validated |

Explicitly excluded by the owner: Routes, Meter, Highway, and Track Back.

## 6. Data and safety constraints

- Coordinates use latitude and longitude; validate them before display, storage, export, or calculations.
- Keep units explicit: metres, kilometres per hour, knots, nautical miles, and degrees must not be mixed.
- An ETA/TTG is only an estimate and must use a real selected destination and valid speed. Do not calculate it unless a destination has been selected.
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

Do not restructure the project solely to match this proposal. When a feature becomes large enough to justify separation, consider a gradual structure such as:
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


## 10. General dashboard and page separation — 2026-12-28

### Navigation
- The existing HomePage remains the owner of GPS subscription, current position, saved map markers, selected destination, and compass field configuration.
- Pressing MENU from either live screen pushes GeneralPage directly; there is no intermediate bottom sheet or other MENU option list.
- Pressing GOTO from either live screen opens the separate `LocationsPage` placeholder for future saved locations.
- The dashboard's Compass and Map cards pop the dashboard route and switch the existing HomePage body. They do not instantiate duplicate compass/map widgets or GPS services.
- Android/system back from the dashboard returns to the screen from which MENU was opened.

### Source layout
- general_page.dart: dashboard presentation and six cards.
- settings_page.dart, data_page.dart, calendar_page.dart, system_info_page.dart: separate section entry pages.
- menu_list_page.dart and menu_detail_page.dart: shared presentation for secondary lists and placeholder details.
- RTL direction is scoped to the general dashboard and its child section pages rather than applied to MaterialApp; this avoids changing the existing compass/map layout.

### Current functional boundary
- The visual dashboard and navigation are implemented.
- The four section lists and their detail destinations are initial navigation scaffolding copied from the supplied design. Their underlying settings, data import/export, marine calendar calculations, and system diagnostics have not been implemented by this change.
- No package or Android build configuration changes were required.


## Compass field display update — 2026-12-28

- The Compass field chooser is displayed as a compact two-column grid.
- Compass selectable fields now include speed, distance, direction, combined location, arrival time, altitude, and depth.
- Compass defaults are speed, distance, location, and arrival time.
- The location field shows latitude and longitude in degrees and decimal minutes (`DD°MM.MMM'` for latitude and `DDD°MM.MMM'` for longitude), including N/S/E/W.
- Arrival time is calculated as the phone's local `DateTime.now()` plus the estimated travel duration derived from current distance and speed. It is not based on a GPS time field.
- The ETA display refreshes every 30 seconds while the Compass screen is active and the arrival-time field is selected.
- The existing Map screen's older optional duration field remains unchanged.

## Navigation calculation separation — 2026-12-28

- `lib/utils/navigation_utils.dart` contains pure formatting/calculation helpers for phone time, remaining travel duration, and estimated arrival time.
- `HomePage` remains the single owner of GPS position, destination, speed, and distance state; it passes those values into the helpers.
- The Compass field «الوقت» remains the phone's local clock. The Map field «الوقت» remains the remaining travel duration.
- This is an internal code-organization change. CompassPage and MapPage presentation code is not changed.
- Focused unit tests live in `test/utils/navigation_utils_test.dart`; GitHub Actions now runs `flutter test` after analysis.

## GPS platform service separation — 2026-12-28

- `lib/services/gps_service.dart` wraps the Geolocator plugin calls: permission checks/requests, location-service status, position stream creation, Android settings links, and distance calculation.
- `HomePage` still owns the `StreamSubscription<Position>`, lifecycle generation guard, start/stop decisions, and UI state. The service does not retain an active stream subscription.
- CompassPage and MapPage receive the same values and callbacks as before; no screen layout or presentation properties were changed.
- A focused unit test checks that the distance helper returns zero for identical coordinates.
