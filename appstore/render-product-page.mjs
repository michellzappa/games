// Render the declarative product-page.json into exact App Store marketing PNGs.
//
//   npm run product-page --prefix appstore -- --app est
//   npm run product-page --prefix appstore -- --app est --device ipad13
//   npm run product-page --prefix appstore -- --appearance dark
//
// Raw simulator captures stay in raw/<device>/; the rendered panels go to
// product-page/<device>/en-US/ and are mirrored to screenshots/<device>/en-US/
// for ASC upload. Panels are authored once in the shared design space and
// scaled per device, so the type scale matches on iPhone and iPad.

import {
  copyFileSync,
  existsSync,
  mkdirSync,
  readFileSync,
  readdirSync,
  unlinkSync,
  writeFileSync,
} from "node:fs";
import { join } from "node:path";
import { chromium } from "playwright";
import { device as lookupDevice, DEVICE_KEYS } from "./devices.mjs";
import { appFromArgs } from "./app.mjs";
import { panelHTML, offPalette } from "./panel.mjs";

const APP = appFromArgs();
const ROOT = APP.dir;
const config = JSON.parse(readFileSync(join(ROOT, "product-page.json"), "utf8"));
// The game's palette (appstore/palette.mjs writes it from the Swift source).
// Every panel colour must be a palette name, so store art cannot drift.
const palette = JSON.parse(readFileSync(join(ROOT, "palette.json"), "utf8"));
const look = { palette, style: config.style ?? palette.style, font: palette.font };
const strays = config.panels.flatMap((panel) => offPalette(panel, palette));
if (strays.length) {
  throw new Error(`Colours outside the ${APP.key} palette: ${strays.join(", ")}. Use a name from appstore/${APP.key}/palette.json.`);
}
const arg = (name, fallback) => {
  const index = process.argv.indexOf(`--${name}`);
  return index === -1 ? fallback : process.argv[index + 1];
};

const appearance = arg("appearance", config.appearance ?? "light");
const deviceKey = arg("device", DEVICE_KEYS[0]);
const device = lookupDevice(deviceKey);
const { width, height, designWidth, designHeight, zoom } = device;
const rawDir = join(ROOT, "raw", device.key, appearance);
const productDir = join(ROOT, "product-page", device.key, config.locale);
const uploadDir = join(ROOT, "screenshots", device.key, config.locale);

if (!existsSync(rawDir)) {
  throw new Error(
    `No raw captures at ${rawDir}. Run appstore/capture.sh ${APP.key} ${device.key} ${appearance} first.`,
  );
}

mkdirSync(productDir, { recursive: true });
mkdirSync(uploadDir, { recursive: true });
for (const directory of [productDir, uploadDir]) {
  for (const file of readdirSync(directory)) {
    if (file.endsWith(".png") || file === "manifest.json") unlinkSync(join(directory, file));
  }
}

const dataURL = (file) => `data:image/png;base64,${readFileSync(file).toString("base64")}`;

// A missing capture must never become an uploadable asset. The placeholder
// exists for design iteration only, and it once produced a full set of blank
// iPad panels that passed size validation and was ready to upload.
const allowMissing = process.argv.includes("--allow-missing");
const missing = config.panels
  .filter((panel) => !existsSync(join(rawDir, panel.source)))
  .map((panel) => panel.source);
if (missing.length && !allowMissing) {
  throw new Error(
    `Missing ${missing.length} capture(s) for ${device.key}: ${missing.join(", ")}\n` +
      `Run appstore/capture.sh ${APP.key} ${device.key} ${appearance} first, ` +
      `or pass --allow-missing to render placeholders for design work.`,
  );
}

const browser = await chromium.launch();
// Render in design space, then let the scale factor produce exact device pixels.
const page = await browser.newPage({
  viewport: { width: designWidth, height: designHeight },
  deviceScaleFactor: zoom,
});
const manifest = [];

for (const [index, panel] of config.panels.entries()) {
  const sourcePath = join(rawDir, panel.source);
  const image = existsSync(sourcePath) ? dataURL(sourcePath) : null;
  await page.setContent(panelHTML(panel, image, device, look), { waitUntil: "load" });
  const outputName = `${String(index + 1).padStart(2, "0")}-${panel.id}-${width}x${height}.png`;
  const outputPath = join(productDir, outputName);
  await page.screenshot({ path: outputPath });
  copyFileSync(outputPath, join(uploadDir, outputName));
  manifest.push({
    order: index + 1,
    id: panel.id,
    source: panel.source,
    file: outputName,
    width,
    height,
    device: device.key,
    appearance,
    headline: panel.headline,
    alt: panel.alt,
  });
  console.log(`✓ ${outputName}${image ? "" : " (missing source placeholder)"}`);
}

writeFileSync(
  join(productDir, "manifest.json"),
  JSON.stringify({ ...config, device: device.key, appearance, exports: manifest }, null, 2) + "\n",
);
await browser.close();
console.log(`✓ ${device.label} product page exports → ${productDir}`);
console.log(`✓ ASC upload set → ${uploadDir}`);
