# TIDE spec

Status: phases 1 and 2 built on 2026-12-09 (model, Swift bot test, grey
box). MZ wrote v1 as "TIDE"; the product name is TIDE for now (MZ,
2026-12-09). v1.1 adds the probe results (§5) and the rule details the
probe had to decide (§2.2). It follows the bar and the pipeline in
`docs/game-factory.md`.

Pitch: match the creatures, open the anemones, finish the pool before the
tide goes out. One rule, one screen, no ads.

The genre is open: edge-matching tile games are old and common. TIDE
uses the mechanic only. The tile set is generated, and every name, shore,
creature and picture is our own (the same line as `docs/alibi.md`).

## 1. Identity

| Item | Value |
| --- | --- |
| Target and folder | `TIDE`, `TIDE/` (mirrors `DIG/`); unit tests `TIDETests` |
| Bundle id | `com.centaur-labs.tide` |
| Defaults prefix | `tide` |
| Support purchase | none yet (waits on `docs/centaur-club.md`); `tide.support` when it comes |
| Telemetry product | `tide` |
| Daily salt | `Seed.daily(salt: "tide")` |
| Leaderboards | `tide.<shore>.score`, integer, descending (not created yet) |
| Devices | iPhone and iPad, portrait on iPhone |

## 2. Rules

### 2.1 The rule

- Square tiles. Each edge carries half a creature. A creature is also its
  colour: there are 8 (starfish, shell, crab, shrimp, urchin, anemone bud,
  seaweed, pearl). Colour is the main signal; shape is the colour-blind
  backup.
- Draw, place the tile next to the pool. Every touching edge must match,
  so the creature is whole across the seam. No rotation: orientation is
  the puzzle.
- When four tiles close a 2 by 2 square, an anemone opens in the gap. Its
  colour is one of the four creatures on the square's inner seams, and
  each colour opens only once.
- Win: every colour has an anemone. Score = anemones + tiles left. A pool
  that runs out of tiles scores its anemones. No fail screen; the tide
  goes out.

### 2.2 Details the probe decided

MZ can overrule any of these; each is one line in the model.

- The first tile of a pool goes in the centre without a match.
- **Choose 1 of 2.** The player sees two tiles and places one. The other
  goes to the bottom of the stack. If neither fits anywhere, the player
  picks one to wash away and the other goes to the bottom.
- A closed square whose four seam colours are all open already stays shut
  (a closed bud, no penalty). If more than one seam colour is still free,
  the player taps the creature they want.
- One square can open one anemone. A tile that closes two squares at once
  can open two.
- The round ends the moment the last anemone opens.
- Undo takes back one placement, the hand included.

### 2.3 Session

- Portrait, one thumb, tap to place, legal spots glow softly. No timer.
- Daily Shore: one seeded pool per UTC day, Coral Cove settings, the same
  for everyone. Shareable result: pool picture, anemones, tiles left.
- Free play: endless random pools on any unlocked shore.

## 3. Shores

Shores unlock in order. A shore changes colour count and tile count, never
the rule. Numbers are the proposed ladder from §5, not v1's.

| Shore | Colours | Tiles | Smart bot wins | Look |
| --- | --- | --- | --- | --- |
| Dawn Pools (tutorial) | 6 | 28 | 92% | Pale sand, pink shells, morning light |
| Kelp Forest | 7 | 32 | 79% | Deep green, swaying kelp shadows |
| Coral Cove (the daily) | 8 | 36 | 57% | Turquoise water, warm coral |
| Moon Tide | 8 | 32 | 25% | Night blue, glowing plankton, lit anemones |
| Volcanic Shore | 8 | 30 | 18% | Black rock, orange anemones, ember light |
| Frost Pools | 8 | 28 | 11% | Pale ice, white and lilac, breath-fog edges |

A new shore each month is the "monthly something" between game releases.

## 4. Look, sound, store

- The house look (`docs/game-factory.md`, bar line 10): top-down pixel
  art in ALIBI's style and camera, made with Nano Banana 3 and baked like
  ALIBI's tiles. Wet sand, shallow water with ripples, soft shadows. Tiles
  are rounded stone slabs, not cards. v1 asked for a hand-painted
  storybook look; MZ moved it to the house style on 2026-12-09 so the
  games match.
- **The hero moment is the bloom:** slow bloom, a gentle pulse, a ring of
  light on the water. Everything else stays quiet.
- UI is almost none: 8 buds along the top fill with colour; tiles left is a
  tide line at the bottom that shrinks. No score during play.
- Sound: a soft water loop whose pitch rises a little with each anemone; a
  wet stone thunk and a small splash on place; on bloom a warm chime, one
  note per colour, so a finished pool plays a small scale (`GameAudio`
  notes, no new player).
- Haptics by name through `GameHaptics`: a light tap on place, a soft
  swell on bloom. Reduce Motion replaces the bloom with a fade.
- Icon: one open pink anemone on dark wet rock.
- Built 2026-12-10 (build 5): four NB3 sheets, four calls. The creature
  "Anemone bud" became a teal sea snail ("Snail"), so the only anemones
  in the game are the reward. Closed buds are grey anemones; a spot that
  closes a square shows a faint one.
- Screenshots: a finished Dawn Pool, the bloom, the six shores. Store copy
  goes through the humanizer before it ships.

## 5. Rule probe

The first probe was a Node script (`studio/tidepools/sim.mjs`, deleted
once the Swift model reproduced it; it is in git history). `TideBot` in
`TIDETests` is now the probe: the same smart bot on the real model. The
smart bot looks one move ahead and
knows which tiles are left in the stack, which a human does not; treat it
as a strong human. The random bot places any legal tile anywhere. Results at
400 games per row:

**The rule has skill in it.** Random play wins 0 to 1 percent on every
shore; the smart bot wins 92 percent of Dawn Pools. Bar line 2 holds.

**Choose 1 of 2 is what makes the game winnable, not too easy.** With a
single draw, 8 colours need about 52 tiles for a fair win rate (67
percent); at 36 tiles a single draw wins 6 percent. Keep the twist on every
shore. This answers v1's open question 1.

**v1's tile counts are too tight.** At 28 tiles and 8 colours the smart bot
wins 11 percent, not 40 to 60. Moon Tide (25 tiles) wins 2 percent,
Volcanic (22) 1 percent, Frost (20, single draw) 0 percent: the bottom
half of the ladder was impossible. This answers open question 2.

| 8 colours, 1 of 2 | 28 | 30 | 32 | 34 | 36 | 40 | 44 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Smart bot wins | 11% | 18% | 25% | 39% | 57% | 77% | 92% |

The proposed ladder in §3 tunes tile count only, as v1 asked. Frost Pools
keeps choose 1 of 2: a single draw is a second rule, and v1 also promised
"never by new rules". Frost at 28 tiles plays exactly as v1's Coral Cove.

A human does not track the stack, so human win rates will sit below the
bot's. The grey box counts wins per shore in telemetry
(`shore_<id>_won`, `shore_<id>_lost`); retune tile counts from those
numbers before the store release. Changing a shore's tile count changes
every seeded pool, so a shore's numbers freeze at release.

Open question 3 (does the bloom carry a three-minute round) only the grey
box answers.

## 6. Commercial fit

Follows `docs/centaur-club.md`: free with Dawn Pools and the Daily Shore,
no ads in any tier. Which shores, the daily archive and the monthly shore
sit behind the single-game purchase or Club depends on that doc's open
decision (cosmetics only, or new content can be paid). v1's prices (€2.99
a month, €19.99 a year) are a proposal there, not a decision.

## 7. Build phases

1. **Built.** Model (`TIDE/Models`): `TidePool` is the one judge of a
   placement, `TideGame` owns the turn and undo, `TideShore` the ladder.
   `testShoreWinRatesMatchTheProbe` runs `TideBot`; natively at 300 pools
   it gives 93, 77, 56, 25, 16 and 9 percent, the probe's numbers.
2. **Built.** Grey box: board on `GridLayout` (the pool's bounding box
   plus one ring of spots), hand of two, buds, tide line, undo, daily,
   tutorial, shore unlocks, telemetry. Flat colours and SF Symbols, a
   placeholder icon (`scripts/generate-tide-icon.swift`), `GameLook.tide`
   (pixel buttons, house ink). Next: TestFlight to MZ.
3. Daily share card in `GameShell` (see `docs/game-factory.md`), shared by
   every game.
4. Look and sound: studio page `studio/tide/`, sheets generated with
   the ALIBI art script under a TIDE house prompt, one sheet set per
   shore (palette and texture), the bloom.
5. Store: `appstore/tide/`, screenshots, review notes.

Onboarding (MZ, 2026-12-09: "I don't get the game"). The tutorial now
starts from the goal (fill every bud), shows a finished pool, takes a
tile apart, has the learner place a matching tile and close a square,
explains colour choice and shut buds, names the three choices of a turn,
teaches corners with live numbers (what a corner needs, how many tiles in
a stack fit it), and ends with a four-colour practice pool with Hint. In
play, legal spots that close a square show a bud, a status line says what
the turn offers, and the bulb asks `TideCoach` for a move and its reason.
The idea page explains the trade between placing for now and for later.

Known in the grey box: undo shows the next two tiles and then takes the
move back, so a player can peek one hand ahead. Decide before release:
keep it (gentle), or deal the same hand again after undo but count the
pool as unranked.
