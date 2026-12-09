// Tide Pools rule probe. A design tool, not game code: it answers "is the
// rule fun and how many tiles make a shore fair" before any Swift exists.
// When TidePools/Models lands, its generator test owns the tuning and this
// file is deleted. Spec: docs/tidepools.md.
//
//   node studio/tidepools/sim.mjs [games]        both ladders
//   node studio/tidepools/sim.mjs 300 sweep      tile-count sweep
//
// Players: "smart" looks one move ahead and counts which tiles are still in
// the stack (a strong human); "random" places any legal tile anywhere.
// Tile = [N, E, S, W] colour indices. No rotation.
const N = 0, E = 1, S = 2, W = 3;

function rng(seed) {
  let s = seed >>> 0;
  return () => {
    s = (s + 0x6d2b79f5) >>> 0;
    let t = s;
    t = Math.imul(t ^ (t >>> 15), t | 1);
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}
function shuffle(a, r) {
  for (let i = a.length - 1; i > 0; i--) {
    const j = Math.floor(r() * (i + 1));
    [a[i], a[j]] = [a[j], a[i]];
  }
  return a;
}

// Balanced set: each side direction gets every colour as evenly as possible,
// so N edges and S edges (and E/W) have the same colour supply.
function makeTiles(count, colours, r) {
  const sides = [];
  for (let d = 0; d < 4; d++) {
    const col = [];
    for (let i = 0; i < count; i++) col.push(i % colours);
    // offset so leftover colours differ per pair but N matches S, E matches W
    sides.push(shuffle(col, r));
  }
  const tiles = [];
  for (let i = 0; i < count; i++) tiles.push([sides[0][i], sides[1][i], sides[2][i], sides[3][i]]);
  return tiles;
}

const key = (x, y) => x * 1000 + y;
const DIRS = [[0, -1, N, S], [1, 0, E, W], [0, 1, S, N], [-1, 0, W, E]]; // dx, dy, my side, their side

class Pool {
  constructor(colours) {
    this.colours = colours;
    this.cells = new Map();
    this.used = new Set();
    this.anemones = 0;
  }
  fits(t, x, y) {
    if (this.cells.has(key(x, y))) return false;
    let n = 0;
    for (const [dx, dy, a, b] of DIRS) {
      const o = this.cells.get(key(x + dx, y + dy));
      if (!o) continue;
      if (o[b] !== t[a]) return false;
      n++;
    }
    return n > 0;
  }
  frontier() {
    const out = new Map();
    for (const k of this.cells.keys()) {
      const x = Math.floor(k / 1000), y = k - x * 1000;
      for (const [dx, dy] of DIRS) {
        const kk = key(x + dx, y + dy);
        if (!this.cells.has(kk)) out.set(kk, [x + dx, y + dy]);
      }
    }
    return [...out.values()];
  }
  spots(t) {
    if (this.cells.size === 0) return [[500, 500]];
    return this.frontier().filter(([x, y]) => this.fits(t, x, y));
  }
  // colours on the four seams of the 2x2 square with top-left (x, y)
  seams(x, y) {
    const a = this.cells.get(key(x, y)), b = this.cells.get(key(x + 1, y));
    const c = this.cells.get(key(x, y + 1)), d = this.cells.get(key(x + 1, y + 1));
    if (!a || !b || !c || !d) return null;
    return [a[E], a[S], b[S], c[E]];
  }
  // squares a placement at (x, y) closes
  closes(x, y) {
    const out = [];
    for (const [ox, oy] of [[0, 0], [-1, 0], [0, -1], [-1, -1]]) {
      const s = this.seams(x + ox, y + oy);
      if (s) out.push(s);
    }
    return out;
  }
  place(t, x, y, pickColour) {
    this.cells.set(key(x, y), t);
    let opened = 0;
    for (const s of this.closes(x, y)) {
      const options = [...new Set(s)].filter((c) => !this.used.has(c));
      if (options.length === 0) continue;
      const c = pickColour(options);
      this.used.add(c);
      this.anemones++;
      opened++;
    }
    return opened;
  }
}

// ---- players ----
function randomPlayer(r) {
  return {
    choose(pool, hand) {
      const opts = [];
      hand.forEach((t, i) => pool.spots(t).forEach((p) => opts.push([i, p])));
      if (!opts.length) return { wash: Math.floor(r() * hand.length) };
      const [i, p] = opts[Math.floor(r() * opts.length)];
      return { tile: i, at: p };
    },
    pickColour: (o) => o[Math.floor(r() * o.length)],
  };
}

// Competent: one-ply look-ahead. Value of a board = anemones + expected value
// of holes that would close a square with an unused colour, weighted by the
// share of the remaining stack that fits that hole.
function smartPlayer() {
  let stackRef = [];
  const supply = (pool) => {
    const s = new Array(pool.colours).fill(0);
    for (const t of stackRef) for (const c of t) s[c]++;
    return s;
  };
  function evaluate(pool, stack) {
    let v = pool.anemones * 10;
    if (pool.cells.size === 0) return v;
    for (const [x, y] of pool.frontier()) {
      let squares = 0, fresh = 0;
      // would a tile here close squares with fresh colours?
      for (const [ox, oy] of [[0, 0], [-1, 0], [0, -1], [-1, -1]]) {
        let filled = 0, cols = [];
        const cx = x + ox, cy = y + oy;
        const cells = [[cx, cy], [cx + 1, cy], [cx, cy + 1], [cx + 1, cy + 1]];
        for (const [px, py] of cells) if (pool.cells.has(key(px, py))) filled++;
        if (filled === 3) {
          squares++;
          const a = pool.cells.get(key(cx, cy)), b = pool.cells.get(key(cx + 1, cy));
          const c = pool.cells.get(key(cx, cy + 1)), d = pool.cells.get(key(cx + 1, cy + 1));
          if (a && b) cols.push(a[E]); if (a && c) cols.push(a[S]);
          if (b && d) cols.push(b[S]); if (c && d) cols.push(c[E]);
          if (cols.some((k) => !pool.used.has(k))) fresh++;
        }
      }
      if (!squares) continue;
      let fit = 0;
      for (const t of stack) if (pool.fits(t, x, y)) fit++;
      const p = stack.length ? Math.min(1, (fit * 3) / stack.length) : 0;
      // a hole nobody can fill is a dead spot; a hole many tiles fill is gold
      v += fresh * p * 6 - (fit === 0 ? 1.5 * squares : 0);
    }
    return v;
  }
  function clone(pool) {
    const p = new Pool(pool.colours);
    p.cells = new Map(pool.cells);
    p.used = new Set(pool.used);
    p.anemones = pool.anemones;
    return p;
  }
  const pickRare = (pool) => (o) => {
    const s = supply(pool);
    return o.slice().sort((a, b) => s[a] - s[b])[0];
  };
  return {
    setStack(s) { stackRef = s; },
    choose(pool, hand) {
      let best = null;
      hand.forEach((t, i) => {
        const rest = stackRef.concat(hand.filter((_, j) => j !== i));
        for (const p of pool.spots(t)) {
          const q = clone(pool);
          q.place(t, p[0], p[1], pickRare(pool));
          const v = evaluate(q, rest);
          if (!best || v > best.v) best = { v, tile: i, at: p };
        }
      });
      if (!best) {
        // wash the tile that would help least: the one with fewer fitting holes later
        return { wash: 0 };
      }
      return best;
    },
    pickColour: null,
    pickRare,
  };
}

// ---- one game ----
function play({ colours, tiles, choose2 }, seed, kind) {
  const r = rng(seed);
  const stack = makeTiles(tiles, colours, r);
  const pool = new Pool(colours);
  const player = kind === "smart" ? smartPlayer() : randomPlayer(r);
  let washed = 0;
  while (stack.length && pool.anemones < colours) {
    const hand = choose2 && stack.length >= 2 ? [stack.shift(), stack.shift()] : [stack.shift()];
    player.setStack && player.setStack(stack);
    const m = player.choose(pool, hand);
    if (m.wash !== undefined) {
      washed++;
      hand.splice(m.wash, 1);
      stack.push(...hand);
      continue;
    }
    const t = hand.splice(m.tile, 1)[0];
    stack.push(...hand);
    pool.place(t, m.at[0], m.at[1], player.pickColour || player.pickRare(pool));
  }
  const won = pool.anemones >= colours;
  return { won, anemones: pool.anemones, left: stack.length, washed, placed: pool.cells.size };
}

const LADDERS = {
  "spec v1": [
    ["Dawn Pools", 6, 28, true],
    ["Kelp Forest", 7, 28, true],
    ["Coral Cove", 8, 28, true],
    ["Moon Tide", 8, 25, true],
    ["Volcanic Shore", 8, 22, true],
    ["Frost Pools", 8, 20, false],
  ],
  proposed: [
    ["Dawn Pools", 6, 28, true],
    ["Kelp Forest", 7, 32, true],
    ["Coral Cove", 8, 36, true],
    ["Moon Tide", 8, 32, true],
    ["Volcanic Shore", 8, 30, true],
    ["Frost Pools", 8, 28, true],
  ],
};

function run(colours, tiles, choose2, kind, games) {
  let w = 0, an = 0, left = 0, washed = 0;
  for (let g = 0; g < games; g++) {
    const res = play({ colours, tiles, choose2 }, 1 + g, kind);
    w += res.won; an += res.anemones; washed += res.washed;
    if (res.won) left += res.left;
  }
  return {
    win: ((100 * w) / games).toFixed(0) + "%",
    anemones: (an / games).toFixed(1),
    leftOnWin: w ? (left / w).toFixed(1) : "-",
    washed: (washed / games).toFixed(1),
  };
}

const games = Number(process.argv[2] || 300);
if (process.argv[3] === "sweep") {
  const rows = [];
  for (const [colours, choose2, counts] of [
    [6, true, [20, 24, 28]], [7, true, [28, 32, 36]],
    [8, true, [28, 30, 32, 34, 36, 40, 44]], [8, false, [36, 44, 52, 60]],
  ]) {
    for (const tiles of counts) {
      rows.push({ colours, draw: choose2 ? "1 of 2" : "single", tiles, ...run(colours, tiles, choose2, "smart", games) });
    }
  }
  console.table(rows);
} else {
  for (const [ladder, shores] of Object.entries(LADDERS)) {
    console.log(`\n${ladder}, ${games} games per row`);
    const rows = [];
    for (const [shore, colours, tiles, choose2] of shores) {
      for (const kind of ["smart", "random"]) {
        rows.push({ shore, colours, tiles, draw: choose2 ? "1 of 2" : "single", player: kind, ...run(colours, tiles, choose2, kind, games) });
      }
    }
    console.table(rows);
  }
}
