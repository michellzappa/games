// One App Store marketing panel as a standalone HTML document.
//
// Shared by render-product-page.mjs (Playwright, exact device pixels) and the
// live studio page (studio/appstore/), so the studio shows exactly what the
// renderer exports. Pure ESM with no Node imports: it must run in a browser.

export const esc = (value = "") => String(value)
  .replaceAll("&", "&amp;")
  .replaceAll("<", "&lt;")
  .replaceAll(">", "&gt;")
  .replaceAll('"', "&quot;");

export const rich = (value = "") => esc(value).replace(/\*([^*]+)\*/g, "<em>$1</em>");

export const mix = (hex, amount, base = "#ffffff") => {
  const parse = (color) => color.slice(1).match(/../g).map((pair) => parseInt(pair, 16));
  const a = parse(hex);
  const b = parse(base);
  const result = a.map((channel, index) => Math.round(channel * amount + b[index] * (1 - amount)));
  return `rgb(${result.join(",")})`;
};

// A panel colour is a palette name ("brick", "red") from appstore/<app>/palette.json.
// A raw hex still renders, so old files keep working, but the renderer and
// the studio flag it: store art must use the game's own colours.
export const resolveColor = (value, palette) => {
  if (value == null) return value;
  const named = palette?.colors?.[value];
  return named ? named.hex : value;
};

export const offPalette = (panel, palette) =>
  ["background", "text", "accent", "emphasis"]
    .filter((key) => panel[key] != null && !palette?.colors?.[panel[key]])
    .map((key) => `${panel.id}.${key} = ${panel[key]}`);

// Headline in the game's bitmap font (ALIBI's PixelFont), as SVG rects.
// Words wrap to the copy width; *emphasis* takes the emphasis colour.
const pixelHeadline = (headline, font, cell, maxWidth, color, emphasis, drop) => {
  const advance = 6 * cell;
  const perLine = Math.max(1, Math.floor((maxWidth + cell) / advance));
  const words = [];
  let em = false;
  for (const part of String(headline).split(/(\*)/)) {
    if (part === "*") { em = !em; continue; }
    for (const word of part.split(/\s+/).filter(Boolean)) words.push({ word: word.toUpperCase(), em });
  }
  const lines = [[]];
  let used = 0;
  for (const w of words) {
    const need = (used ? 1 : 0) + w.word.length;
    if (used && used + need > perLine) { lines.push([]); used = 0; }
    lines.at(-1).push(w);
    used += (lines.at(-1).length > 1 ? 1 : 0) + w.word.length;
  }
  const rects = [];
  lines.forEach((line, row) => {
    let col = 0;
    line.forEach((w, i) => {
      if (i) col += 1;
      for (const ch of w.word) {
        const glyph = font[ch] ?? font["?"];
        glyph.forEach((bits, y) => [...bits].forEach((bit, x) => {
          if (bit !== "#") return;
          const px = (col * 6 + x) * cell, py = (row * 9 + y) * cell;
          rects.push(`<rect x="${px + cell / 2}" y="${py + cell / 2}" width="${cell}" height="${cell}" fill="${drop}"/>`);
          rects.push(`<rect x="${px}" y="${py}" width="${cell}" height="${cell}" fill="${w.em ? emphasis : color}"/>`);
        }));
        col += 1;
      }
    });
  });
  const width = perLine * advance, height = (lines.length * 9 - 2) * cell + cell / 2;
  return `<svg class="pixel" width="${width}" height="${height}" viewBox="0 0 ${width} ${height}" shape-rendering="crispEdges">${rects.join("")}</svg>`;
};

// look: { palette, style, font }. style is "glow" (soft gradient and light),
// "flat" (the palette colour as it is) or "pixel" (flat, the game's bitmap
// font, hard ink shadows). A missing look renders the original glow panel.
export const panelHTML = (panel, image, device, look = {}) => {
  const { width, height, designWidth, designHeight } = device;
  const { palette, font } = look;
  const style = look.style ?? "glow";
  const ink = resolveColor("ink", palette) === "ink" ? "#111111" : resolveColor("ink", palette);
  // Frame geometry comes from the device registry. A panel may override any
  // value globally, or per device under `overrides.<deviceKey>`.
  const geometry = {
    ...device.frame,
    ...panel,
    ...(panel.overrides?.[device.key] ?? {}),
  };
  const screenWidth = geometry.screenWidth;
  // A uniform bezel around the frame radius, with the screenshot clipped to
  // the concentric inner radius.
  const framePadding = geometry.padding;
  const frameWidth = screenWidth + framePadding * 2;
  const frameRadius = geometry.radius;
  const screenRadius = frameRadius - framePadding;
  const screenTop = geometry.screenTop;
  const type = { ...device.type, ...(panel.type ?? {}) };
  const accent = resolveColor(panel.accent, palette);
  const background = resolveColor(panel.background, palette) ?? accent;
  const text = resolveColor(panel.text, palette) ?? "#ffffff";
  const highlightText = panel.emphasis
    ? resolveColor(panel.emphasis, palette)
    : text === "#ffffff"
      ? mix(background, 0.18, "#ffffff")
      : mix(background, 0.60, "#000000");
  const sub = panel.sub ? `<p class="sub">${rich(panel.sub)}</p>` : "";
  const subSize = type.sub ?? Math.round(type.headline * 0.41);
  const source = image
    ? `<img class="screen" src="${image}" alt="${esc(panel.alt)}">`
    : `<div class="missing">Missing capture<br><small>${esc(panel.source)}</small></div>`;
  const usePixelFont = style === "pixel" && font;
  const headline = usePixelFont
    ? pixelHeadline(panel.headline, font, type.pixelCell ?? Math.round(type.headline / 9), designWidth - type.copySide * 2,
      text, highlightText, style === "pixel" ? (text === ink ? "rgba(0,0,0,.18)" : ink) : "transparent")
    : `<h1>${rich(panel.headline)}</h1>`;

  const panelBackground = style === "glow"
    ? `linear-gradient(145deg, ${mix(background, 0.88, "#ffffff")} 0%, ${background} 54%, ${mix(background, 0.76, "#000000")} 100%)`
    : background;
  const glow = style === "glow" ? `
.panel::before { content:""; position:absolute; width:1500px; height:1500px; left:-520px; top:-730px;
  border-radius:50%; background:radial-gradient(circle, rgba(255,255,255,.42) 0%, rgba(255,255,255,.14) 34%, transparent 70%); }
.panel::after { content:""; position:absolute; width:670px; height:670px; left:-330px; bottom:360px;
  border-radius:50%; border:3px solid rgba(255,255,255,.24); box-shadow:0 0 90px rgba(255,255,255,.14) inset; }` : "";
  const deviceShadow = style === "pixel"
    ? `${Math.round(designWidth / 70)}px ${Math.round(designWidth / 70)}px 0 ${ink}`
    : "0 54px 100px -34px rgba(0,0,0,.52), 0 12px 28px rgba(0,0,0,.15)";

  return `<!doctype html>
<html><head><meta charset="utf-8"><style>
* { box-sizing: border-box; }
html, body { width:${designWidth}px; height:${designHeight}px; margin:0; overflow:hidden; }
body { font-family:-apple-system, BlinkMacSystemFont, "SF Pro Display", "Helvetica Neue", sans-serif; }
.panel { position:relative; width:${designWidth}px; height:${designHeight}px; overflow:hidden; color:${text};
  background:${panelBackground}; }${glow}
.copy { position:absolute; z-index:2; top:${type.copyTop}px; left:${type.copySide}px; right:${type.copySide}px; }
h1 { max-width:1090px; margin:0; font:700 ${type.headline}px/1.04 -apple-system, BlinkMacSystemFont, sans-serif;
  letter-spacing:-.045em; text-wrap:balance; }
h1 em { color:${highlightText}; font-style:normal; }
.sub { max-width:1040px; margin:24px 0 0; font:500 ${subSize}px/1.28 -apple-system, BlinkMacSystemFont, sans-serif;
  letter-spacing:-.015em; opacity:.9; text-wrap:pretty; }
.sub em { color:${highlightText}; font-style:normal; font-weight:600; }
svg.pixel { display:block; }
.device { position:absolute; z-index:1; left:50%; top:${screenTop}px; width:${frameWidth}px; padding:${framePadding}px;
  transform:translateX(-50%); background:#0c0d0f; border-radius:${frameRadius}px; overflow:hidden;
  box-shadow:${deviceShadow}; }
.screen { display:block; width:100%; height:auto; border-radius:${screenRadius}px; }
.missing { aspect-ratio:${width}/${height}; border-radius:${screenRadius}px; display:flex; align-items:center; justify-content:center;
  flex-direction:column; gap:18px; color:${accent}; background:#f6f6f7; font-size:34px; text-align:center; }
.missing small { font:28px/1.2 ui-monospace, monospace; opacity:.65; }
</style></head><body><main class="panel">
  <section class="copy">${headline}${sub}</section>
  <div class="device">${source}</div>
</main></body></html>`;
};
