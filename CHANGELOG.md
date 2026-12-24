# Changelog — GPS Bahar

This file records meaningful repository changes in reverse chronological order. Keep entries concise and factual. Do not list planned work as completed work.

## 2026-12-24

### Follow-up fixes: GPS permission and responsive layout
- Request foreground location permission before checking whether the device location service is enabled; show a clear GPS status and provide a tap path to Android app/location settings.
- Add ACCESS_COARSE_LOCATION and ACCESS_FINE_LOCATION to the generated Android manifest during CI, after `flutter create` regenerates the Android project.
- Use LayoutBuilder-derived dimensions, Flexible/FittedBox, and a size-constrained compass dial so the four data boxes and controls adapt to available height while preserving the approved visual structure.
- CI build, static analysis, and on-device rendering verification remain pending.

### Bug fixes
- Build only the active Compass or Map page instead of keeping both page trees in an `IndexedStack`.
- Recreate the map controller when opening the map.
- Retain and cancel the GPS position-stream subscription with the page lifecycle, retry GPS initialization on app resume when no subscription is active, and validate coordinates before applying them.
- Preserve the existing visual layout and compass drawing. On-device confirmation of the reported black rendering area is still pending.

### Agent Skills
- Added eight selected upstream Flutter and Dart Agent Skills under `.agents/skills/`.
- Added an index with upstream sources, intended use, and compatibility cautions.
- Updated `AGENTS.md` and `README.md` to explain how coding agents should consult the skills.
- No Dart source, UI, GPS behavior, package dependencies, or build workflow was changed.

### Documentation
- Added `AGENTS.md` with mandatory project-specific instructions for AI coding agents and contributors.
- Added `DEVELOPMENT_RULES.md` with the required inspection, implementation, debugging, and verification workflow.
- Added `ARCHITECTURE.md` describing the verified current code, data flow, CI build process, limitations, and the separate approved target design.
- Added this `CHANGELOG.md`.
- Updated `README.md` to link the project documentation.

### Scope and verification
- Documentation-only change. No Dart source, UI, GPS behavior, dependencies, or build workflow were changed.
- No Flutter analysis, tests, APK build, or on-device test was run as part of this documentation update.


### Navigation and rendering diagnostics — 2026-12-24
- Add destination selection from map taps and saved points; calculate distance and ETA to the selected destination.
- Keep GPS COG as movement direction and draw the active destination leg.
- Stop/restart the GPS stream across app lifecycle transitions and rebuild the compass paint subtree after resume.
- Log Flutter framework and platform errors for logcat diagnosis. Black-screen root cause remains unconfirmed pending device logs and on-device testing.
