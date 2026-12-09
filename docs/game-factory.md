# The game factory

Centaur Labs makes a roster of small mobile games in this monorepo. Each
game is good on its own, short, playable with one thumb, and ad-free. The
games share one shell and a few libraries, so a new game spends its effort
on the rule and the look, not on settings, telemetry or the store.

The commercial plan (one purchase per game, one Club subscription, games
that advertise each other) is `docs/centaur-club.md`. This file is how a
game gets made and what it must be before it ships.

## The bar

A game ships only when it passes every line. The bar is the same for every
game; a game that fails one line is not ready, whatever its art.

1. **One rule.** A new player learns the rule from one screen and one
   worked move. Difficulty comes from parameters (board size, colour
   count, tile count, seed), never from new rules.
2. **Skill wins.** A competent player beats a random player by a wide
   margin. The rule probe (below) measures it before any Swift exists. A
   rule where the random bot and the smart bot score close is luck, and
   luck is not a game.
3. **Fair difficulty.** The main difficulty (the one the daily uses) gives
   a competent bot a win rate between 40 and 60 percent. The first level
   wins almost always. The hardest level is hard, never impossible.
4. **Short.** A round takes two to five minutes. A round survives a
   relaunch (`RunStore`).
5. **Mobile first.** iPhone portrait, one thumb, tap to act. Legal moves
   glow; an illegal move is impossible, not punished. iPad is the same
   game with more room.
6. **One hero moment.** Each game has one moment the whole look and sound
   serve (EST's trio, ALIBI's reveal, TIDE's bloom). Everything else
   stays quiet.
7. **A daily.** One seeded round per UTC day, the same for everyone
   (`Seed.daily(salt:)`), with a local streak.
8. **Our own.** A game may use a known mechanic. It never uses another
   game's name, art, levels, wording or look (App Store 4.1 and 4.3). The
   spec names the genre and says what is ours, as `docs/alibi.md` does.
9. **Kind.** No ads, no energy, no dark patterns. A timer exists only when
   speed is the game (EST); otherwise there is none.
10. **The house look.** New game art is the ALIBI house style: crisp
    top-down pixel art, 128 art pixels per cell, plan-oblique camera, a
    1-pixel `#1E1822` outline on foreground pieces, quiet floors, a shared
    saturation-weighted palette. It is made with Nano Banana 3
    (`scripts/alibi-art-nb3.py`, the `alibi-pixel-art` skill) and baked to
    crisp tiles. A game changes its world and palette, never the camera,
    the pixel scale or the outline. The shell chrome comes from `GameLook`.
    MZ, 2026-12-09: the games must share one style. EST, SEEP and DIG
    predate the rule and still draw flat shapes.

## The pipeline

Each stage has a gate. A game that fails a gate stops there; the cost of a
stopped game is a spec and a script.

| Stage | Output | Gate |
| --- | --- | --- |
| 0. Pitch | `docs/<game>.md`: rule, twist, shores or packs, look | The rule fits in three lines. |
| 1. Rule probe | `studio/<game>/sim.mjs`: smart bot, random bot, win rate per level | Bar lines 2 and 3 hold. Parameters are tuned here, not in the app. |
| 2. Grey box | App target on `GameShell` and `GridKit`, no art | MZ plays it on the phone and wants another round. |
| 3. Look and sound | Studio page (`studio/<game>/`), art, audio, haptics | The hero moment lands. |
| 4. Store | `appstore/<game>/`, screenshots, review notes | `appstore/validate.mjs` passes. |
| 5. Live | Telemetry, `CatalogGame` entry, centaur-labs.io | Win rate per level matches the probe within reason. |

The rule probe is a design tool. It is plain Node with no dependencies and
duplicates the rule on purpose, so the rule can change in minutes. When the
game's Swift model exists, the model's generator test owns the tuning (as
`MineSolver` verifies DIG boards) and the probe is deleted. Never keep two
copies of a rule alive in shipped code.

## What the games share

| Library | Holds | Rule |
| --- | --- | --- |
| `GameShell` | Chrome, settings, `GameLook`, buttons, glass, audio, haptics, confetti, telemetry, feedback, support purchase, Game Center, More games | No game logic. A game styles it through `GameLook`, never with its own buttons or colours. |
| `GridKit` | `GridLayout`, `GridBoardView`, `LevelStore`, `SeededGenerator`, `Seed` | Square cells. A generator takes a `RandomNumberGenerator`. |
| `vendor/factory` | Haptics and changelog checks from the house factory repo | Synced, never edited here. |

A type moves into a package when a second game needs it unchanged. Not
before: a library with one consumer is a guess about the second one.

Candidates that the next games make real:

- **Daily share card.** Every game has a daily and none can share it. One
  shell view renders a daily result to an image with `ImageRenderer` and
  hands it to `ShareLink`; each game supplies the picture. TIDE is
  the first consumer, then EST, SEEP, DIG and ALIBI.
- **Growing board.** TIDE's pool grows in every direction.
  `GridLayout` fits a rectangle, so the pool view fits the pool's bounding
  box plus one ring of spots. Extract a type only if a second open-board
  game appears.
- **Per-game sound bank.** `GameAudio` synthesizes notes. A game that
  needs its own scale (TIDE's anemone scale) adds a note effect to `GameAudio`
  (`.chime(step:)`), not a new player.

## The roster

| Game | Rule | State |
| --- | --- | --- |
| EST | Find trios where every trait is all-same or all-different | Live |
| ALIBI | Place every person so each row and column holds one, and every clue is true | In App Review |
| SEEP | Flood the board to one colour from the corner | Built, no store record |
| DIG | Clear the field without a mine, no guessing | Built, no store record |
| TIDE | Match tile edges; close 2 by 2 squares to open one anemone per colour | Grey box, no store record (`docs/tide.md`) |

Ideas not yet pitched: THIRD (find the card that completes two shown
cards, on EST's trit algebra) and SIGNAL (a multiplayer reflex game on
`ClaimRace`, matchmaking and host authority).

## Reusable table code inside EST

`ClaimRace<PlayerID>` owns first-claim-wins behaviour, claim deadlines,
escalating lockouts and penalty history. It is a value type with injected
time, so every decision is deterministic. `PartySession` and the host side
of `NetworkPartySession` use it. `GameCenterManager` authenticates,
presents a supplied leaderboard and submits a prevalidated
`GameCenterScore`; `MatchmakerView` takes a `MatchmakerConfiguration`.
These stay in `EST/` until a second multiplayer game (SIGNAL) needs them;
then they move to a package unchanged.

`GameEngine`, `Card`, `CardView`, `BoardGridView`, `PlayerStats`, the
tutorial and the `NetMessage` schema are EST's product code and stay there.
