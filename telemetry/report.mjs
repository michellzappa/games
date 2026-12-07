#!/usr/bin/env node
// Weekly usage per game, read from the live D1 with wrangler.
//
//   node telemetry/report.mjs [product] [weeks]
//
// product: est, seep, dig, alibi, or all (default). weeks: default 8.
// Read only: one SELECT. Needs telemetry/wrangler.local.toml (gitignored,
// in the main checkout) with the real database_id and account_id.
import { execFileSync } from "node:child_process";
import { existsSync } from "node:fs";
import { dirname, join, resolve } from "node:path";

const [productArg = "all", weeksArg = "8"] = process.argv.slice(2);
const weeks = Number.parseInt(weeksArg, 10) || 8;
const products = productArg === "all" ? ["est", "seep", "dig", "alibi"] : [productArg];
if (!products.every((p) => /^[a-z]+$/.test(p))) throw new Error("product: lowercase letters only");

// A worktree has no gitignored files: read the main checkout's config.
const common = execFileSync("git", ["rev-parse", "--path-format=absolute", "--git-common-dir"], { encoding: "utf8" }).trim();
const config = process.env.TELEMETRY_WRANGLER_CONFIG ?? join(dirname(resolve(common)), "telemetry", "wrangler.local.toml");
if (!existsSync(config)) throw new Error(`missing ${config}`);

const list = products.map((p) => `'${p}'`).join(",");
const sql = `SELECT product, period, cohort, payload FROM telemetry_batches
  WHERE product IN (${list}) ORDER BY period DESC`;
const out = execFileSync("pnpm", ["dlx", "wrangler", "d1", "execute", "DB", "--remote", "--json",
  "--config", config, "--command", sql], { encoding: "utf8", stdio: ["ignore", "pipe", "inherit"] });
const rows = JSON.parse(out)[0].results;

// The keys shown as columns; every other key is listed after the table.
const COLUMNS = [
  ["games_started", "started"], ["games_completed", "done"],
  ["daily_started", "daily"], ["tutorial_viewed", "tutorial"], ["hints_used", "hints"],
];

for (const product of products) {
  const byWeek = new Map();
  for (const row of rows.filter((r) => r.product === product)) {
    const week = byWeek.get(row.period) ?? { devices: 0, playing: 0, cohorts: {}, activity: {} };
    const activity = JSON.parse(row.payload).activity ?? {};
    week.devices += 1;
    if ((activity.games_started ?? 0) > 0) week.playing += 1;
    week.cohorts[row.cohort] = (week.cohorts[row.cohort] ?? 0) + 1;
    for (const [key, count] of Object.entries(activity)) week.activity[key] = (week.activity[key] ?? 0) + count;
    byWeek.set(row.period, week);
  }
  const periods = [...byWeek.keys()].sort().reverse().slice(0, weeks);
  console.log(`\n${product.toUpperCase()}`);
  if (periods.length === 0) { console.log("  no data"); continue; }
  const head = ["week", "devices", "playing", "new", "back", "started", "done", "done%", ...COLUMNS.slice(2).map((c) => c[1])];
  const lines = periods.map((period) => {
    const w = byWeek.get(period);
    const started = w.activity.games_started ?? 0;
    const done = w.activity.games_completed ?? 0;
    return [period, w.devices, w.playing, w.cohorts.new ?? 0,
      (w.cohorts.returning ?? 0) + (w.cohorts.reactivated ?? 0), started, done,
      started ? `${Math.round((100 * done) / started)}%` : "-",
      ...COLUMNS.slice(2).map(([key]) => w.activity[key] ?? 0)].map(String);
  });
  const widths = head.map((h, i) => Math.max(h.length, ...lines.map((l) => l[i].length)));
  for (const line of [head, ...lines]) console.log("  " + line.map((v, i) => v.padStart(widths[i])).join("  "));
  const shown = new Set(["launches", ...COLUMNS.map((c) => c[0])]);
  const latest = byWeek.get(periods[0]).activity;
  const rest = Object.entries(latest).filter(([k]) => !shown.has(k)).sort((a, b) => b[1] - a[1]);
  if (rest.length) console.log(`  ${periods[0]} other: ` + rest.map(([k, v]) => `${k} ${v}`).join(", "));
}
