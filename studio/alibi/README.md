# ALIBI pixel studio

A live page that draws ALIBI cases as top-down pixel art. The board is built
from the case grid: a floor per room, a back wall above the top row, a short
wall where a room meets another room to its north, thin side walls, then
furniture and people drawn row by row so a lower sprite overlaps the one
above. Same case, same picture.

Run it:

```
python3 -m http.server 8765
```

Run it from the repo root, then open http://localhost:8765/studio/alibi/. The
page reads the tiles the app ships, in `ALIBI/Resources/Pixel`. `?case=4`
opens a case directly; `?loud` starts with full-colour floors.

## Parts

- `cases.json`: five cases from the app's own generator and seeds (Cottage 1
  and 2, Manor 1 and 2, Grand Hotel 1). Rebuild with
  `scripts/alibi-export-cases.sh` after a generator change.
- `sheets/*.png`: four 4 by 4 sheets that Codex image generation drew from
  the prompts in `sheets/*.txt` (floors, walls, furniture, people). Redraw
  one with `scripts/alibi-art.sh <sheet>`.
- `scripts/alibi-bake-pixel.swift` cuts the sheets into 64 px tiles and
  applies the art rules (issues #24 to #27): magenta keyed out, furniture
  fitted inside its cell, one shared 48 colour palette, a 1 pixel outline on
  furniture and people, and a seamless repeat per floor (its own period, or a
  mirrored 2 by 2 block when it has none). The app and this page both draw
  from its output.
- Every sprite uses one camera: orthographic, facing north, looking down at
  about 45 degrees, square on, never rotated. The furniture prompt says so.


The cell order inside each sheet is fixed in `index.html` (`FLOOR`, `WALL`,
`FURNITURE`). A prompt that reorders a sheet must change those tables too.
Room names map to a floor and a wallpaper in `ROOMS`.
