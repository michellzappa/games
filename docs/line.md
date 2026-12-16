# LINE spec

Status: pitch, rule probe and grey box in this PR. Follows the bar and
the pipeline in `docs/game-factory.md`. MZ has not played it yet; the
grey-box gate (wants another round) is still ahead.

Pitch: hold your line, cut theirs. One rule, one screen, no ads.

The genre is open: supply-line / connection duels are old and common
(the 2026 award circuit made the format visible). LINE uses the
mechanic only. The board, names, art and code are our own, as in
`docs/alibi.md`.

## 1. Identity

| Item | Value |
| --- | --- |
| Target and folder | `LINE`, `LINE/` (mirrors `TIDE/`); unit tests `LINETests` |
| Bundle id | `com.centaur-labs.line` |
| Defaults prefix | `line` |
| Support purchase | none yet (waits on `docs/centaur-club.md`) |
| Telemetry product | `line` (not wired in the grey box) |
| Daily salt | `Seed.daily(salt: "line")` when the daily lands |
| Devices | iPhone portrait first; iPad is the same board with more room |

## 2. Rules

### 2.1 The rule

- A network of bases between two headquarters, yours at the bottom,
  the opponent's at the top. Enclosed regions hold medals.
- On your turn: place one troop from your rack, or draw two troops
  (rack holds at most eight).
- A troop may only stand on a base connected back to your
  headquarters through bases you occupy. Empty and enemy bases break
  the line; troops beyond a cut are stranded until reconnected.
- Cover an enemy troop only with a strictly higher strength (1–7,
  three copies each). Only the top troop occupies a base.
- Occupy every base around a region to claim its medal, once.
- Win by placing a troop on the enemy headquarters, or by reaching
  the medal target (3). If a player can neither draw nor place, most
  medals wins; that player loses ties.

### 2.2 Details the probe decided

MZ can overrule any of these; each is one line in the model.

- **No troop effects in v1.** Award-winning versions layer eight
  unit effects on this core; the probe found covers and cuts carry
  the depth without them, and effects are the one complexity risk
  against the one-rule bar. Characters can return as art first.
- **Medal target 3.** At target 5 the medal race was fake (74% of
  wins by headquarters rush in the first probe) and games ran long.
- **Racks 2 vs 4.** The first player starts with two troops, the
  second with four; that rebalanced first-player advantage to
  roughly even in the probe.
- **Solo is one heuristic plus a noise dial** (`LineAI`). Strong
  play holds a competent proxy inside the 40–60% band; noise gives
  the easier tiers. No separate difficulty rules.
- Illegal moves are impossible, not punished: legal bases glow,
  other taps do nothing.

### 2.3 Session

- Portrait, one thumb, tap a troop, tap a glowing base. No timer:
  speed is not the game.
- A round is ~17 turns per side in the probe, inside the
  two-to-five-minute bar.
- Daily (later): one seeded board and deck per UTC day, same for
  everyone, local streak. The model already takes a seed.

## 3. Probe

`studio/line/sim.mjs`, 300 heuristic-AI games per noise level on the
grey-box board:

```
noise 0:  teal 147/300 (49.0%), avg 33.9 turns, endings {headquarters: 195, medals: 86, exhausted: 19}
noise 20: teal 219/300 (73.0%), avg 26.2 turns, endings {headquarters: 159, medals: 139, exhausted: 2}
noise 60: teal 235/300 (78.3%), avg 21.4 turns, endings {headquarters: 97, medals: 203}
```

Read honestly: balance between equal bots is fine (49%), and skill
separates (noise applied to both sides still moves outcomes and
length), but strong play rushes the headquarters more than it races
medals on this board. Board shape is the tuning knob if MZ wants
the medal race louder. The probe tests balance, not feel; whether
effect-free troops feel flat is the playtest question.

## 4. Look (stage 3, not in this PR)

ALIBI house style: crisp top-down pixel art, plan-oblique, 1px
`#1E1822` outline, quiet floor, shared palette. The hero moment is
the cut: your troop covers theirs and the stranded line beyond it
desaturates. Everything else stays quiet. Shell chrome comes from
`GameLook` when the grey box graduates; this PR deliberately does
not touch GameShell.

## 5. What this PR is

- `LINE/Models/LineGame.swift` — the whole rule, pure and seeded.
- `LINE/Models/LineAI.swift` — heuristic opponent with noise dial.
- `LINE/Views/LineGameView.swift` — grey box, playable vs the AI.
- `LINETests/` — connection, covering, cutting, regions, wins,
  determinism, AI termination.
- `studio/line/sim.mjs` — the probe above.
- `project.yml` / CI — `LINE` and `LINETests` targets, scheme, and
  a CI test step mirroring TIDE.
