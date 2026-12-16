// LINE rule probe. Plain Node, no dependencies.
// Duplicates the rule on purpose (docs/game-factory.md stage 1);
// when the Swift model exists, its tests own the tuning.
//
// Run: node studio/line/sim.mjs [games]

const LINKS = {
  0: [2, 3], 1: [3, 4], 2: [0, 5, 6, 3], 3: [0, 1, 6, 2, 4],
  4: [1, 6, 7, 3], 5: [2, 8], 6: [2, 3, 4, 8, 9, 10], 7: [4, 10],
  8: [5, 6, 11, 9], 9: [6, 11, 12, 13, 8, 10], 10: [6, 7, 13, 9],
  11: [8, 9, 12], 12: [9, 11, 13], 13: [9, 10, 12],
};
const REGIONS = [[0,2,3],[1,3,4],[5,6,8],[6,7,10],[8,9,11],[9,10,13],[11,12,13]];
const HQ = { 0: [11, 13], 1: [0, 1] }; // 0 teal, 1 red
const MEDAL_TARGET = 3;
const RACK_LIMIT = 8;

function rng(seed) {
  let s = seed >>> 0 || 1;
  return () => {
    s ^= s << 13; s ^= s >>> 17; s ^= s << 5;
    return (s >>> 0) / 4294967296;
  };
}

function shuffled(deck, rand) {
  const a = [...deck];
  for (let i = a.length - 1; i > 0; i--) {
    const j = Math.floor(rand() * (i + 1));
    [a[i], a[j]] = [a[j], a[i]];
  }
  return a;
}

function newGame(rand) {
  const deck = [1,2,3,4,5,6,7].flatMap(n => [n, n, n]);
  const supplies = [shuffled(deck, rand), shuffled(deck, rand)];
  const racks = [supplies[0].splice(0, 2), supplies[1].splice(0, 4)];
  return {
    occupants: new Map(), racks, supplies,
    medals: [0, 0], claimed: new Set(), turn: 0, outcome: null,
  };
}

function connected(state, player) {
  const reached = new Set();
  const frontier = [...HQ[player]];
  while (frontier.length) {
    const id = frontier.pop();
    if (reached.has(id)) continue;
    reached.add(id);
    if (state.occupants.get(id)?.player === player) frontier.push(...LINKS[id]);
  }
  return reached;
}

function canCapture(state, player) {
  const conn = connected(state, player);
  return HQ[1 - player].some(id =>
    state.occupants.get(id)?.player === player && conn.has(id));
}

function legalMoves(state) {
  if (state.outcome) return [];
  const player = state.turn;
  const moves = [];
  if (state.racks[player].length < RACK_LIMIT && state.supplies[player].length) {
    moves.push({ type: 'draw' });
  }
  const conn = connected(state, player);
  state.racks[player].forEach((strength, rackIndex) => {
    for (const baseID of conn) {
      const top = state.occupants.get(baseID);
      if (top && top.player !== player && strength <= top.strength) continue;
      moves.push({ type: 'place', rackIndex, baseID });
    }
    if (canCapture(state, player)) moves.push({ type: 'capture', rackIndex });
  });
  return moves;
}

function clone(state) {
  return {
    occupants: new Map(state.occupants),
    racks: state.racks.map(r => [...r]),
    supplies: state.supplies.map(s => [...s]),
    medals: [...state.medals],
    claimed: new Set(state.claimed),
    turn: state.turn,
    outcome: state.outcome,
  };
}

function apply(state, move) {
  const player = state.turn;
  if (move.type === 'draw') {
    const take = Math.min(2, RACK_LIMIT - state.racks[player].length,
      state.supplies[player].length);
    state.racks[player].push(...state.supplies[player].splice(0, take));
  } else if (move.type === 'place') {
    const [strength] = state.racks[player].splice(move.rackIndex, 1);
    state.occupants.set(move.baseID, { player, strength });
    REGIONS.forEach((region, id) => {
      if (!state.claimed.has(id) &&
          region.every(b => state.occupants.get(b)?.player === player)) {
        state.claimed.add(id);
        state.medals[player] += 1;
      }
    });
    if (state.medals[player] >= MEDAL_TARGET) {
      state.outcome = { winner: player, kind: 'medals' };
    }
  } else if (move.type === 'capture') {
    state.racks[player].splice(move.rackIndex, 1);
    state.outcome = { winner: player, kind: 'headquarters' };
  }
  if (!state.outcome) {
    state.turn = 1 - player;
    if (!legalMoves(state).length) {
      const [teal, red] = state.medals;
      const winner = teal === red ? 1 - state.turn : teal > red ? 0 : 1;
      state.outcome = { winner, kind: 'exhausted' };
    }
  }
  return state;
}

function score(state, move) {
  const player = state.turn;
  const next = apply(clone(state), move);
  if (next.outcome) return next.outcome.winner === player ? 1000 : -1000;
  let value = (next.medals[player] - state.medals[player]) * 120;
  value += connected(next, player).size * 4;
  value -= connected(next, 1 - player).size * 4;
  if (move.type === 'place') {
    const covered = state.occupants.get(move.baseID);
    if (covered && covered.player !== player) value += 15 + covered.strength * 2;
    value -= state.racks[player][move.rackIndex] * 1.5;
  }
  if (move.type === 'draw') value += state.racks[player].length <= 2 ? 18 : 4;
  if (canCapture(next, player)) value += 60;
  return value;
}

function playGame(seed, noise) {
  const rand = rng(seed);
  let state = newGame(rand);
  let turns = 0;
  while (!state.outcome && turns < 200) {
    const moves = legalMoves(state);
    if (!moves.length) break;
    const scored = moves
      .map(move => ({ move, value: score(state, move) + rand() * noise }))
      .sort((a, b) => b.value - a.value);
    state = apply(state, scored[0].move);
    turns += 1;
  }
  return { ...state.outcome, turns };
}

const games = Number(process.argv[2] ?? 300);
for (const noise of [0, 20, 60]) {
  const results = Array.from({ length: games }, (_, i) => playGame(i + 1, noise));
  const teal = results.filter(r => r.winner === 0).length;
  const kinds = {};
  for (const r of results) kinds[r.kind] = (kinds[r.kind] ?? 0) + 1;
  const avgTurns = results.reduce((sum, r) => sum + r.turns, 0) / games;
  console.log(
    `noise ${noise}: teal ${teal}/${games} (${(100 * teal / games).toFixed(1)}%), ` +
    `avg ${avgTurns.toFixed(1)} turns, endings ${JSON.stringify(kinds)}`);
}
