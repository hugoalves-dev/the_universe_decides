# Large Dice Preview and Renderer Fallback

## Context

`DiceRollRequest` keeps every fetched value in Flutter, but currently serializes only the first die to the 3D renderer whenever a roll contains more than 10 dice. The screen does not identify this as a preview. A renderer failure also sets `animationError`, which currently hides the valid total even though the fetched results remain in state.

## Goal

Keep large rolls responsive while making the animation's limited scope clear and keeping valid results visible when the renderer fails or times out.

## Chosen behavior

- Animate at most 10 dice. For mixed-side rolls, include at least one die from each selected side group and distribute the remaining sample proportionally across groups. Choose values at even intervals within each group.
- Keep the original notation, every fetched result, details, total, and history in Flutter unchanged.
- When the renderer receives a sample, show a small localized badge in a reserved strip above the arena such as “Dice preview · 10 of 198”. Do not show this badge for rolls of 10 or fewer dice; the strip keeps it from covering moving dice.
- When the renderer fails or cannot produce a final frame, cover the WebView with static dice chips made from the same sampled values and side types, and show a quiet inline notice. Keep the full result summary, details, and history available below. Do not show this fallback for a user-requested skip or a fetch failure.
- Make the bridge report its internal 10-second forced completion as a timeout separately from natural completion. Keep the forced final 3D pose if it rendered; use the static preview only when no final frame was rendered. Treat bridge `error` messages as renderer failures.
- Keep the existing skip control, 3-second reveal delay, and 12-second renderer timeout.

## Out of scope

- Simulating every die in a large roll.
- Changing dice selection behavior or the result-generation service.
- Replacing the existing WebView renderer or changing the animation protocol.

## Acceptance criteria

1. Rolls of 10 or fewer serialize every die and show no preview badge.
2. A larger homogeneous roll serializes 10 actual results distributed across the full result list.
3. A large mixed roll serializes a balanced sample containing every selected die type, with valid side values.
4. Flutter retains and displays all original results, details, and total after a renderer timeout or failure; controls are released and history is recorded once.
5. Renderer failure replaces the blank WebView with static dice chips containing the exact animation-sample side types and values, and produces a localized, non-blocking inline notice.
6. A bridge-forced completion is marked as timed out; if its forced frame rendered, keep the 3D pose, otherwise use the static sample. Natural completion and user skip remain normal completion.
7. The static fallback and result fit a compact portrait viewport without overflow.
8. The preview badge and fallback notice are localized for every app locale and accessible to screen readers. No modal or snackbar interrupts the user.
9. The standalone Flutter Scene PoC remains in PR #111; this change is a separate PR against `dev`, stacked on PR #110.
