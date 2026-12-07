// Each game's palette, read from the Swift source that the app draws with.
//
//   node appstore/palette.mjs          writes appstore/<app>/palette.json
//   node appstore/palette.mjs --check  fails when a palette.json is stale
//
// The Swift code is the one source of truth. EST, SEEP and DIG use the shell's
// Primary theme (Appearance.swift); ALIBI installs GameLook.alibi
// (AlibiPixelType.swift). product-page.json names these colours ("brick",
// "red") instead of writing hex, so a store panel cannot drift from the game.

import { readFileSync, writeFileSync, existsSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const ROOT = join(dirname(fileURLToPath(import.meta.url)), "..");
const read = (path) => readFileSync(join(ROOT, path), "utf8");

const hex = (r, g, b) =>
  "#" + [r, g, b].map((v) => Math.round(Number(v) * 255).toString(16).padStart(2, "0")).join("");
const RGB = String.raw`red:\s*([\d.]+),\s*green:\s*([\d.]+),\s*blue:\s*([\d.]+)`;

function must(match, what) {
  if (!match) throw new Error(`palette: could not find ${what}. Did the Swift source change shape?`);
  return match;
}

// The shell's Primary theme: three identity colours, their highlights, and the
// two semantic accents a game may use as a fourth or fifth colour.
function shellPalette() {
  const source = read("Packages/GameShell/Sources/GameShell/Appearance.swift");
  const slot = (accent, nth) => {
    const all = [...source.matchAll(new RegExp(String.raw`case \(\.primary, \.${accent}\): Color\(${RGB}\)`, "g"))];
    const m = must(all[nth], `.primary .${accent} (#${nth})`);
    return hex(m[1], m[2], m[3]);
  };
  const semantic = (property) => {
    const block = must(source.match(new RegExp(String.raw`var ${property}: Color \{[\s\S]*?case \.primary: Color\(${RGB}\)`)), property);
    return hex(block[1], block[2], block[3]);
  };
  const warm = must(source.match(new RegExp(String.raw`warmBackgroundEnabled\s*\?\s*dynamicColor\(\s*light: UIColor\(${RGB}, alpha: 1\),\s*dark: UIColor\(${RGB}, alpha: 1\)`)), "warm background");
  return {
    source: "Packages/GameShell/Sources/GameShell/Appearance.swift (Theme.primary)",
    colors: {
      red: { hex: slot("first", 0), highlight: slot("first", 1), role: "first accent" },
      blue: { hex: slot("second", 0), highlight: slot("second", 1), role: "second accent" },
      yellow: { hex: slot("third", 0), highlight: slot("third", 1), role: "third accent" },
      green: { hex: semantic("successColor"), role: "success" },
      purple: { hex: semantic("fourthPlayerColor"), role: "fourth player" },
      paper: { hex: hex(warm[1], warm[2], warm[3]), role: "warm background, light" },
      night: { hex: hex(warm[4], warm[5], warm[6]), role: "warm background, dark" },
    },
  };
}

function alibiPalette() {
  const source = read("ALIBI/Views/AlibiPixelType.swift");
  const look = must(source.match(/static let alibi = GameLook\(([\s\S]*?)\n    \)/), "GameLook.alibi")[1];
  const pairs = [...look.matchAll(new RegExp(String.raw`\(UIColor\(${RGB}, alpha: 1\), UIColor\(${RGB}, alpha: 1\)\)`, "g"))];
  if (pairs.length !== 3) throw new Error(`palette: GameLook.alibi has ${pairs.length} accents, expected 3`);
  const bg = must(look.match(new RegExp(String.raw`light: UIColor\(${RGB}, alpha: 1\),\s*dark: UIColor\(${RGB}, alpha: 1\)`)), "GameLook.alibi background");
  const ink = must(source.match(new RegExp(String.raw`enum AlibiInk \{\s*static let ui = UIColor\(${RGB}`)), "AlibiInk");
  const accent = (m, role) => ({ hex: hex(m[1], m[2], m[3]), highlight: hex(m[4], m[5], m[6]), role });
  // PixelFont, the 5 by 7 bitmap font of ALIBI's titles. Store panels draw
  // their headlines with it in the "pixel" style.
  const table = must(source.match(/enum PixelFont \{[\s\S]*?table: \[Character: \[String\]\] = \[([\s\S]*?)\n    \]/), "PixelFont table")[1];
  const font = {};
  for (const m of table.matchAll(/"((?:\\.|[^"\\]))": \[((?:"[^"]*",?\s*)+)\]/g)) {
    font[m[1].replace(/^\\/, "")] = [...m[2].matchAll(/"([^"]*)"/g)].map((r) => r[1]);
  }
  if (!font.A || !font["?"]) throw new Error("palette: PixelFont table has no A or ?");
  return {
    source: "ALIBI/Views/AlibiPixelType.swift (GameLook.alibi, AlibiInk, PixelFont)",
    style: "pixel",
    font,
    colors: {
      brick: accent(pairs[0], "first accent"),
      ivy: accent(pairs[1], "second accent"),
      brass: accent(pairs[2], "third accent"),
      parchment: { hex: hex(bg[1], bg[2], bg[3]), role: "background, light" },
      night: { hex: hex(bg[4], bg[5], bg[6]), role: "background, dark" },
      ink: { hex: hex(ink[1], ink[2], ink[3]), role: "ink: outlines and pixel drops" },
    },
  };
}

// Plain white and black text are not palette colours, but every panel may use them.
const NEUTRAL = { white: { hex: "#ffffff", role: "text" }, black: { hex: "#111111", role: "text" } };

export const PALETTES = {
  est: shellPalette,
  seep: shellPalette,
  dig: shellPalette,
  alibi: alibiPalette,
};

export function palette(app) {
  const build = PALETTES[app];
  if (!build) throw new Error(`palette: no palette for ${app}`);
  const p = build();
  return { app, source: p.source, style: p.style ?? "glow", colors: { ...p.colors, ...NEUTRAL }, ...(p.font ? { font: p.font } : {}) };
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  const check = process.argv.includes("--check");
  let stale = 0;
  for (const app of Object.keys(PALETTES)) {
    const path = join(ROOT, "appstore", app, "palette.json");
    const json = JSON.stringify(palette(app), null, 2) + "\n";
    if (check) {
      if (!existsSync(path) || readFileSync(path, "utf8") !== json) {
        console.error(`✗ appstore/${app}/palette.json is stale. Run node appstore/palette.mjs.`);
        stale++;
      }
    } else {
      writeFileSync(path, json);
      console.log(`✓ appstore/${app}/palette.json`);
    }
  }
  if (stale) process.exit(1);
  if (check) console.log("✓ palettes match the Swift source");
}
