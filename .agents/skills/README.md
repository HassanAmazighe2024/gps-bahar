# GPS Bahar — Agent Skills

This directory contains selected upstream Agent Skills for Flutter and Dart development.

## Flutter skills
- [flutter-fix-layout-issues](flutter-fix-layout-issues/SKILL.md) — diagnose and fix Flutter layout constraint errors.
- [flutter-add-widget-test](flutter-add-widget-test/SKILL.md) — write focused widget tests.
- [flutter-build-responsive-layout](flutter-build-responsive-layout/SKILL.md) — build layouts that adapt to available space.
- [flutter-apply-architecture-best-practices](flutter-apply-architecture-best-practices/SKILL.md) — architectural guidance for changes that genuinely require it; do not use it as permission for unsolicited refactoring.

## Dart skills
- [dart-run-static-analysis](dart-run-static-analysis/SKILL.md) — run and interpret Dart static analysis.
- [dart-add-unit-test](dart-add-unit-test/SKILL.md) — write focused Dart/Flutter unit tests.
- [dart-resolve-package-conflicts](dart-resolve-package-conflicts/SKILL.md) — diagnose dependency resolution conflicts.
- [dart-write-documentation](dart-write-documentation/SKILL.md) — document public Dart APIs.

## Upstream sources
- Flutter: https://github.com/flutter/agent-plugins
- Dart: https://github.com/dart-lang/skills

The skill files are copied from the upstream repositories. Review upstream changes before updating these copies.

## Project-specific rules take precedence
Always read the repository's `AGENTS.md`, `DEVELOPMENT_RULES.md`, and `ARCHITECTURE.md` before making changes. These project documents define GPS Bahar's approved UX, marine-data safety constraints, scope limits, and verification workflow.

Skills provide general implementation guidance; they do not authorize broad refactors, dependency changes, UI redesigns, or feature additions that the project owner has not requested.

Some upstream examples may use APIs, packages, or tools that differ from this repository's Flutter version and dependencies. Treat examples as patterns, verify API compatibility, and adapt them to the actual project. Never add a package just because a skill example imports it.
