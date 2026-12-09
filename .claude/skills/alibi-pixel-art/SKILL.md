---
name: alibi-pixel-art
description: Generate, edit, bake, and preview ALIBI 4x4 game art sheets and app icons using Google Nano Banana 3 (gemini-nano-banana-3) from first principles.
---

# ALIBI Game Art (Nano Banana 3)

## Model, Key, and Billing

- **Model ID:** `gemini-nano-banana-3` (`POST https://generativelanguage.googleapis.com/v1beta/models/gemini-nano-banana-3:generateContent`).
- **Output settings:** `aspectRatio: "1:1"`, `imageSize: "2K"` (`2048x2048`), `responseModalities: ["TEXT", "IMAGE"]`.
- **Native formats:** NB3 returns native 4-channel RGBA PNG (`color_type=6`) for `furniture` and `people` when prompted for transparent backgrounds, and JPEG (`image/jpeg`) for opaque `floors` and `walls` (converted locally to PNG via `sips -s format png`).
- **API key lookup order** in `scripts/alibi-art-nb3.py` (never print or commit the secret):
  1. `GEMINI_API_KEY` environment variable.
  2. `.env` in repo root (gitignored by `.gitignore`).
  3. macOS Keychain generic password service `GEMINI_API_KEY` (account `mz`).
- **Google AI Ultra billing:** Account `michellzappa@gmail.com` (`ULTRA`), project `utopian-saga-441419-s9` (`My First Project`), billing account `01CA24-FD080C-C30B1D` (`Tier 1`). Prepay accounts require a cash balance above `$0` before monthly Google Developer Program GCP credits apply to usage. Manage prepay top-ups in Chrome or Safari (`https://aistudio.google.com/billing`) because `cmux`'s embedded WKWebView stalls on the Google Payments widget.

## Themes and Prompt Folders

Every theme generates 4 sheets (`floors`, `walls`, `furniture`, `people`) saved as `*-hd.png` from `*-hd.txt` prompts, baked at `128 px` crisp pixel art with a shared 128-colour world palette:

| Theme | Prompt & sheet folder |
| --- | --- |
| `classic` | `studio/alibi/sheets` |
| `chalet` | `studio/alibi/sheets/chalet` |
| `haunt` | `studio/alibi/sheets/haunt` |
| `liner` | `studio/alibi/sheets/liner` |
| `masque` | `studio/alibi/sheets/masque` |
| `neon` | `studio/alibi/sheets/neon` |
| `space` | `studio/alibi/sheets/space` |
| `tomb` | `studio/alibi/sheets/tomb` |
| `west` | `studio/alibi/sheets/west` |

## First-Principles House Style and Generation Workflow

1. **Unified house style (`HOUSE_STYLE`):** Crisp modern 16/32-bit indie top-down pixel art (`128x128` art pixels per cell, `4x4` image pixel blocks on `2048x2048`), hard pixel edges, zero anti-aliasing or blur, 3-to-4-tone shading, gentle top-left key light, shared 64-128 colour palette, and a 1-art-pixel dark outline (`#1E1822`) on foreground pieces while floors stay quieter.
2. **Locked camera — Plan-Oblique Top-Down Orthographic:** Square axis-aligned grid, parallel projection with zero converging vanishing-point lines. Horizontal planes (floors, rugs, tabletops, wall caps) read at ~45° from above; vertical faces (north walls, front faces of furniture, standing people) face strictly head-on south with zero side faces and zero 3/4 diagonal rotation. Standing characters are big-headed ~2-head-tall chibi figures at uniform `80%` cell height; slot 14 (victim) and slot 15 (floor outline) show a matching chibi figure lying horizontally left-to-right on the floor plane under the same ~45° parallel camera.
3. **3-stage reference chain (no legacy mockup attached by default):**
   - **Stage 1 (`walls`):** Text-only first principles, establishing the theme's pixel grid and palette.
   - **Stage 2 (`floors`):** Attaches `[walls-hd.png]` so floors match the walls' pixel grid and shared palette while staying quiet, low-saturation (`~0.42–0.55` in play), and low-contrast (`~0.76`) with no puddles, footprints, or landmarks.
   - **Stage 3 (`furniture`, `people`):** Attaches `[walls-hd.png, floors-hd.png]` on native 4-channel transparent RGBA (`--bg transparent`) so every prop and character belongs to the exact same game world.
4. **Slot invariants & board rules:** Keep the 4x4 grid aligned to `studio/alibi/index.html` (`FLOOR`, `WALL`, `FURNITURE`). Never use `cook`, `chef`, `hat`, or `moustache` in `people` prompts (even negative mentions trigger the cartoon chef trope). Windows live on the north back wall only (`r == 0`) and doors sit only in north wall faces (no vertical door gaps or side/bottom window strips).

## Commands

- **Generate one sheet:** `scripts/alibi-art.sh <sheet>` (classic) or `scripts/alibi-art.sh <theme> <sheet>`
- **Generate specific themes/sheets:** `python3 scripts/alibi-art-nb3.py --themes neon chalet --sheets floors walls`
- **Regenerate all 9 themes (36 sheets):** `python3 scripts/alibi-art-nb3.py --all --workers 3`
- **Spot-edit one cell without re-rolling the whole sheet:** `python3 scripts/alibi-art-nb3.py --theme neon --sheets people --edit "Replace ONLY Row 1 Column 3 ..."`
- **Bake to `ALIBI/Resources/Pixel`:**
  - Classic: `CLANG_MODULE_CACHE_PATH=/tmp/clang-cache swift -module-cache-path /tmp/swift-cache scripts/alibi-bake-pixel.swift`
  - Skin: `CLANG_MODULE_CACHE_PATH=/tmp/clang-cache swift -module-cache-path /tmp/swift-cache scripts/alibi-bake-pixel.swift <theme>`
- **Regenerate app icons & Settings previews after baking:**
  - `swift scripts/generate-alibi-icon.swift ALIBI/Resources/Assets.xcassets/AppIcon.appiconset/Icon-1024.png`
  - `swift scripts/generate-alibi-icon.swift alibi-<skin> ALIBI/Resources/Assets.xcassets/AppIcon<Skin>.appiconset/Icon-1024.png`
  - Update each matching `IconPreview<Skin>.imageset` with `sips -Z 180`.
- **Preview in browser:** Serve repo root (`python3 -m http.server 8765`) and open `http://localhost:8765/studio/alibi/?theme=chalet&raw`.
