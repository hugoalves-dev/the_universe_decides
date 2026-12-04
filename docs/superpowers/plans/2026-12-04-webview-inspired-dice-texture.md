# WebView-Inspired Dice Texture Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Give the standalone d6/d20 PoC a textured purple-and-gold finish similar to the production WebView.

**Architecture:** Generate one Canvas atlas for d6 and one for d20, map each face's vertices into the cell for its result value, and share each texture/material across the roll. Correct outward normals and deterministic UVs keep text on the intended faces; PBR lighting adds facet highlights.

**Tech Stack:** Flutter 3.50, Dart, `flutter_scene` 0.24.6, `flutter_scene_rapier` 0.5.2, Flutter test, Android API 35 emulator.

**Spec:** `docs/superpowers/specs/2026-12-04-webview-inspired-dice-texture-design.md`

## Global Constraints

- Keep the PoC standalone; no production app integration or new dependencies.
- Keep result calculation, face values, physics, and local secure randomness unchanged.
- Generate only two atlas textures (one for each die type) and reuse them across that roll.
- Keep the gold values legible and inside their assigned atlas cells.

## Review Focus

- All d6/d20 values map to unique cells inside the atlas — unit-test each grid and bounds.
- UVs for horizontal cube faces and all d20 triangles remain non-degenerate and within their cell — unit-test face UVs.
- Grain and edge highlights stay subtle and do not overlap the number — inspect emulator captures.
- PBR highlights remain visible during motion and when settled — roll both die types on API 35.
- The APK still builds for x86_64 emulator and arm64 device — build both release ABIs.

---

### Task 1: Atlas cells and face UVs

**Files:**
- Modify: `poc/flutter_scene_dice/lib/dice_geometry.dart`
- Test: `poc/flutter_scene_dice/test/dice_scene_poc_test.dart`

- [x] Add failing tests for unique/in-bounds d6 and d20 atlas cells, including inset borders.
- [x] Add failing tests for non-degenerate UVs on d6 top/bottom faces and every d20 triangle.
- [x] Implement the minimal cell and UV helpers and pass the tests.

### Task 2: Textured PBR dice

**Files:**
- Modify: `poc/flutter_scene_dice/lib/main.dart`
- Modify: `poc/flutter_scene_dice/pubspec.yaml`

- [x] Generate deterministic purple/gold Canvas atlases once at scene initialization.
- [x] Replace the vector-label child mesh with per-face atlas UVs and one shared PBR material per shape.
- [x] Set the WebView-inspired palette, restrained texture detail, mip settings, and PBR gloss.
- [x] Bump the standalone PoC version to `1.2.0+1` and pass unit tests/analyzer.

### Task 3: Docs and visual validation

**Files:**
- Modify: `poc/flutter_scene_dice/README.md`

- [x] Document the new textured finish and the WebView palette.
- [x] Build x86_64 and arm64 release APKs; install on Android API 35 and inspect d6/d20 before, during, and after rolls.
- [x] Capture and compare the emulator screenshots with the previous flat version.
- [ ] Review, commit, and update PR #111.
