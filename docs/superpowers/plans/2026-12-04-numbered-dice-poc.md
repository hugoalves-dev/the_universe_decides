# Numbered Dice PoC Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Render a readable value on every d6 and d20 face in the standalone Flutter Scene PoC.

**Architecture:** Generate one unlit seven-segment numeral mesh per die shape, attach it as a child to each physics-driven die node, and share the geometry across dice. Per-face basis vectors and a small normal offset keep each label attached and clear of the face surface.

**Tech Stack:** Flutter 3.50, Dart, `flutter_scene` 0.24.6, `flutter_scene_rapier` 0.5.2, Flutter test, Android API 35 emulator.

**Spec:** `docs/superpowers/specs/2026-12-04-numbered-dice-poc-design.md`

## Global Constraints

- Keep the PoC standalone; do not change production app dice flows or dependencies.
- Keep the existing d6/d20 result values and secure local random source unchanged.
- Keep one label mesh per die shape and share it across dice; do not add per-face scene nodes.
- Keep digit and face-value mapping deterministic.

## Review Focus

- d6 and d20 labels match the values returned by `_topFace` — unit-test digit mapping for all values 1–20.
- Segment masks contain only valid strokes and render visible digits — unit-test masks and verify on emulator.
- Labels remain attached through rigid-body motion and visible after settling — roll both types on API 35 emulator.
- Existing test and release build remain green — run the PoC test/analyze/build commands.

---

### Task 1: Deterministic die digit glyphs

**Files:**
- Modify: `poc/flutter_scene_dice/lib/dice_geometry.dart`
- Test: `poc/flutter_scene_dice/test/dice_scene_poc_test.dart`

- [x] Add failing tests for all face values 1–20 mapping to their digits and valid seven-segment masks.
- [x] Implement the pure digit/value helpers and pass those tests.

### Task 2: Numbered face geometry

**Files:**
- Modify: `poc/flutter_scene_dice/lib/main.dart`
- Modify: `poc/flutter_scene_dice/pubspec.yaml`

- [x] Remove atlas generation and UV mapping after recording the emulator failure evidence.
- [x] Add high-contrast digit strokes to one unlit child mesh per die shape, with a small normal offset.
- [x] Fix the cross-product helper and test outward normals for cube and d20 faces.
- [x] Increment the standalone PoC minor version to `1.1.0+1`.
- [x] Run the PoC tests and analyzer; resolve any failures.

### Task 3: Documentation and visual validation

**Files:**
- Modify: `poc/flutter_scene_dice/README.md`

- [x] Document that face numerals are now printed on the 3D dice.
- [x] Build and install on Android API 35 x86_64; capture d6 and d20 rolls and inspect legibility and mapping.
- [x] Build the updated release APK for Android arm64.
- [x] Review the diff, commit, and update PR #111.
