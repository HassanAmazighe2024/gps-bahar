# GPS Bahar — Android Black-Screen Investigation and Impeller Fix

**Date recorded:** 2026-12-24  
**Repository:** [HassanAmazighe2024/gps-bahar](https://github.com/HassanAmazighe2024/gps-bahar)  
**Status:** Owner-confirmed workaround; CI configuration verified in `.github/workflows/build.yml`.

## 1. Reported symptom

The owner reported that GPS Bahar sometimes showed a large black portion of the screen after leaving the app and returning, or after using some controls and overlays. Some controls also appeared unresponsive. The app is a Flutter Android GPS application.

## 2. Investigation history — distinguish hypotheses from the result

Gemini inspected the Dart code and raised several possible contributors:

- App lifecycle and GPS stream restart races when Android pauses and resumes the app.
- Rebuilding the compass widget tree with a lifecycle key.
- Recreating or retaining the `MapController` while switching between Compass and Map.
- Multiple `FloatingActionButton` widgets using the default Hero tag.
- Actions returning silently when `currentPos == null`.
- Dialog and bottom-sheet route transitions.

These are useful code-review observations, but they must not all be described as the proven cause of the black rendering area. Some relate to separate GPS/control behavior.

### Compass drawing test

The `CompassPainter`/`CustomPaint` drawing was temporarily removed as a diagnostic test. The owner reported that the black area remained. The custom compass drawing was therefore ruled out as the cause of that observed black area. The compass drawing was later restored; it was not permanently removed as the fix.

### In-page GPS card proposal

Gemini proposed replacing the GPS information `showDialog` with a card drawn inside a `Stack`, avoiding a dialog route close via `Navigator.pop()`. This was an attempted workaround, not the final confirmed solution. The current source still uses ordinary dialog/bottom-sheet navigation; the successful fix recorded below does not depend on replacing all dialogs.

## 3. Confirmed practical result

Gemini then identified Flutter's **Impeller** renderer as a likely source of the Android rendering issue and recommended disabling it.

**The owner confirmed that the black-screen problem disappeared after Impeller was disabled on the test device.**

This is the decisive device-level result recorded for this incident. It supports keeping Impeller disabled for the Android build used by this project. It does not prove that every Android device has the same GPU/rendering issue, or that Impeller is the cause of every possible black screen.

Impeller is part of Flutter's rendering engine; it is not a package to add or remove from `pubspec.yaml`.

## 4. How this repository keeps Impeller disabled

The repository does not preserve a conventional Android project directory as the source of truth for CI. Instead, `.github/workflows/build.yml` regenerates Android using:

```bash
flutter create --platforms=android --org=com.bahar.gps --project-name=gps_bahar --overwrite .
```

A local edit to a generated `android/app/src/main/AndroidManifest.xml` would not be reliable if CI recreates that file on every build.

The current workflow therefore performs the configuration **after** `flutter create`. Its Python step:

1. Adds `ACCESS_COARSE_LOCATION` and `ACCESS_FINE_LOCATION` if they are missing.
2. Inserts the following metadata inside the generated `<application>` element if it is not already present:

```xml
<meta-data
    android:name="io.flutter.embedding.android.EnableImpeller"
    android:value="false" />
```

3. Runs `flutter pub get`.
4. Builds the APK with `flutter build apk --release`.

This makes the workflow reapply the Impeller setting to each newly generated Android manifest. **Do not remove this step or move it before `flutter create`** without replacing it with an equivalent persistent configuration.

### Alternative local build switch

Gemini also mentioned this command for a local build:

```bash
flutter build apk --release --no-enable-impeller
```

That is an alternative build-time switch. The repository's current CI solution uses the Android manifest metadata instead; the workflow's actual command remains `flutter build apk --release`.

## 5. Current source-code implications

- The fix is in the generated Android configuration performed by CI, not in the compass painter.
- Do not remove `CompassPainter` or `CustomPaint` as a supposed Impeller fix.
- Do not rewrite all dialogs or buttons solely because of this incident.
- Keep the separate GPS lifecycle protections: they address GPS stream reliability, not the confirmed rendering workaround.
- The OpenStreetMap tile URL/network path is a separate concern from the black-screen rendering issue.

## 6. Verification checklist for future changes

After changing the build workflow or Flutter version:

- [ ] Inspect `.github/workflows/build.yml` and confirm the metadata insertion still runs after `flutter create`.
- [ ] Inspect the generated `android/app/src/main/AndroidManifest.xml` in the CI job and confirm `EnableImpeller=false` is inside `<application>`.
- [ ] Confirm the GitHub Actions Android Release job succeeds and uploads `gps-bahar-apk`.
- [ ] Install the resulting APK and test opening/closing GPS information, opening/closing MENU, switching Compass/Map, leaving the app and returning, and GPS updates after resume.
- [ ] If the issue returns, capture Android logcat and inspect the generated manifest before changing widgets or drawing code.

A successful CI build is not the same as a real-device rendering test. Record the exact build and device test result when one is performed.

## 7. Related project records

- [`.github/workflows/build.yml`](.github/workflows/build.yml) — persistent Android CI configuration.
- [`ARCHITECTURE.md`](ARCHITECTURE.md) — current build process and implementation status.
- [`DEVELOPMENT_HISTORY.md`](DEVELOPMENT_HISTORY.md) — chronological investigation history.
- [`CHANGELOG.md`](CHANGELOG.md) — concise project change record.
