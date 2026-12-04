# Plan: Remove runtime blur from window backdrop

## Context
`assets/scenes/app.tscn` renders a blurred game-frame backdrop behind the 9:16 playfield via two passes:
1. `BlurViewport` (270x480) runs `bar_blur.gdshader` (5x5 binomial kernel) over the game viewport texture.
2. `Backdrop` runs `bar_bg.gdshader` over the blur viewport texture (cover crop, darken, desaturate, vignette).

The blur pass is the lag source on web/mobile. Platform rules forbid a flat color backdrop, and horizontal stretching breaks balance, so we keep a game-frame-derived backdrop but drop the blur computation.

## Decision
Replace the blurred backdrop with a cheap low-resolution copy of the game frame:
- Keep `BlurViewport` at 270x480 as a downsample target (rendering a full-res texture into a small viewport is cheap and gives a soft, pixelated cover).
- Remove `bar_blur.gdshader` from the pipeline: `BlurRect` becomes a plain `TextureRect` (no material) just copying `_game_viewport` texture.
- `bar_bg.gdshader` stays (cover crop, darken, desaturate, vignette) — it samples the already-low-res blur viewport texture, so no heavy blur math remains.
- Keep game viewport 16:9 / design size untouched.

## Changes
1. `assets/scenes/app.tscn`
   - Remove `ext_resource` for `bar_blur.gdshader`.
   - Remove `ShaderMaterial_blur` sub_resource.
   - `BlurRect`: drop `material = SubResource("ShaderMaterial_blur")`.
2. `assets/scripts/app_frame.gd`
   - No functional change required; `_bind_viewport_textures()` already assigns textures. Ensure `_blur_rect` material left null (default). Optionally remove unused `_blur_rect` material access — none exists.

## Risks
- Backdrop becomes pixelated rather than smoothly blurred; acceptable and arguably fits arcade aesthetic. If too harsh, raise BlurViewport size slightly (e.g. 360x640) — still cheaper than 5x5 blur.
- `bar_blur.gdshader` file left unused; harmless. Could delete later.

## Validation
- Run game in editor and web export; confirm backdrop still fills side bars, playfield stays 9:16, no blur shader in frame profiler.
- Check `_layout()` still updates `window_size` on backdrop material.
