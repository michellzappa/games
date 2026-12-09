#!/usr/bin/env python3
"""Generate or edit ALIBI pixel art sheets with Google Nano Banana 3.

Examples:
  python3 scripts/alibi-art-nb3.py --theme neon --sheets floors walls
  python3 scripts/alibi-art-nb3.py --all
  python3 scripts/alibi-art-nb3.py --theme neon --sheets people --edit "Replace cell (2,2) with a neon DJ wearing cyan visor."
"""

from __future__ import annotations

import argparse
import base64
from concurrent.futures import ThreadPoolExecutor, as_completed
import json
import os
import pathlib
import re
import struct
import subprocess
import sys
import time
import urllib.error
import urllib.request
import zlib

MODEL = "gemini-nano-banana-3"
ENDPOINT = f"https://generativelanguage.googleapis.com/v1beta/models/{MODEL}:generateContent"
PNG_MAGIC = b"\x89PNG\r\n\x1a\n"
SHEETS = ("floors", "walls", "furniture", "people")
HOUSE_STYLE = (
    "ALIBI house style: crisp modern 16/32-bit indie top-down pixel art "
    "(like cozy detective RPGs and Stardew Valley). "
    "Strict 128x128 art pixels per cell (each art pixel rendered as a clean square block of 4x4 image pixels on the 2048x2048 sheet). "
    "Hard crisp pixel edges, zero anti-aliasing, zero smooth gradients, zero painterly blur, zero photorealism. "
    "3-to-4-tone cel-shaded pixel clusters with consistent gentle top-left key light and a shared cohesive palette of about 64-128 colours. "
    "Foreground sprites (furniture and people) carry a crisp 1-art-pixel dark outline (#1E1822) and chunky readable silhouettes; "
    "floors and walls stay quieter and lower-contrast with no heavy outlines."
)

THEME_MOCKUPS = {
    "classic": "studio/alibi/mockups/reference-manor-2.png",
    "chalet": "studio/alibi/mockups/ski-chalet.png",
    "haunt": "studio/alibi/mockups/haunted-castle.png",
    "liner": "studio/alibi/mockups/ocean-liner.png",
    "masque": "studio/alibi/mockups/masquerade.png",
    "neon": "studio/alibi/mockups/neon-megablock.png",
    "space": "studio/alibi/mockups/space-station.png",
    "tomb": "studio/alibi/mockups/desert-dig.png",
    "west": "studio/alibi/mockups/frontier-town.png",
}


def repo_root() -> pathlib.Path:
    return pathlib.Path(__file__).resolve().parent.parent


def load_api_key(root: pathlib.Path) -> str:
    env_key = os.environ.get("GEMINI_API_KEY", "").strip()
    if env_key:
        return env_key
    candidates = [
        root / ".env",
        pathlib.Path("/Users/mz/Dev/_/ios-est/.env"),
    ]
    for path in candidates:
        if path.is_file():
            for line in path.read_text(encoding="utf-8").splitlines():
                if line.startswith("GEMINI_API_KEY="):
                    val = line.split("=", 1)[1].strip().strip('"').strip("'")
                    if val:
                        return val
    try:
        out = subprocess.check_output(
            ["security", "find-generic-password", "-s", "GEMINI_API_KEY", "-w"],
            text=True,
            stderr=subprocess.DEVNULL,
        ).strip()
        if out:
            return out
    except Exception:
        pass
    raise RuntimeError("GEMINI_API_KEY not found in env, .env, or macOS Keychain")


def sheet_dir(root: pathlib.Path, theme: str) -> pathlib.Path:
    base = root / "studio/alibi/sheets"
    return base if theme == "classic" else base / theme


def adapt_prompt(
    raw: str,
    theme: str,
    sheet: str,
    bg: str,
    edit_note: str | None,
    use_mockup: bool = False,
) -> str:
    lines = [ln.strip() for ln in raw.splitlines() if ln.strip()]
    if lines and lines[0].lower().startswith("use the image generation tool"):
        lines = lines[1:]
    if not use_mockup and lines and lines[0].lower().startswith("the attached image is a mockup"):
        lines = lines[1:]
    body = "\n".join(lines)

    body = body.replace("1024x1024", "2048x2048").replace("256x256", "512x512")
    body = re.sub(
        r"seen top-down at a 3/4 angle\.?|3/4 top-down view\.?|3/4 top-down",
        "strict head-on flat-front orthographic top-down architectural view (facing straight forward, zero diagonal rotation, zero vanishing-point perspective)",
        body,
        flags=re.IGNORECASE,
    )
    body = re.sub(r"\b3/4\b", "head-on flat-front", body)
    body = re.sub(
        r"The art is \d+x\d+ art pixels per cell.*?no borders between cells\.",
        HOUSE_STYLE + " No text, no numbers, no grid lines, no borders between cells.",
        body,
    )
    body = body.replace(", about 48 colours total, consistent across all cells.", ", shared 64-128 colour pixel-art palette consistent across all cells.")
    body = body.replace(", about 24 colours total, consistent across all cells.", ", shared 64-128 colour pixel-art palette consistent across all cells.")
    body = body.replace("1 art pixel dark brown outline (#2A1A14)", "1 art pixel dark outline (#1E1822)")
    body = re.sub(
        r"the victim: a person lying flat on their back seen from straight above, body straight from top to bottom with the head at the top of the cell and the feet at the bottom, arms a little away from the sides, eyes closed, no blood",
        "the victim: a big-headed chibi pixel-art character lying flat horizontally on the floor from left to right (oversized head on the left, compact torso and legs stretched horizontally to the right, eyes closed, no blood), viewed from the exact same 45-degree head-on orthographic top-down camera as the furniture and rooms so the body rests naturally on the floor plane",
        body,
    )
    body = body.replace(
        "a white chalk outline of a person on the floor",
        "a crisp pixel-art white chalk outline of a chibi body lying flat horizontally left-to-right on the floor plane, viewed from the exact same 45-degree head-on orthographic top-down angle",
    )
    body = body.replace(
        "a glowing cyan outline of a person on the floor",
        "a crisp pixel-art glowing cyan outline of a chibi body lying flat horizontally left-to-right on the floor plane, viewed from the exact same 45-degree head-on orthographic top-down angle",
    )
    body = body.replace(
        "a pale ghostly glowing outline of a person on the floor",
        "a crisp pixel-art pale ghostly glowing outline of a chibi body lying flat horizontally left-to-right on the floor plane, viewed from the exact same 45-degree head-on orthographic top-down angle",
    )

    body = body.replace(
        "about 60 percent of the cell tall",
        "uniformly 80 percent of the cell tall with big-headed chibi proportions (oversized expressive round head roughly half the total height, compact chunky body, bold readable pixel-art silhouette — no tiny figures, no realistic tall proportions)",
    )

    if sheet == "floors":
        body += (
            "\nEvery floor tile must be quiet, uniform, and low-contrast across its entire 128x128 pixel-art cell "
            "with NO standalone puddles, NO footprints, NO centered motifs, and NO focal landmarks "
            "so characters and furniture stand out cleanly on top."
        )
    elif sheet == "furniture":
        body += (
            "\nSTRICT CAMERA RULE: Every single chair, table, desk, bed, sofa, stove, tub, piano, bench, and clock "
            "MUST face strictly straight forward (head-on), parallel to the bottom edge of its 512x512 (128x128 pixel-art) cell. "
            "Its front face is a flat horizontal rectangle parallel to the bottom edge; its top surface is a flat horizontal band directly above it; "
            "its left and right edges are strictly vertical. NEVER rotate any chair, bed, desk, table, or armchair diagonally or at a corner angle. "
            "Slot 10 (row 3 col 3, the floor rug/mat/grate/hatch) MUST be a strictly flat axis-aligned rectangle with parallel vertical left and right edges "
            "(top edge and bottom edge equal width, ZERO trapezoid taper)."
        )
    elif sheet == "people":
        body += (
            "\nSTRICT POSE RULE: Every standing character is a chunky big-headed (~2-head-tall) chibi pixel-art sprite "
            "facing straight forward with uniform scale (80% of cell height). "
            "Slot 14 (the victim, row 4 col 3) and Slot 15 (the floor outline, row 4 col 4) depict a matching big-headed chibi figure lying horizontally left-to-right on the floor plane "
            "viewed from the exact same 45-degree head-on orthographic top-down camera as the rooms and furniture."
        )

    if sheet in ("furniture", "people") and bg == "transparent":
        body = body.replace(
            "on a perfectly flat solid magenta background (#FF00FF) with nothing else",
            "on a completely transparent background (true 4-channel RGBA PNG with alpha=0 outside each sprite, no checkerboard, no solid backdrop) with nothing else",
        )

    if edit_note:
        ref_note = (
            "Reference image 1 is the current 4x4 sheet to edit. Reference image 2 is the whole-scene theme mockup. "
            if use_mockup
            else "Reference image 1 is the current 4x4 sheet to edit. "
        )
        prefix = (
            ref_note
            + f"Apply this exact edit while keeping every other cell untouched and aligned to the 4x4 grid: {edit_note}\n"
        )
    elif sheet == "walls":
        if use_mockup:
            prefix = (
                "Reference image 1 is the whole-scene mockup of a board in this theme. "
                "Match its palette, lighting, and low contrast.\n"
            )
        else:
            prefix = (
                "Design this 4x4 pixel-art wall sheet from first principles for the theme below using the ALIBI house style. "
                "Keep every cell strictly aligned to its 512x512 (128x128 pixel-art) grid slot.\n"
            )
    elif sheet == "floors":
        if use_mockup:
            prefix = (
                "Reference image 1 is the whole-scene mockup of a board in this theme. "
                "Reference image 2 is the wall sheet for this theme. Match their pixel grid, shared palette, and low contrast while keeping floors quiet.\n"
            )
        else:
            prefix = (
                "Reference image 1 is the wall sheet already generated for this theme. "
                "Match its exact 128x128 pixel grid, shared palette, top-left lighting, and pixel-art shading while keeping every floor tile quieter and lower-contrast than the walls. "
                "Keep every cell strictly aligned to its 512x512 (128x128 pixel-art) grid slot.\n"
            )
    else:
        if use_mockup:
            prefix = (
                "Reference image 1 is the whole-scene theme mockup. "
                "Reference images 2 and 3 are the wall and floor sheets already generated for this theme. "
                "Match their pixel grid, shared palette, lighting, and head-on flat-front orthographic angle.\n"
            )
        else:
            prefix = (
                "Reference images 1 and 2 are the wall and floor sheets already generated for this theme. "
                "Match their exact 128x128 pixel grid, shared palette, top-left lighting, and pixel-art shading "
                "so every sprite belongs to the exact same game world and pops cleanly off those quiet floors beside those walls. "
                "Keep every cell strictly aligned to its 512x512 (128x128 pixel-art) grid slot.\n"
            )

    return prefix + body


def png_part(path: pathlib.Path) -> dict:
    data = base64.b64encode(path.read_bytes()).decode("ascii")
    return {"inlineData": {"mimeType": "image/png", "data": data}}


def call_nb3(api_key: str, parts: list[dict], retries: int = 3) -> tuple[bytes, str]:
    payload = json.dumps(
        {
            "contents": [{"parts": parts}],
            "generationConfig": {
                "responseModalities": ["TEXT", "IMAGE"],
                "imageConfig": {"aspectRatio": "1:1", "imageSize": "2K"},
            },
        }
    ).encode("utf-8")

    delays = (3, 8, 15)
    last_err: Exception | None = None
    for attempt in range(retries + 1):
        req = urllib.request.Request(
            ENDPOINT,
            data=payload,
            headers={
                "x-goog-api-key": api_key,
                "Content-Type": "application/json",
            },
            method="POST",
        )
        try:
            with urllib.request.urlopen(req, timeout=180) as resp:
                result = json.loads(resp.read().decode("utf-8"))
            for cand in result.get("candidates", []):
                for part in cand.get("content", {}).get("parts", []):
                    inline = part.get("inlineData") or part.get("inline_data")
                    if inline and inline.get("data"):
                        raw = base64.b64decode(inline["data"])
                        mime = inline.get("mimeType") or inline.get("mime_type") or "application/octet-stream"
                        return raw, mime
            raise RuntimeError(f"No image returned in response: {json.dumps(result)[:400]}")
        except urllib.error.HTTPError as err:
            body = err.read().decode("utf-8", errors="replace")[:500]
            last_err = RuntimeError(f"HTTP {err.code}: {body}")
            if err.code in (429, 500, 502, 503, 504) and attempt < retries:
                time.sleep(delays[min(attempt, len(delays) - 1)])
                continue
            raise last_err
        except (urllib.error.URLError, TimeoutError, json.JSONDecodeError) as err:
            last_err = err
            if attempt < retries:
                time.sleep(delays[min(attempt, len(delays) - 1)])
                continue
            raise
    assert last_err is not None
    raise last_err


def ensure_png(raw: bytes, mime: str, out_path: pathlib.Path) -> bytes:
    if raw.startswith(PNG_MAGIC):
        return raw
    ext = ".jpg" if "jpeg" in mime or raw.startswith(b"\xff\xd8") else ".img"
    src_tmp = out_path.with_suffix(ext + ".tmp")
    png_tmp = out_path.with_suffix(".conv.png.tmp")
    try:
        src_tmp.write_bytes(raw)
        subprocess.run(
            ["sips", "-s", "format", "png", str(src_tmp), "--out", str(png_tmp)],
            check=True,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.PIPE,
        )
        return png_tmp.read_bytes()
    finally:
        src_tmp.unlink(missing_ok=True)
        png_tmp.unlink(missing_ok=True)


def png_stats(raw: bytes) -> tuple[int, int, int, float]:
    """Return (width, height, color_type, transparent_pct)."""
    if not raw.startswith(PNG_MAGIC):
        raise ValueError("Not a PNG")
    pos = 8
    width = height = color_type = bit_depth = 0
    idat_chunks: list[bytes] = []
    while pos + 8 <= len(raw):
        length = struct.unpack(">I", raw[pos : pos + 4])[0]
        ctype = raw[pos + 4 : pos + 8]
        chunk = raw[pos + 8 : pos + 8 + length]
        pos += 12 + length
        if ctype == b"IHDR":
            width, height, bit_depth, color_type = struct.unpack(">IIBB", chunk[:10])
        elif ctype == b"IDAT":
            idat_chunks.append(chunk)
        elif ctype == b"IEND":
            break

    if color_type != 6 or bit_depth != 8 or not idat_chunks:
        return width, height, color_type, 0.0

    decompressed = zlib.decompress(b"".join(idat_chunks))
    bpp = 4
    stride = width * bpp
    prev = bytearray(stride)
    transparent = 0
    total = width * height
    idx = 0

    def paeth(a: int, b: int, c: int) -> int:
        p = a + b - c
        pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
        if pa <= pb and pa <= pc:
            return a
        return b if pb <= pc else c

    for _ in range(height):
        ftype = decompressed[idx]
        idx += 1
        row = bytearray(decompressed[idx : idx + stride])
        idx += stride
        if ftype == 1:
            for x in range(bpp, stride):
                row[x] = (row[x] + row[x - bpp]) & 0xFF
        elif ftype == 2:
            for x in range(stride):
                row[x] = (row[x] + prev[x]) & 0xFF
        elif ftype == 3:
            for x in range(stride):
                left = row[x - bpp] if x >= bpp else 0
                row[x] = (row[x] + ((left + prev[x]) >> 1)) & 0xFF
        elif ftype == 4:
            for x in range(stride):
                left = row[x - bpp] if x >= bpp else 0
                up = prev[x]
                up_left = prev[x - bpp] if x >= bpp else 0
                row[x] = (row[x] + paeth(left, up, up_left)) & 0xFF
        for a in row[3::4]:
            if a < 128:
                transparent += 1
        prev = row

    return width, height, color_type, (100.0 * transparent / max(1, total))


def generate_one(
    root: pathlib.Path,
    api_key: str,
    theme: str,
    sheet: str,
    bg: str,
    edit_note: str | None = None,
    use_mockup: bool = False,
) -> tuple[str, str, str, int, int, int, float]:
    sdir = sheet_dir(root, theme)
    prompt_path = sdir / f"{sheet}-hd.txt"
    out_path = sdir / f"{sheet}-hd.png"
    mockup_path = root / THEME_MOCKUPS[theme]
    if not prompt_path.is_file():
        raise FileNotFoundError(f"Missing prompt: {prompt_path}")
    if use_mockup and not mockup_path.is_file():
        raise FileNotFoundError(f"Missing mockup: {mockup_path}")

    ref_paths: list[pathlib.Path]
    if edit_note:
        if not out_path.is_file():
            raise FileNotFoundError(f"Missing existing sheet to edit: {out_path}")
        ref_paths = [out_path, mockup_path] if use_mockup else [out_path]
    elif sheet == "walls":
        ref_paths = [mockup_path] if use_mockup else []
    elif sheet == "floors":
        walls_path = sdir / "walls-hd.png"
        if not walls_path.is_file():
            raise FileNotFoundError(f"Generate walls before floors for theme {theme}")
        ref_paths = [mockup_path, walls_path] if use_mockup else [walls_path]
    else:
        floors_path = sdir / "floors-hd.png"
        walls_path = sdir / "walls-hd.png"
        if not floors_path.is_file() or not walls_path.is_file():
            raise FileNotFoundError(f"Generate walls and floors before {sheet} for theme {theme}")
        ref_paths = [mockup_path, walls_path, floors_path] if use_mockup else [walls_path, floors_path]

    prompt = adapt_prompt(prompt_path.read_text(encoding="utf-8"), theme, sheet, bg, edit_note, use_mockup)
    parts = [png_part(p) for p in ref_paths] + [{"text": prompt}]
    raw, mime = call_nb3(api_key, parts)
    raw = ensure_png(raw, mime, out_path)

    tmp_path = out_path.with_suffix(".png.tmp")
    tmp_path.write_bytes(raw)
    os.replace(tmp_path, out_path)

    w, h, ctype, tpct = png_stats(raw)
    return theme, sheet, mime, w, h, ctype, tpct


def run_theme(
    root: pathlib.Path,
    api_key: str,
    theme: str,
    sheets: list[str],
    bg: str,
    edit_note: str | None,
    use_mockup: bool = False,
) -> list[tuple[str, str, str, int, int, int, float]]:
    results = []
    stages = (
        [s for s in sheets if s == "walls"],
        [s for s in sheets if s == "floors"],
        [s for s in sheets if s in ("furniture", "people")],
    )

    for stage in stages:
        if not stage:
            continue
        with ThreadPoolExecutor(max_workers=len(stage)) as pool:
            futs = [pool.submit(generate_one, root, api_key, theme, s, bg, edit_note, use_mockup) for s in stage]
            for fut in as_completed(futs):
                res = fut.result()
                results.append(res)
                t, sh, mime, w, h, ctype, tpct = res
                print(
                    f"{t}/{sh}: {w}x{h} mime={mime} color_type={ctype} transparent={tpct:.1f}%",
                    flush=True,
                )
    return results


def main() -> int:
    parser = argparse.ArgumentParser(description="Generate ALIBI sheets with Nano Banana 3")
    parser.add_argument("--theme", choices=sorted(THEME_MOCKUPS), help="Single theme id")
    parser.add_argument("--themes", nargs="+", choices=sorted(THEME_MOCKUPS), help="Multiple theme ids")
    parser.add_argument("--all", action="store_true", help="Run all 9 themes")
    parser.add_argument("--sheets", nargs="+", choices=SHEETS, default=list(SHEETS))
    parser.add_argument("--bg", choices=("transparent", "magenta"), default="transparent")
    parser.add_argument("--workers", type=int, default=3, help="Concurrent themes for multi-theme runs")
    parser.add_argument("--edit", help="Edit instruction for existing sheet(s)")
    parser.add_argument("--use-mockup", action="store_true", help="Attach legacy studio/alibi/mockups/*.png reference")
    args = parser.parse_args()

    if not args.all and not args.theme and not args.themes:
        parser.error("Pass --theme <name>, --themes ..., or --all")

    root = repo_root()
    api_key = load_api_key(root)
    if args.all:
        themes = list(THEME_MOCKUPS)
    elif args.themes:
        themes = args.themes
    else:
        themes = [args.theme]

    failures = []
    if len(themes) == 1:
        run_theme(root, api_key, themes[0], args.sheets, args.bg, args.edit, args.use_mockup)
    else:
        with ThreadPoolExecutor(max_workers=max(1, args.workers)) as pool:
            futs = {
                pool.submit(run_theme, root, api_key, t, args.sheets, args.bg, args.edit, args.use_mockup): t
                for t in themes
            }
            for fut in as_completed(futs):
                t = futs[fut]
                try:
                    fut.result()
                except Exception as exc:
                    failures.append((t, str(exc)))
                    print(f"ERROR {t}: {exc}", file=sys.stderr, flush=True)

    if failures:
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
