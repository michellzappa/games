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

export const panelHTML = (panel, image, device) => {
  const { width, height, designWidth, designHeight } = device;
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
  const background = panel.background ?? panel.accent;
  const text = panel.text ?? "#ffffff";
  const highlightText = text === "#ffffff"
    ? mix(background, 0.35, "#ffffff")
    : mix(background, 0.60, "#000000");
  const source = image
    ? `<img class="screen" src="${image}" alt="${esc(panel.alt)}">`
    : `<div class="missing">Missing capture<br><small>${esc(panel.source)}</small></div>`;

  return `<!doctype html>
<html><head><meta charset="utf-8"><style>
* { box-sizing: border-box; }
html, body { width:${designWidth}px; height:${designHeight}px; margin:0; overflow:hidden; }
body { font-family:-apple-system, BlinkMacSystemFont, "SF Pro Display", "Helvetica Neue", sans-serif; }
.panel { position:relative; width:${designWidth}px; height:${designHeight}px; overflow:hidden; color:${text};
  background:linear-gradient(145deg, ${mix(background, 0.88, "#ffffff")} 0%, ${background} 54%, ${mix(background, 0.76, "#000000")} 100%); }
.panel::before { content:""; position:absolute; width:1500px; height:1500px; left:-520px; top:-730px;
  border-radius:50%; background:radial-gradient(circle, rgba(255,255,255,.42) 0%, rgba(255,255,255,.14) 34%, transparent 70%); }
.panel::after { content:""; position:absolute; width:670px; height:670px; left:-330px; bottom:360px;
  border-radius:50%; border:3px solid rgba(255,255,255,.24); box-shadow:0 0 90px rgba(255,255,255,.14) inset; }
.copy { position:absolute; z-index:2; top:${type.copyTop}px; left:${type.copySide}px; right:${type.copySide}px; }
h1 { max-width:1090px; margin:0; font:700 ${type.headline}px/1.04 -apple-system, BlinkMacSystemFont, sans-serif;
  letter-spacing:-.045em; text-wrap:balance; }
h1 em { color:${highlightText}; font-style:normal; }
.device { position:absolute; z-index:1; left:50%; top:${screenTop}px; width:${frameWidth}px; padding:${framePadding}px;
  transform:translateX(-50%); background:#0c0d0f; border-radius:${frameRadius}px; overflow:hidden;
  box-shadow:0 54px 100px -34px rgba(0,0,0,.52), 0 12px 28px rgba(0,0,0,.15); }
.screen { display:block; width:100%; height:auto; border-radius:${screenRadius}px; }
.missing { aspect-ratio:${width}/${height}; border-radius:${screenRadius}px; display:flex; align-items:center; justify-content:center;
  flex-direction:column; gap:18px; color:${panel.accent}; background:#f6f6f7; font-size:34px; text-align:center; }
.missing small { font:28px/1.2 ui-monospace, monospace; opacity:.65; }
</style></head><body><main class="panel">
  <section class="copy"><h1>${rich(panel.headline)}</h1></section>
  <div class="device">${source}</div>
</main></body></html>`;
};
