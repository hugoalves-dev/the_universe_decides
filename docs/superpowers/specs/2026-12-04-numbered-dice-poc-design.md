# Numbered Dice PoC Design

## Intent

Print each die value directly on its 3D face in the standalone Flutter Scene + Rapier PoC. A number must stay attached to its face while the die moves, and the settled top face must agree with the value reported by the PoC.

## Goals

- Show values 1–6 on every d6 face and 1–20 on every d20 face.
- Keep labels high contrast and large enough to read in the existing Android scene.
- Keep the labels in the same mesh/material path as the dice so physics rotates them naturally.
- Keep the result calculation and secure local randomness unchanged.

## Non-goals

- Integrating the PoC renderer into the production app.
- Replacing the current dice geometry or physics backend.
- Matching a commercial d20's traditional opposite-face numbering arrangement; labels must match the PoC's existing face values.

## Approaches

1. **Texture atlas with per-face UVs:** initially chosen for one shared texture and few draw calls. The first API 35 release build showed atlas borders as stripes and no legible labels, so this approach is rejected for this PoC unless the UV/texture pipeline is separately fixed.
2. **A label mesh/widget per face:** easy to style independently, but adds up to 400 face label objects for 20 d20s and separate draw work.
3. **Segment glyph geometry in a shared child mesh (chosen):** draw high-contrast seven-segment digits as small polygons offset just above each face in one unlit overlay mesh, attached as a child to each die node. The geometry/material are shared across dice in a roll, so 20 dice need only 20 extra child nodes/draws instead of 400 per-face widgets. This avoids texture sampling and uses a compact digital numeral style.

## Design

Use pure helpers to map each supported die value to its digit list and each digit to its seven-segment mask. Build the label mesh from pale numeral strokes using each face's local right/up basis, offset slightly along the face normal to avoid z-fighting, and attach a child node to the physics-driven die node. Share the immutable label mesh for dice of the same shape. Keep face values, physics, and randomness unchanged. Tests cover all supported values and segment masks. Emulator validation checks d6 and d20 while rolling and at rest.

The standalone PoC app version moves from `1.0.0+1` to `1.1.0+1`; its dependencies stay unchanged. This does not alter the production app version or release notes.
