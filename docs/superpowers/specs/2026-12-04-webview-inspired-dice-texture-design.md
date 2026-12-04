# WebView-Inspired Dice Texture Design

## Intent

Make the standalone Flutter Scene dice feel less flat and visually closer to the production WebView: deep purple faces, warm gold numbers, subtle surface detail, and light catching the facets.

## Goals

- Keep each printed number readable and matching the face value returned by the PoC.
- Use the WebView palette: purple `#4B2F8C`, pale-gold labels `#FCE38A`, and soft lavender highlights.
- Add restrained grain and bevel-like face highlights so the surface has texture without making the numbers noisy.
- Use scene lighting/specular response to give the generated face texture a more dimensional finish.
- Generate and reuse one atlas/material per die type during each roll; preserve the existing physics and result logic.

## Non-goals

- Change production dice behavior or the WebView renderer.
- Add image assets, third-party packages, or a new geometry/physics backend.
- Recreate WebView's chamfered mesh exactly; this iteration textures the existing PoC geometry.

## Approaches

1. **Canvas atlas plus PBR material (chosen):** draw the existing purple/gold face treatment into one atlas per die type, add restrained procedural grain/bevel highlights, map faces through UVs, and let the PBR material respond to scene lights. This follows the WebView's own per-face Canvas material approach while keeping one shared texture/material per die type.
2. **Static authored image atlases:** could provide hand-painted detail, but duplicates labels and face ordering in binary assets and is harder to keep aligned with generated faces.
3. **Leave vector labels and add a separate noise overlay mesh:** creates another draw path while the existing seven-segment labels remain visually flat.

## Design

Use a deterministic atlas: 3×2 cells for d6 and 5×4 for d20. Draw a dark violet gradient, a fine low-contrast speckle pattern, a restrained edge highlight, and a centered gold numeral with a dark shadow and a small light highlight. Map each face's UVs into an inset atlas cell, use a capped mip chain to prevent neighboring labels bleeding, and apply the atlas to a moderately glossy PBR material. Canvas generation happens once per die type after Scene/GPU initialization, not per frame or per die.

The standalone PoC app version advances from `1.1.0+1` to `1.2.0+1`; dependencies and the production app version stay unchanged.
