#!/usr/bin/env python3
"""Generate TIDE art sheets with Nano Banana 3, in the ALIBI house style.

Sheets live in studio/tide/sheets as <name>-hd.txt (prompt) and
<name>-hd.png (result). Each call appends its token counts to
studio/art-ledger.jsonl, so art spend can be counted later.

  python3 scripts/tide-art-nb3.py sand stones creatures icon
  python3 scripts/tide-art-nb3.py creatures --edit "Replace ONLY row 2 column 3 ..."
"""

from __future__ import annotations

import argparse
import base64
import datetime
import importlib.util
import json
import pathlib
import sys
import urllib.request

ROOT = pathlib.Path(__file__).resolve().parent.parent
spec = importlib.util.spec_from_file_location("alibi_nb3", ROOT / "scripts/alibi-art-nb3.py")
nb3 = importlib.util.module_from_spec(spec)
spec.loader.exec_module(nb3)

SHEETS = ROOT / "studio/tide/sheets"
LEDGER = ROOT / "studio/art-ledger.jsonl"
# Later sheets attach earlier ones so every sheet shares one palette and grid.
REFS = {"sand": [], "stones": ["sand"], "creatures": ["sand", "stones"], "icon": ["creatures", "stones"]}


def call(api_key: str, parts: list[dict]) -> tuple[bytes, str, dict]:
    payload = json.dumps({
        "contents": [{"parts": parts}],
        "generationConfig": {"responseModalities": ["TEXT", "IMAGE"],
                             "imageConfig": {"aspectRatio": "1:1", "imageSize": "2K"}},
    }).encode()
    req = urllib.request.Request(nb3.ENDPOINT, data=payload, method="POST",
                                 headers={"x-goog-api-key": api_key, "Content-Type": "application/json"})
    with urllib.request.urlopen(req, timeout=240) as resp:
        result = json.loads(resp.read())
    for cand in result.get("candidates", []):
        for part in cand.get("content", {}).get("parts", []):
            inline = part.get("inlineData") or part.get("inline_data")
            if inline and inline.get("data"):
                return base64.b64decode(inline["data"]), inline.get("mimeType", ""), result.get("usageMetadata", {})
    raise RuntimeError("no image in response: " + json.dumps(result)[:400])


def generate(api_key: str, name: str, edit: str | None) -> None:
    prompt = (SHEETS / f"{name}-hd.txt").read_text()
    out = SHEETS / f"{name}-hd.png"
    refs = [out] if edit else [SHEETS / f"{r}-hd.png" for r in REFS[name]]
    if edit:
        prompt = f"Edit the attached sheet. Keep everything else pixel-identical. {edit}\n\nOriginal brief:\n{prompt}"
    elif refs:
        prompt = ("The attached sheets are earlier sheets of the same game: match their pixel grid, "
                  "palette, outline and light exactly.\n\n" + prompt)
    parts = [nb3.png_part(p) for p in refs] + [{"text": nb3.HOUSE_STYLE.replace("ALIBI", "TIDE") + "\n\n" + prompt}]
    raw, mime, usage = call(api_key, parts)
    raw = nb3.ensure_png(raw, mime, out)
    out.write_bytes(raw)
    with LEDGER.open("a") as f:
        f.write(json.dumps({"at": datetime.datetime.now().isoformat(timespec="seconds"), "game": "tide",
                            "sheet": name, "edit": bool(edit), "model": nb3.MODEL, "usage": usage}) + "\n")
    print(f"{name}: {out.relative_to(ROOT)} {len(raw)} bytes, usage {usage}", flush=True)


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("sheets", nargs="+", choices=list(REFS))
    parser.add_argument("--edit")
    args = parser.parse_args()
    key = nb3.load_api_key(ROOT)
    for name in args.sheets:
        generate(key, name, args.edit)
    return 0


if __name__ == "__main__":
    sys.exit(main())
