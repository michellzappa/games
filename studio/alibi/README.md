# ALIBI pixel studio

A live page that draws ALIBI cases as top-down pixel art. The board is built
from the case grid: a floor per room, a back wall above the top row, a short
wall where a room meets another room to its north, thin side walls, then
furniture and people drawn row by row so a lower sprite overlaps the one
above. Same case, same picture.

Run it:

```
python3 -m http.server -d studio/alibi 8765
```

Then open http://localhost:8765. `?case=4` opens a case directly.

## Parts

- `cases.json`: five cases from the app's own generator and seeds (Cottage 1
  and 2, Manor 1 and 2, Grand Hotel 1). Rebuild with
  `scripts/alibi-export-cases.sh` after a generator change.
- `sheets/*.png`: four 4 by 4 sheets that Codex image generation drew from
  the prompts in `sheets/*.txt` (floors, walls, furniture, people). Redraw
  one with `scripts/alibi-art.sh <sheet>`.
- The page cuts each sheet cell into a 32 by 32 tile: every art pixel is the
  most common colour in the middle of its block, which snaps the model's
  soft pixels onto a clean grid. Magenta becomes transparent.

Two detail levels: `Detail` picks 64 px (the `*-hd.png` sheets, prompts
`*-hd.txt`) or 32 px (the first sheets). A sheet with no hd version is cut
at 64 px from the first sheet. Only `people-hd.png` exists so far: the other
three hd runs stopped when the Codex workspace ran out of credits. Redraw
one with `scripts/alibi-art.sh <sheet>-hd`.

The cell order inside each sheet is fixed in `index.html` (`FLOOR`, `WALL`,
`FURNITURE`). A prompt that reorders a sheet must change those tables too.
Room names map to a floor and a wallpaper in `ROOMS`.
