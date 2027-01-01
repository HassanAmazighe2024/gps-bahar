# GPS Bahar — Architecture and Current Implementation

 > Main baseline: `5de08ca20e09fa3517acc8f6506208a9a88999fa` (2026-12-31). The app entry point, HomeController, GPS lifecycle, incremental track rendering, and streamed active-track recovery have since been split into their current files.

## 1. Purpose

GPS Bahar is an early Flutter application for viewing the phone's GPS position, speed and course, displaying an online map, and marking fishing points or selecting a destination on the map. It is intended to evolve into a simple marine-oriented tool for fishers.

It is not currently a certified navigation system, does not calculate a safe route, and must not be used as the sole source for navigation or safety decisions at sea.


## 1.1 Supported languages and directionality

- The product supports Arabic (`ar`) and English (`en`) only. Arabic is the primary/default language; additional locales require explicit owner approval.
- Arabic prose and labels are RTL; English prose is LTR. Text direction is independent from control layout direction.
- Control rows, button groups, navigation controls, and action sequences retain their established LTR order in both locales.
- Western digits `0–9` are used in both locales. Coordinates, numeric readings, units, and technical identifiers remain LTR where appropriate.
- Localization must preserve the established visual identity and must not reorder controls or alter sizing, spacing, typography, colors, or behavior.
- Treat the language row as informational until the language switch, persistence, complete translations, and tests are actually implemented.

## 2. Verified repository structure

The repository is deliberately small at this stage:

| Path | Current responsibility |
|---|---|
| `lib/main.dart` | Small Flutter entry point and global error handlers. |
| `lib/services/gps_service.dart` | Geolocator permission, service, stream, settings, distance, and initial-bearing adapter. |
| `lib/services/satellite_service.dart` | MethodChannel adapter for the number of Android GNSS satellites currently used in the fix. |
| `lib/widgets/gps_bar.dart` | Shared top bar used by Compass and Map; renders the brand, satellite columns, GPS accuracy rings, and temporary profile icon. |
| `lib/app/gps_bahar_app.dart`, `lib/app/home_page.dart`, `lib/app/home_controller.dart` | App initialization, screen composition/navigation, and the single GPS/navigation state owner. |
| `lib/pages/general_page.dart` | General dashboard opened directly from MENU; routes to app sections or back to the live compass/map. |
| `lib/pages/locations_page.dart` | Saved-waypoint list with search, nearest/name/recent sorting, live GPS distance and bearing, GOTO selection, and waypoint deletion. |
| `lib/pages/compass_page.dart`, `lib/pages/map_page.dart` | Existing live compass and map screens; long-press on the map invokes the waypoint save dialog. |
| `lib/models/waypoint.dart`, `lib/services/points_service.dart` | Validated named waypoint model and canonical local JSON persistence in the app documents directory. |
| `lib/services/downloads_backup_service.dart` | Optional, consent-based copies of saved waypoints and completed tracks to `Downloads/GPS Bahar`; Android uses MediaStore on API 29+ and legacy runtime storage permission only through API 28. |
| `lib/models/track.dart`, `lib/services/track_service.dart` | Timestamped GPS track points, active draft and saved-track JSON persistence, color choice, and deletion. |
| `lib/pages/tracks_page.dart` | Saved track log opened from General > Data Management, with show-on-map and delete actions. |
| `lib/models/app_settings.dart`, `lib/services/app_settings_service.dart` | Persisted display preferences, compass style, four compass fields, and app-window brightness control; separate from waypoint data. |
| `lib/utils/distance_formatter.dart`, `lib/utils/coordinate_formatter.dart` | Conversion of metre distances; formatting and parsing coordinates in the three user-selectable settings formats. |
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

The repository includes a `test/` directory for focused unit tests. The Android project is generated during CI rather than committed; no assets directory or separate state-management package is currently required. The project now has focused GPS/waypoint services and a waypoint model.

## 3. Dependencies and toolchain

The current `pubspec.yaml` declares:

| Dependency | Use in the current code |
|---|---|
| Flutter SDK | Application UI and runtime. |
| `geolocator: ^11.0.0` | Location service checks, permission requests, and GPS position stream. |
| `flutter_map: ^8.4.0` | Temporary camera/gesture root and adapted marker/polyline overlays during the MapLibre transition. |
| `flutter_map_maplibre: ^0.2.0`, `maplibre: ^0.5.0` | MapLibre Seamap renderer and FlutterMap camera/overlay compatibility bridge. |
| `latlong2: ^0.9.0` | Latitude/longitude coordinate objects. |
| `path_provider: ^2.1.5` | Resolves the app documents directory used by local waypoint and settings JSON files. |
| `material_ui: ^1.0.0` | Standalone Material/Widgets/Cupertino UI and localization delegates for the upgraded Flutter SDK. |
| `screen_brightness: ^2.1.12` | App-window brightness modes; does not change the Android system brightness slider. |
| `cloud_firestore`, `firebase_auth`, `firebase_core`, `google_sign_in`, `connectivity_plus` | Optional account authentication and local-first synchronization. |

The Dart SDK constraint is `>=3.0.0 <4.0.0`. The toolchain-upgrade workflow targets Flutter 3.50.4 / Dart 3.14.4, Java 17, AGP 9.5.3, Gradle 9.9.4, and KGP 2.4.20. The workflow run must succeed before this target is considered CI-verified.

## 4. Current runtime structure

### App entry and navigation

- `main()` starts `GpsBaharApp`.
- `GpsBaharApp` creates a `MaterialApp` and opens `HomePage`.
- `HomePage` is a single `StatefulWidget`; most application behavior currently lives in `_HomePageState`.
- Navigation between the compass and map is controlled by the boolean `_showCompass`.
- Pressing MENU on either live screen opens `GeneralPage` directly; there is no intermediate bottom sheet.
- Pressing GOTO opens `LocationsPage`, which lists saved waypoints and allows one to be selected as the current destination or deleted.
- PAGE buttons switch between Compass and Map; horizontal swipes also switch pages. On the map, edge swipe zones are used so ordinary map panning and zooming remain available in the center.
- Only the active page body is built: Compass or Map. The map controller remains owned by `HomePage` and is passed to the Map page when that page is built.
- The current code therefore has two visible page bodies (Compass and Map). The approved three-page target (Satellites, Map, Compass) is not yet fully implemented.

### Current state held by `_HomePageState`

The main state includes:
- `currentPos`: most recently accepted GPS coordinates.
- `waypoints`: named coordinates saved by the user and rendered as map markers.
- `_selectedWaypointId`: ID of the saved waypoint selected as the GOTO destination.
- `destinationPos`: coordinate resolved from the selected waypoint.
- `distanceToDestination`: distance from the latest position to the selected destination, in metres.
- `speed`: current speed converted from metres per second to kilometres per hour.
- `heading`: GPS course over ground (COG) from the position stream, normalized to 0–359 degrees; it is not phone orientation or vessel HDG.
- `_targetBearing`: initial true bearing from the current GPS position to the selected saved GOTO waypoint.
- Compass display preferences: the selected `CompassStyle` and exactly four selected information-field labels, both loaded from and saved to `gps_bahar_settings.json` through `AppSettingsController`.
- `mapController`: controller used to move the map.
- `_trackService`: shared recording state, selected track color, saved tracks, and the active draft.
- `_displayedTrack`: the saved track currently selected for drawing on the map.

GPS readings and live display state remain in `HomePage`. The canonical waypoint list and selected destination ID are loaded from and saved to `gps_bahar_points.json` in the app's private documents directory through `PointsService`. Completed track data is stored in the private `gps_bahar_tracks.json`, while the active recording uses the append-only private companion file `gps_bahar_tracks.json.active`. After the first saved waypoint/track action (or an explicit Data Management > Export action), the app asks for in-app Downloads consent. If accepted, `DownloadsBackupService` mirrors the saved waypoint JSON and completed-track JSON into `Download/GPS Bahar`; the active `.active` journal is deliberately kept private and is not copied on every GPS sample. The app does not yet offer GPX/CSV import/export. Optional cloud synchronization exists in source but requires the owner's Firebase/OAuth setup and rules before end-to-end use.

### GPS data flow

1. `HomePage.initState()` starts GPS and loads the shared waypoint and track state.
2. `CompassPage` uses a time-based ticker to smooth GPS COG and destination-pointer animation; it pauses the ticker when the app is inactive or the angles settle.
3. `_startGps()` checks/requests location permission and returns when permission is denied or permanently denied.
4. It checks whether the device location service is enabled.
5. It starts `GpsSatelliteService`, which receives Android `GnssStatus.Callback` updates and counts satellites marked `usedInFix`; unsupported platforms or unavailable GNSS status remain unavailable.
6. It asks `GpsService` for the Geolocator position stream with best accuracy and a zero-distance filter.
7. Valid latitude/longitude readings update `currentPos`; the horizontal accuracy from `Position.accuracy` is passed to the shared top bar in metres.
8. Speed is converted from metres per second to km/h for internal state; the compass display converts that value to knots.
9. A valid moving GPS heading updates `heading` as course over ground (COG); the last valid COG is retained during stops or brief heading dropouts.
10. `_calculateTargetBearing()` uses `GpsService.bearingBetween()` to calculate the initial bearing to the selected saved GOTO waypoint.
11. If a destination exists, the code recalculates distance through `GpsService.distanceBetween()`.
12. If a track recording is active, the latest GPS fix is passed to `TrackService.recordPosition()`; accepted samples are appended and persisted to `gps_bahar_tracks.json`.
13. The UI rebuilds from the updated state.

Observed limitations in the current implementation:
- The GPS stream subscription is retained by the home-page State and cancelled in `dispose()`.
- The State observes app lifecycle resume and attempts to start GPS again if no subscription is active.
- On app resume, the compass body is recreated using a lifecycle render key while GPS and waypoint state remain in `HomePage`; this is a rendering recovery attempt, not a confirmed fix for Android surface/GPU failures.
- GPS resume waits for the previous stream cancellation before starting a fresh stream. Stream callbacks and startup errors are ignored when they belong to an invalidated lifecycle generation.
- Permission/service failures currently leave the position unavailable; stream errors are written to the debug log and do not yet have a dedicated user-facing status.
- Compass and Map now share a top GPS bar. Android satellite columns represent satellites actually used in the GNSS fix, not all visible satellites; the accuracy rings use the latest valid `Position.accuracy` in metres. Both indicators remain visually unavailable when their source values are absent.
- Satellite-count reporting depends on Android GNSS API support and runtime fine-location permission. It has not yet been field-verified on a physical device; other platforms safely show no satellite count.
- GPS course is not a dedicated magnetic heading sensor. The dialog labels it as GPS COG; do not rename it HDG.

### Current compass screen

- Four data boxes are created from `_fields`; long-pressing a box opens the chooser for that box only.
- Exactly four data boxes are shown. Their current defaults are speed, distance, the boat's current location, and estimated arrival time; each selection is independently editable and saved so it is restored after page navigation or app restart.
- The «الموقع» data box continues to show the boat's current coordinates. The selected GOTO waypoint's saved name or number is displayed by itself in the white oval between the four data boxes and the compass dial; it shows — when no destination is selected.
- Speed is shown in knots; distance and arrival time refer to the saved GOTO waypoint selected by the user.
- GOTO opens the saved-waypoint list; tapping a saved entry selects it as the single active destination. Its saved name (including a numeric name) is displayed alone in the oval field, not as a fifth data box or a selectable information field.
- The time value is estimated from the distance to the selected destination and current speed. It is shown as unavailable when a destination or valid speed is not available.
- Latitude and longitude are available as alternate fields.
- Height and depth are listed as choices but the current value function returns an unavailable placeholder for both.
- `CompassPainter` supports three selectable dial styles: Numbers, Letters, and Marine. The selected style is stored in app settings and restored after page navigation or app restart.
- The compass rose uses GPS Course Over Ground (COG) as its direction source. It is not a phone magnetic-compass reading and it is not vessel bow heading (HDG).
- The target triangle shows the relative direction to the selected GOTO destination using the current GPS COG as the movement reference. When COG is unavailable, the app retains the last valid moving COG rather than inventing a stationary heading.
- There is no phone compass sensor stream or WMM declination correction in the current runtime path.

The compass retains four independently configurable fields. The selected saved GOTO destination supplies the distance, estimated arrival-time, and pointer-bearing calculations.

### Current map screen

- In the MapLibre migration branch, `MapLibreMap` is now the map root and owns the native camera and gestures. `HomePage` keeps its MapLibre controller reference and sends camera moves for the user's location and a selected saved track.
- The current FlutterMap polyline and marker layers remain nested in `FlutterMapAdapter` children of `MapLibreMap`. Their live GPS state, GOTO values, waypoint models, track records, tap callbacks and MARK long-press callback remain owned by GPS Bahar; they have not yet been converted into native GeoJSON/Style Layers.
- `MapOfflineService` uses MapLibre's `OfflineManager` and the same native database as the map. Users can download the visible Seamap area (bounded to 0.20° per dimension, zoom 8–14, pixel ratio 1), pause/resume/delete regions, and inspect progress. The native MapLibre ambient-cache default is left unchanged. The old OSM `MapTileCacheService` and cache dependencies remain in the repository only for rollback and are not connected to the live map.
- The map shows the current position marker when a GPS reading is available.
- Saved `waypoints` are rendered as markers; their names appear as marker tooltips.
- When both current position and a selected destination exist, a straight red polyline is drawn between them. It does not calculate a safe route.
- The active recorded GPS track and one selected saved track can be drawn as colored polylines. Long GPS gaps of two minutes or more are split to avoid drawing a misleading connecting segment.
- The map's single track control toggles recording; its adjacent color circle opens the supplied eight-color picker. The selected color is persisted and assigned to the current track.
- Tapping near a displayed track line opens its information dialog. Tapping a saved waypoint marker opens the saved-point details dialog, including its name, coordinates, date/time and note; tapping the symbol in that dialog opens the mark picker.

### Current point and destination actions

- MARK opens the designed save dialog for the latest GPS position. The dialog shows coordinates and the local capture date/time, accepts a name and optional note, and lets the user tap its symbol to choose a marine mark saved with the waypoint.
- Long-pressing any map location opens the same dialog and saves the coordinate at the pressed map location.
- The waypoint JSON stores the note and capture timestamp; older entries without these optional fields continue to load.
- A normal map tap no longer changes the destination.
- «الذهاب إلى» in the MARK dialog saves the point and sets it as GOTO; ENTER saves it without changing the current destination.
- GOTO opens the saved-locations page. The page supports searching names/notes and sorting by nearest, alphabetical name (ascending/descending), or newest saved date.
- Each saved location displays its real distance and initial bearing from the latest GPS position; values remain unavailable (—) until a valid current position is available. These are straight-line measurements, not a safe marine route.
- Selecting a point sets the single GOTO destination and updates the compass/map navigation state; deleting the selected waypoint clears that destination.
- Waypoints and the selected destination ID remain in app-private documents storage. When Downloads backup is enabled, the saved JSON snapshot is mirrored to `Download/GPS Bahar` after each completed waypoint save.
- Completed tracks and their selected color are persisted in app-private `gps_bahar_tracks.json`; the active track metadata and points remain in `gps_bahar_tracks.json.active`. Each accepted point is flushed for crash recovery. After a track is stopped and saved, the completed JSON is mirrored to `Download/GPS Bahar` when the user has enabled the Downloads backup.
- GPS recording remains owned by HomePage, so switching Compass/Map or opening General/Data Management does not cancel the recording. The current lifecycle deliberately cancels the GPS stream when the app is paused or detached. A saved active draft is restored and can continue receiving positions after the app returns to the foreground; there is no Android background-location service or continuous recording while the app is closed.

## 5. Current versus approved target

| Area | Verified current implementation | Constraints / remaining work |
|---|---|---|
| Main pages | Compass and Map page bodies | Satellites, Map, Compass |
| Menus | Basic bottom-sheet menu and simple actions | Waypoints, Tracks, Setup |
| Compass fields | Four independently configurable field labels, saved in app settings | Keep exactly four boxes; each box is independently configurable from the available-field list |
| Direction | GPS Course Over Ground (COG), with the last valid moving course retained during stops/dropouts | COG is movement direction, not vessel bow heading (HDG); do not infer a stationary heading |
| Destination pointer | Triangle points toward the selected saved GOTO waypoint using true bearing | Straight bearing only; no hazard avoidance or safe route |
| Tracks | GPS track recording, stop-and-name saving, active-draft restore, local saved log, show-on-map, colored lines, detail dialogs, and deletion from Data Management | No background GPS collection while the app is paused/closed; no GPX export/import yet |
| Setup | Interactive persisted language (Arabic/English), distance-unit, coordinate-format, brightness, compass-style, and four compass-field controls on `main`; Arabic is the default and Western digits are retained | Complete translation coverage and active sound controls still require review/implementation |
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

The current `.github/workflows/build.yml` runs for pushes to `main`, pull requests targeting `main`, and manual dispatch:
1. Checks out the repository.
2. Sets up Java 17 (the AGP 9.5 / Flutter 3.50 supported baseline).
3. Installs Flutter 3.50.4 stable (Dart 3.14.4).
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
- On `feature/settings-units-localization-brightness`, `MaterialApp` uses the Arabic locale and Flutter's Material/Widgets/Cupertino localization delegates, so inherited directionality is RTL across the app. This is an intentional Arabic-interface change; verify the compass/map arrangement on a physical device before release.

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


## Display settings implementation — branch `feature/settings-units-localization-brightness`

This section describes work on the feature branch; it is not a claim that these changes are already present on `main`.

- `AppSettings` contains the selected distance unit, coordinate format, and brightness mode. `AppSettingsController` loads and saves them in `gps_bahar_settings.json` in the application documents directory, separate from `gps_bahar_points.json`.
- The distance source remains metres. `formatDistance` changes presentation only: `km`, or nautical miles/cables. The marine conversion is 1 NM = 1,852 m = 10 cables; 1 cable = 185.2 m.
- The Compass, Map, saved Locations list, and MARK coordinate dialog consume the selected display format. Coordinate choices are decimal degrees, degrees/decimal minutes (default `DD° MM.MMM′`), and degrees/minutes/seconds. Numeric strings use Western digits.
- `SettingsPage` now provides interactive choices while retaining the existing palette and card style. Reset affects display settings only; it does not delete waypoints.
- Brightness uses `screen_brightness` at app-window scope: system, daylight 100%, normal 75%, and night 30%. The system-wide Android brightness is not changed; actual sunlight readability depends on the device display.
- The UI locale is selected from persisted `AppSettings.language` (`ar` or `en`); Arabic is the default. The language setting is functional and stored in `gps_bahar_settings.json` alongside display preferences.
- `AppText` supplies English text for the settings page, dashboard, secondary menu titles/details, compass field labels, map field labels, waypoint list, and waypoint save/delete dialogs. User-entered waypoint names/notes and live numeric/GPS values are not translated or fabricated.
- MaterialApp supports Arabic and English only. The Flutter locale controls the app's base text direction; individual control rows remain LTR, and numeric/coordinate values remain LTR.
- Sound remains marked inactive.
- The current implementation does not alter GPS storage values or NMEA data. It changes formatting only.


## Compass heading source and GPS update flow (2026-12-30)

- The compass consumes GPS Position.heading as Course Over Ground (COG) only. The phone compass sensor is not part of the active heading path.
- A COG update is accepted only when GPS speed is at least 0.5 m/s and the heading is finite and within 0–359 degrees. The last accepted COG remains displayed during stops or short invalid-heading intervals; no stationary course is invented.
- GpsService.getPositionStream() requests zero-distance-filter updates. Android additionally requests a one-second interval; actual updates depend on the operating system, location provider, satellite reception, and device power policy.
- The compass rose rotates from GPS COG; the screen's fixed top is the movement-direction reference. The existing large triangle continues to represent the selected destination. No horizontal heading tape is displayed.

## 10. Approved future: optional Google account and cloud synchronization

**Status: implementation code is present on `feature/google-account-sync`; end-to-end cloud operation is not yet configured or verified.** Firebase Authentication, Google Sign-In, Firestore sync, the account sheet, and the Android add-account bridge are implemented in source. The build remains local-only until the owner's Firebase/OAuth values and Firestore rules are configured.

### Current local persistence (keep as the local-first foundation)
- `PointsService` stores waypoints and the selected GOTO destination in `gps_bahar_points.json`.
- `TrackService` stores completed tracks in `gps_bahar_tracks.json` and the active recording in the append-only `gps_bahar_tracks.json.active` log so it can be restored locally.
- `AppSettingsController` stores language, units, coordinate format, brightness, compass style, and the four selected compass fields in `gps_bahar_settings.json`.
- These existing files and services must continue to provide immediate read/write behavior. Cloud services must not replace local storage or block GPS/navigation when offline.

### Approved account experience
- The only account entry point is the existing avatar in the shared GPS bar. Account UI appears only after the user taps it; there is no login gate or account picker at app launch.
- Google sign-in is optional. The signed-out account sheet must show both Google sign-in and a distinct **Add another Google account** action.
- The add-account action remains visible even when one or more Google accounts are already present on the device or listed by the system chooser. It opens an explicit interactive account-selection/addition flow; it must never silently select, add, or replace an account.
- For an already linked user, show the current account and a visible switch/add-account action, sync status, manual sync, and sign-out when available.
- Request only basic Google identity. Gmail and Google Drive access are outside the approved scope.

### Approved synchronization boundary
- Synchronize saved waypoints and selected GOTO destination, completed/saved tracks, and persisted app preferences.
- Keep the active track log and its incoming GPS samples local until recording is stopped and the track is saved.
- Never sync live vessel position, speed, COG/heading, GPS accuracy, satellite counts, or transient sensor values.
- Use Firebase Authentication with Google and Cloud Firestore, with records isolated by Firebase UID and enforced Security Rules.
- Preserve local-first writes and queue remote updates for reconnection. Handle conflicts, per-record deletion, and schema evolution without replacing whole collections blindly.
- First account linking must safely merge local-only and cloud data. A switch to a different UID must not silently transfer records known to belong to another account. Ask before importing device-only records into a different account.
- Sign-out leaves local files and cloud records intact.

### External setup and verification still required
- A real Firebase project, enabled Google provider, Android app registration, SHA fingerprints, and Firebase configuration are required before end-to-end sign-in can be verified.
- Since CI generates the Android project with `flutter create`, Google Services/Firebase configuration must be added to that generated build path or another explicitly approved configuration path.
- Verify dependency compatibility with Flutter 3.50.4 / Dart 3.14.4, Java 17, AGP 9.5.3, Gradle 9.9.4, and KGP 2.4.20 before adding packages or changing the build environment.
- Do not report the feature as implemented until CI, tests, Firestore rules, and on-device sign-in, account-add/switch, offline, merge, and sign-out behavior have been verified.

### Implementation status — 2026-12-31
- Android compatibility floor: `minSdk 23` (Android 6.0), required by the resolved `cloud_firestore` Android library; CI sets this explicitly in the generated app Gradle file.

- Added compile-time Firebase configuration through Dart defines; missing values disable account sign-in without blocking the application.
- Added the Google identity flow, an account sheet opened only from the GPS-bar avatar, a persistent Android **Add another Google account** action, switch/sign-out actions, and a manual first sync.
- Added local-first Firestore synchronization for saved waypoints, selected GOTO, completed tracks, and persisted settings. Completed track points are stored in numbered chunks; active recording and live GPS readings remain local.
- Added local change markers for waypoint/track deletion and local edits, per-UID ownership checks, a confirmation before moving device data to another UID, and Firestore UID-isolation rules.
- Added optional stable Android APK signing through GitHub Actions secrets. This lets the owner register the SHA-1 fingerprint of the actual distribution certificate in Firebase.
- End-to-end operation still requires the owner's Firebase project, enabled Google provider, Android SHA-1 registration, GitHub Actions variables, and deployment of `firestore.rules`. A successful build alone does not prove that OAuth or Firestore is configured or that multi-device sync works.


## 2026-12-31 — Entry-point and HomeController extraction

- Reduced `lib/main.dart` to process-level Flutter error handlers and `runApp`.
- Moved `GpsBaharApp`, MaterialApp setup, locale delegates, theme, settings-controller and account-controller initialization to `lib/app/gps_bahar_app.dart`.
- Moved `HomePage` and its UI orchestration to `lib/app/home_page.dart`; its visible layout, page callbacks, navigation actions, dialogs, and existing local persistence services remain in place.
- Added `lib/app/home_controller.dart` as the single owner of the Geolocator position stream, GPS permission/start/stop/retry lifecycle, GNSS satellite service lifecycle, current GPS values, GPS COG, and the selected destination's bearing/distance calculations.
- `HomeController` receives the existing `TrackService` and forwards valid GPS samples to its existing recording API. It does not create a second GPS stream or change track filtering/storage.
- `HomePage` still owns waypoint-list UI state, waypoint persistence calls, dialogs, page switching, account/settings coordination, and the `TrackService` lifetime. It passes destination changes to `HomeController`.
- The existing app lifecycle observer remains on `HomePage` for brightness and account sync; GPS lifecycle changes are delegated to `HomeController`.
- GPS controller notifications still cause `HomePage` to rebuild. Fine-grained rebuild isolation and map polyline caching remain separate performance tasks (PERF-01 and PERF-02); this extraction alone is not claimed as a measured rendering improvement.
- No changes were made to GPS accuracy, update interval, distance filter, displayed units, screen design, local file locations, permissions, or cloud-sync scope.


## 2026-12-31 — عزل تحديثات GPS الحية (PERF-01)
- `HomeController` يحتفظ باشتراك GPS الوحيد ومصدر بيانات الملاحة، لكنه يفصل إشعارات القراءة الحية عبر `liveRevision` عن إشعارات الحالة العامة.
- `HomePage` لا تستمع بعد الآن إلى كل إشعار GPS عبر `ChangeNotifier`؛ يستمع محتوى الصفحة النشطة إلى `liveRevision` ويُحدّث البوصلة أو الخريطة دون إعادة بناء `Scaffold` وبقية حالة الصفحة.
- `MapPage` تحتفظ بنسخة محسوبة من خطوط المسارات وتعيد بناءها عند تغير مرجع المسار النشط أو المعروض، لا عند تغير موقع القارب فقط. خط الوجهة الحي وعلامة القارب وبيانات GPS تظل قابلة للتحديث.
- إشعارات `TrackService` الخاصة بتغيير بيانات التسجيل/المسارات تُوجَّه إلى محتوى الخريطة النشط عبر notifier محلي؛ لا تُعيد بناء `HomePage`، ولا تتوقف تحديثات المسار النشط أو إدارة المسارات.
- لا تغيير في دقة GPS أو دورة حياته أو منطق COG أو فلاتر العينات أو ملفات التخزين. القياس الفعلي للأداء واختبار Android مطلوبان قبل اعتبار التحسن مقاساً.


### تحقق PERF-01
- دُمج التنفيذ في `main` عبر PR #28، commit `85015d70a94dafc317ad4f83e29cfbaf96a41601`.
- نجح GitHub Actions run `52985188963` في بناء APK release والتحليل والاختبارات.
- لا تزال قياسات الأداء على جهاز Android فعلي مطلوبة؛ لا يمثل نجاح CI قياساً لاستهلاك CPU أو RAM أو البطارية.


## 2026-12-31 — TrackService active points storage (PERF-03)
- `TrackService` owns one mutable internal list for the active recording; callers receive an `UnmodifiableListView` so they cannot mutate recorded points.
- Accepted samples append to that list and replace only the lightweight `Track` wrapper, avoiding a full historical list copy per sample.
- Restored active recordings are copied into the internal list once after JSONL parsing. Completed tracks keep the same read-only view after recording stops.
- The append-only JSONL format, `flush: true`, sample acceptance rules, timestamps, and GPS source are unchanged.
- CI and real-device profiling remain pending.


## 2026-12-31 — Active track polyline cache follow-up (PERF-02)
- The first PERF-02 cache used Track object identity. Because TrackService replaces the lightweight active Track wrapper for each accepted point while retaining the same read-only points view, this caused the active track geometry to be rebuilt from its full history during recording.
- The follow-up introduces TrackPolylineCache. It tracks the stable points-view identity and processed point count, then converts only newly appended TrackPoints into LatLng values.
- The active line is split into bounded chunks. Only the current chunk is replaced as new points arrive; completed chunks remain unchanged. A time gap of at least two minutes starts a new segment, matching the previous map segmentation rule.
- Saved/displayed tracks keep their separate one-time geometry cache. Active track cache resets on track identity, points-view identity, point-count rollback, or color change.
- Automated tests cover incremental append, chunk reuse, time-gap segmentation, invalidation, and clearing. CI for this follow-up is pending; no Android profile or field measurement is claimed.


## 2026-12-31 — Shared Downloads backup

- `DownloadsBackupService` records whether the user has accepted the optional public-folder backup. The app shows an in-app consent prompt on first use; choosing later/declining leaves the private local storage unchanged.
- On Android 10 (API 29) and later, navigation JSON snapshots are written through `MediaStore.Downloads` to `Download/GPS Bahar`. No broad external-storage permission is requested on these versions.
- On Android 6–9 (API 23–28), the build manifest includes legacy READ/WRITE storage permissions capped at API 28, and the first activation requests those runtime permissions.
- The public folder receives `gps_bahar_points.json` after waypoint saves and `gps_bahar_tracks.json` after completed-track saves. Repeated exports replace the existing named file instead of intentionally creating versioned copies.
- The active `gps_bahar_tracks.json.active` journal remains app-private and continues to be flushed on accepted points. It is not copied into Downloads during a live recording; this avoids additional public-storage work in the high-frequency GPS path and preserves the current crash-recovery journal.
- Private JSON files remain the canonical working copy. Downloads contains user-visible backup copies; deleting or editing a Downloads copy does not mutate the live app data. Automatic import from Downloads is not implemented.
- No GPS accuracy, update interval, COG rule, track-sample acceptance, or visual design was changed for this feature. GitHub Actions and real-device verification are pending.


### Downloads implementation details — follow-up
- The public folder is initialized with a visible `GPS Bahar backup.txt` marker so the folder appears in file managers even before any waypoints or completed tracks exist.
- Folder creation and completed JSON snapshot copying run on a dedicated single-thread Android executor; Flutter method-channel results are posted back on the main thread. Large track backup copies therefore do not run on the Android UI thread.
- The first consent prompt is shown after a real saved-data action or an explicit Data Management > Export action, not on initial app startup. A guard prevents duplicate dialogs when multiple saves happen close together.


## 2026-12-31 — MapPage marker-layer caching (PERF-10)

- `MapPage` now memoizes saved-waypoint marker objects while the `waypoints` list identity is unchanged. A waypoint-list replacement invalidates the cache and rebuilds the markers.
- Saved-waypoint markers, track endpoint markers, and live destination/vessel markers are represented by separate `MarkerLayer` widgets. The live vessel marker and destination remain dynamic; saved markers are not recreated for each GPS position update.
- Track endpoint markers are cached until the displayed or active `Track` reference changes. The active track reference changes as accepted samples arrive, so its endpoint can continue to follow the latest point.
- Tap/long-press callbacks, marker coordinates, visual styling, layer order, GPS sampling, COG, and track persistence are unchanged.
- This is a code-level reduction in repeated marker construction, not a measured frame-time or battery improvement. Physical-device profiling remains required.


## Compass dial animation isolation (PERF-11)

- CompassPage owns the screen layout, field selectors, action buttons, and style-selection sheet.
- The private _AnimatedCompassDial owns the display/target heading interpolation, its single Ticker, and the app lifecycle observer.
- Per-frame setState is scoped to the dial's CustomPaint subtree inside the existing RepaintBoundary; the surrounding GPS bar, four data boxes, destination label, and action row are not rebuilt by animation frames.
- Live heading/target-bearing changes still arrive through the existing CompassPage widget inputs. The shortest-angle interpolation, 0.075-second time constant, 0.15-degree settle threshold, style selection, target pointer, and lifecycle pause/resume behavior are preserved.
- This isolates animation-frame rebuilds; it does not eliminate parent updates caused by incoming GPS data and is not a measured frame-time or battery claim. CI and physical-device profiling are required.


## Live map update isolation (PERF-12)

- `HomePage` no longer rebuilds the `MapPage` from each `HomeController.liveRevision` notification while the map is visible. Compass remains subscribed to the live revision for its data fields and dial inputs.
- `MapPage` receives a `Listenable` combining the controller live revision and `TrackService` notifications, plus a snapshot callback that returns the latest navigation/map state on demand.
- Small `AnimatedBuilder` subtrees update the GPS bar, map data boxes, route/track polylines, track endpoints, vessel/destination markers, coordinate card, and recording control.
- The `FlutterMap` widget, base `TileLayer`, and saved-waypoint `MarkerLayer` are not rebuilt by these live notifications. Track state still refreshes its relevant overlay builders through the combined listenable.
- The active TrackPolylineCache remains incremental. The route line is rebuilt from the latest position/destination, while saved track geometry continues to use its existing cache.
- GPS source/configuration, COG acceptance, track sample filtering/order/timestamps, and JSONL `flush: true` behavior are unchanged. Widget identity coverage is added; CI and physical-device profiling are required before claiming a measured performance improvement.


## 2026-12-31 — Persistent cache for user-viewed OSM tiles (legacy renderer)

> This cache remains in the repository for rollback/reference. The MapLibre migration branch no longer connects it to the active map; it stores OSM raster requests only and does not cache the Open Waters Seamap style.



- Added `MapTileCacheService`, a process-wide singleton that initializes one `CachedTileProvider` and one `FileCacheStore` under the app-private Application Support directory (`map_tiles`). The cache survives ordinary app restarts and does not require storage permissions.
- The cache is attached to the existing `TileLayer`; its OSM HTTPS URL, stable app package identifier, map controller, GPS source, and single-map/single-tile-layer design remain unchanged.
- The cache uses the package's default HTTP caching policy and does not set a custom `maxStale`, `Cache-Control: no-cache`, or `Pragma: no-cache`. This allows server response directives and validators (such as `Cache-Control`, `Expires`, `ETag`, and conditional requests) to govern freshness. Previously requested tiles can be served from cache on a network failure.
- Only tiles requested by the visible interactive map are cached. There is no prefetch, background map scan, city/region download, MBTiles export, or dedicated offline-download feature. Areas/zooms never viewed still require a network connection.
- Added visible `© OpenStreetMap contributors` attribution beside the map with a link to the OSM copyright/licence page. If app-private cache initialization fails, the map safely falls back to the normal network tile provider.
- Widget coverage checks that all map screens share one provider initialization and that the attribution stays visible. CI and real-device offline/restart verification are required; no field verification is claimed.

## MapLibre migration — native map root and offline regions (2027-01-01)

The experimental branch `feature/maplibre-seamap-bridge` replaces the prior hybrid root with a native `MapLibreMap`. It remains a Draft PR and must not be treated as merged or field-verified.

### Verified current map implementation
- `MapPage` places `MapLibreMap` directly at the map root. MapLibre owns the map camera, pan/zoom gestures, click and long-press events, style loading, resize events and map error events.
- `HomePage` stores the MapLibre controller and latest `CameraPosition`, restores the camera when switching back from Compass to Map, and queues camera commands issued before the controller is ready.
- The map is wrapped by `MapPerspectiveSurface`. Offline download bounds are computed from the four clipped viewport corners transformed back into the MapLibre widget's local coordinates; hidden overscan is excluded. Bounds refresh after style load, camera move end and resize, and clear when the map is disposed.
- GPS position, COG, destination, waypoint models, MARK actions, track state and local JSON persistence remain owned by the existing GPS Bahar services and `HomePage`. They are not delegated to MapLibre.
- Remaining FlutterMap polylines and markers are still adapted through `FlutterMapAdapter`; they have not yet been fully migrated to native GeoJSON/Style Layers. Keep `flutter_map` until this conversion and its hit-testing/visual equivalence are proven.
- The active map style is Open Waters Seamap. MapLibre `SourceAttribution` is used so attribution comes from the style and its sources.
- `MapOfflineService` uses MapLibre's `OfflineManager` and the same native database as the map. The Offline page can download the visible area (maximum 0.20° per dimension, zoom 8–14, pixel ratio 1), show progress and size, pause/resume/delete regions, inspect resource expiry, and refresh a completed region. The old OSM cache service remains disconnected and available only for rollback.
- The Offline page guards asynchronous stream setup after disposal. Offline-manager initialization clears a failed cached Future so a later user retry can initialize it again.
- The workflow currently targets Flutter 3.50.4 / Dart 3.14.4, Java 17, AGP 9.5.3, Gradle 9.9.4 and KGP 2.4.20, with built-in Kotlin and the new AGP DSL held in compatibility mode. The branch minSdk is 24; Android 6 is not supported or required by the owner.
- Firebase Core/Auth, Firestore and Google Sign-In currently produce a Flutter KGP compatibility warning. It is not the current MapLibre build failure; updating these packages and enabling built-in Kotlin is a separate dependency migration that needs account/sign-in/sync verification.

### Verification status at this snapshot
- A prior Actions run confirmed the Release APK could be built after fixing the OfflineRegion zoom property error, but `flutter analyze` then failed on interpolation lints. Those lints were corrected.
- The latest known Actions run for commit `48cfbe816f5e77c53e8e5151f75243af703c5505` is still running; its final analyze/test result is not yet available.
- No physical Android device test has been performed in this review. Map movement, camera restoration, Seamap content, GPS boat marker, GOTO, MARK, waypoints, tracks, offline download/restart and loss-of-network behavior remain to be verified on a real device.

### Open Waters data boundary
Open Waters Seamap/Seascape is supplementary map data, not a certified nautical chart. Depths and seamarks may be incomplete, stale, imprecise, or use differing datums; GOTO remains a straight-line indicator, not a safe route. Preserve each source's attribution and license.

**Current branch status:** `MapLibreMap` is the actual map root; MapLibre owns camera and gestures; offline region management is implemented in code. FlutterMapAdapter still hosts the legacy overlays, the PR is open as Draft, current CI is pending, and real-device verification has not been performed.
