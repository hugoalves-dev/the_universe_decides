# Large Dice Preview and Renderer Fallback Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [x]`) syntax for tracking.

**Goal:** Make large dice animations transparent and keep valid results visible if the renderer fails.

**Architecture:** Keep complete results in the existing Flutter state and serialize a balanced sample of up to 10 dice only for the 3D renderer. Add a small preview badge, a static 2D sample if the renderer fails, and a non-blocking localized fallback note; distinguish renderer failure from value-fetch failure.

**Tech Stack:** Flutter, Dart, Riverpod, Flutter gen-l10n, existing JS bridge contract.

**Spec:** `docs/superpowers/specs/2026-12-03-large-dice-preview-ux-design.md`

## Global Constraints

- Preserve every fetched die result, total, details, and history.
- Keep the animation sample at or below 10 dice and include each selected die type for large mixed rolls.
- Do not interrupt users with a renderer-error modal or snackbar.
- Preserve the current 3-second skip affordance and 12-second renderer timeout.
- Update the semantic patch version once, preserve the build number, and replace all previous `CHANGELOG.xml` notes with localized notes for this change.
- Keep shared Dart imports compatible with Android, iOS, and web.

## Review Focus

- Mixed dice groups remain represented in the capped sample — test a large mixed roll.
- Sampling uses values spread through each full group — test against first-result-only sampling.
- Fetch failure never presents stale results as the new roll — test a fetch failure after a prior success.
- Renderer timeout or bridge failure preserves current results and records history once — test both completion paths.
- The static fallback fits a compact 360x640 viewport without overflow — test the failed-renderer state at that size.
- Skip remains a normal completion without a failure notice — test the existing skip flow.

---

### Task 1: Balanced animation sample

**Files:**
- Modify: `lib/dice/dice_roll_request.dart`
- Test: `test/dice/dice_roll_request_test.dart`

- [x] Add failing tests for small-roll passthrough, 10-die cap, even sampling, and balanced mixed-side sampling.
- [x] Implement deterministic proportional allocation across die-side groups and spread sample indices through each group.
- [x] Verify the full original `results` list and notation are unchanged.
- [x] Run `flutter test test/dice/dice_roll_request_test.dart`.

### Task 2: Preserve valid results when animation fails

**Files:**
- Modify: `lib/controllers/dice_roll_controller.dart`
- Modify: `lib/screens/dice_roll_screen.dart`
- Modify: `lib/dice/dice_bridge_message.dart`
- Modify: `assets/dice/bridge.js`
- Test: `test/dice_roll_screen_test.dart`
- Test: `test/controllers/dice_roll_controller_test.dart`
- Test: `test/dice/dice_bridge_message_test.dart`, `test/dice/dice_bridge_test.cjs`

- [x] Add failing tests for bridge timeout/error classification, fetched results remaining visible, static fallback labels, and history recording after renderer failure/timeout.
- [x] Distinguish animation unavailability from fetch failure and clear prior results when a new fetch starts.
- [x] Route bridge errors, missing final frames, and Flutter silence timeout through the fallback state. Preserve a rendered forced final pose and keep skip as normal completion.
- [x] Verify the result remains available and a new roll can start after fallback.
- [x] Run the two targeted test files.

### Task 3: Explain the preview without blocking the screen

**Files:**
- Modify: `lib/screens/dice_roll_screen.dart`
- Modify: `lib/l10n/app_*.arb`
- Generate: `lib/l10n/generated/app_localizations*.dart`
- Test: `test/dice_roll_screen_test.dart`

- [x] Add failing widget tests for the preview badge only on sampled rolls, the static sample on fallback, and the inline notice.
- [x] Add localized strings in all nine supported locales and regenerate localizations.
- [x] Place the preview badge in a reserved strip above the arena and the fallback note under the result; static fallback chips include each sampled die type and value.
- [x] Keep screen-reader text and avoid snackbar/modal interruptions.
- [x] Run `flutter test test/dice_roll_screen_test.dart`.

### Task 4: Version, release notes, and PR validation

**Files:**
- Modify: `pubspec.yaml`, `CHANGELOG.xml`
- Modify: `test/_capture_test.dart`, `test/_captures/dice.png`
- Validate: relevant dice tests, `flutter analyze`, Android build, Android API 35 emulator.

- [x] Increment the patch version once and preserve the Android build number.
- [x] Replace the previous changelog block with the new localized behavior notes.
- [x] Run relevant tests, analyzer, web build, and Android build; verify the badge, failure fallback, and normal skip on the emulator. Refresh the dice golden and stub optional audio/preferences in the capture harness.
- [x] Review the final diff and open a separate PR against `dev`, based on the current head of PR #110.
