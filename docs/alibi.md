# ALIBI spec

Status: phases 1 to 3 built on 2026-12-06 (model, solver, generator, playable
board with three packs and the daily). Progress is in section 13.

ALIBI is the fourth app on the shared shell, after EST, SEEP and DIG. It is
a murder-mystery placement puzzle: put every person in the house on the
floor plan so that each row and each column holds exactly one person and
every clue is true. The last person in place reveals the killer.

The genre is open: many apps play it (Roomers, Roomdoku, Crimoku, Detective
Sudoku, Verdict). The best-known version is Manuel Garand's Murdoku. ALIBI
uses the mechanic only. It never uses Murdoku's cases, its clue wording, its
characters or its art. Every case, name, room theme and icon in ALIBI is our
own. The store listing names Murdoku for search only (MZ, 2026-12-07):
"murdoku" in the keyword field. Never in the promotional text or the
description (MZ, 2026-12-08), the app name, the subtitle or the app
itself. MURDOKU is a filed trademark (UK00004336152).

## 1. Identity

| Item | Value |
| --- | --- |
| Target and folder | `ALIBI`, `ALIBI/` (mirrors `DIG/`) |
| Bundle id | `com.centaur-labs.alibi` |
| Defaults prefix | `alibi` |
| Support purchase | `alibi.support` |
| Telemetry product | `alibi` (new entry in `PRODUCTS` in `telemetry/worker.js`) |
| Daily salt | `Seed.daily(salt: "alibi")` |
| Devices | iPhone and iPad (`TARGETED_DEVICE_FAMILY: 1,2`) |
| App Store name | `ALIBI - Murder Sudoku Puzzle`, subtitle `Daily whodunit logic grid` (2026-12-07, for search; MZ can overrule) |

ALIBI lives in this monorepo. It reuses `GameShell` and `GridKit` and adds
no new package.

## 2. Rules

### 2.1 The board

- A square grid, N by N. N is 5, 6 or 8 (see §6).
- The grid is split into rooms. A room is a connected group of cells with
  a name ("Kitchen", "Library"). Every cell belongs to exactly one room.
  A room has at least three cells.
- A cell holds floor or one piece of furniture. Furniture has a kind and
  one property:
  - **Blocking** furniture: nobody stands there. Table, bookcase, plant,
    piano, stove, bath.
  - **Seat** furniture: a person can be there. Chair, sofa, bed, rug,
    bench.
- Some outer edges carry a window. "By the window" means a cell on an edge
  with a window.

### 2.2 The people

- There are exactly N people: one victim and N − 1 suspects.
- Each row holds exactly one person. Each column holds exactly one person.
- Nobody stands on blocking furniture.
- **The murder rule:** the murderer is the only person in the victim's
  room. The victim's room holds exactly two people. Every case guarantees
  this.

### 2.3 Clues

Every person has one to three clues. Every clue is true in the solution.
The clue vocabulary is closed: each kind is one predicate in code, one
solver rule and one line of text. A view never restates a clue.

Clue kinds on one person:

| Kind | Example text | Predicate |
| --- | --- | --- |
| `inRoom(R)` | "Ana was in the Library." | cell in room R |
| `notInRoom(R)` | "Ana never went into the Kitchen." | cell not in room R |
| `onFurniture(K)` | "Ben sat on a chair." | cell holds K |
| `besideFurniture(K)` | "Ben stood beside a plant." | an orthogonal neighbour holds K |
| `byWindow` | "Cleo was by a window." | cell on an edge with a window |
| `inCorner` | "Cleo hid in a corner." | cell is a grid corner |
| `alone` | "Dev was alone." | room holds one person |
| `inCompany(k)` | "Dev was with two others." | room holds k + 1 people |

Clue kinds on two people:

| Kind | Example text | Predicate |
| --- | --- | --- |
| `sameRoom(P)` | "Eli was with Ana." | same room |
| `otherRoom(P)` | "Eli never saw Ana." | different rooms |
| `northOf(P)` | "Fay was north of Ben." | row(A) < row(B) |
| `westOf(P)` | "Fay was west of Ben." | column(A) < column(B) |
| `diagonalTo(P)` | "Gus was diagonal to Cleo." | rows and columns both differ by 1 |

Orthogonal adjacency between two people can never be true (one person per
row and column), so it is not a clue kind.

The victim may carry clues too. The case text never names the murderer.

## 3. The solver

`AlibiSolver` follows `MineSolver`: it is the one source for hints, for the
"why" line on a conflict, for grading, and for the generator's
verification. Do not restate a rule in a view.

State: a domain per person, the set of cells that person can still stand
on. The player's pencil marks never feed the solver.

### 3.1 Rules, in human order

Each rule has a tier. The tier is the difficulty a case needs.

| Tier | Rule | What it removes |
| --- | --- | --- |
| 1 | **Clue filter** | Cells where a one-person clue is false. Blocking furniture. |
| 1 | **Placed** | A person with one cell left takes that row and column from everyone else. |
| 1 | **Last in line** | A row (or column) where only one person can still go puts that person in it. |
| 2 | **Locked line** | A person whose cells all lie in one row (or column) takes that line from everyone else. |
| 2 | **Pair clue** | Two-person clues, applied both ways (arc consistency). |
| 2 | **Room count** | `alone`, `inCompany(k)` and the murder rule bound how many people a room holds. |
| 3 | **Closed group** | k people whose cells cover only k rows (or columns) take those lines from everyone else. |
| 3 | **What if** | Try one cell for one person. If tier 1–2 rules then leave someone with no cell, remove that cell. |

`deduce(state) -> Deduction?` returns the first step of the lowest tier.
A `Deduction` holds the rule, the person or line it is about, the cells it
removes, the clue that proves it, and one line of text built from those
values.

### 3.2 Uniqueness

`countSolutions(case, limit: 2)` searches every placement with domain
pruning. It stops at two. A case is valid only when it returns 1. For 8 by
8 the search tree is at most 8! = 40,320 leaves before pruning.

## 4. The generator

A case is a seed. `AlibiCase.generate(size:theme:tier:using:)` takes a
`RandomNumberGenerator` and never calls `.random()`.

1. **Rooms.** Grow R rooms from R seed cells, one random frontier cell at
   a time, until every cell has a room (R = 4 on 5 by 5, 5 on 6 by 6,
   7 on 8 by 8). Retry when a room is under three cells.
2. **Furniture.** Place furniture from the theme's catalogue in each room,
   about a third of all cells, about a third of those blocking. Every row
   and every column keeps at least two standable cells.
3. **Placement.** A random rook placement: one person per row and column,
   never on blocking furniture.
4. **Murder.** Choose a room that holds exactly two people. One is the
   victim, the other the murderer. When no room holds two, go back to step 3.
5. **Clue pool.** List every true clue for every person.
6. **Clue choice.** Give every person one clue, chosen at random. Add
   clues until the solver, limited to the target tier, solves the case.
   Then try to drop each clue; keep it dropped when the case still solves.
   No person ends with zero clues or more than three.
7. **Verify.** `countSolutions` is 1, and the hardest rule used is the
   target tier. When either check fails, retry with the next sub-seed, up
   to the size's attempt budget (as `MineSize.noGuessAttempts`).

Budget: generation on an iPhone finishes under 300 ms for 8 by 8, as for
DIG. If it does not, the 8 by 8 pack loads pre-generated seeds that a
script found.

Seed contract (same as SEEP): changing a pack id, the level count, the
theme catalogue, the clue vocabulary or the generator changes every case
players have seen. The generator carries a version number. A new version
ships as new packs and a new daily salt.

## 5. Themes and copy

A theme is data: room names, a furniture catalogue per room kind, the
window rule, and a list of names for the people. Version 1 has three
themes, one per pack: a cottage, a manor, a grand hotel.

- People are first names from a fixed list in the theme, with an initial
  and a colour. No portraits in version 1.
- Clue text comes from one template per clue kind (§2.3).
- All copy (clue templates, room names, tutorial, store text) goes through
  the humanizer skill before it ships. No em dashes in rendered copy.
- Furniture icons are drawn in SwiftUI (`Canvas`), our own design, in the
  `GameAccent` palette.

## 6. Packs, daily, scoring

| Pack | Size | Theme | Tiers | Levels |
| --- | --- | --- | --- | --- |
| Cottage | 5 by 5 | cottage | 1 | 30 |
| Manor | 6 by 6 | manor | 1–2 | 30 |
| Grand Hotel | 8 by 8 | grand hotel | 2–3 | 30 |

- Levels unlock in order through `LevelStore`.
- The score is solve time in centiseconds. `LevelStore.best` stores it.
- Stars: 3 for no hint, 2 with a hint.
- **Daily case:** 6 by 6, tier 2, theme rotates by weekday. Never ranked.
  `DailyStore`-style streak on UTC days, as EST and SEEP.
- **Leaderboards:** `alibi.cottage.time`, `alibi.manor.time`,
  `alibi.hotel.time`. Total best time over all 30 cases, submitted only
  when every case is solved and none was hinted. Centiseconds, ascending.
  Same shape as SEEP's pack totals.

## 7. Play

### 7.1 Screen

- Top: the chrome row (`GameExitButton`, undo, hint) and the clock.
- Middle: the board. `GridBoardView` draws cells. A room-wall overlay draws
  thick borders where neighbouring cells have different rooms, and window
  marks on edges.
- Bottom: the people tray. One token per person (initial and colour), and
  the clue list. Tapping a token shows that person's clues and highlights
  the cells still open to them (only when the "show candidates" setting is
  on, off by default).
- iPad and iPhone Duo inner display (regular width): board on the left,
  tray and clues on the right. Size decisions read the window, never
  `UIScreen.main`.

### 7.2 Moves

- **Place:** drag a token onto a cell, or tap a token and then a cell. A
  person already on the board moves.
- **Remove:** drag a placed token off the board.
- **Mark:** tap an empty cell with no token selected to cycle its mark:
  none, cross (nobody here). Long press clears a cell.
- **Auto-cross** (setting, on by default): a placed person greys their row
  and column.
- **Undo:** a stack of boards, as `FloodGame`.

### 7.3 Conflicts, never spoilers

A placement that breaks a visible rule shows at once: two people in a line,
a person on blocking furniture, a clue that is now false. The token turns
the danger colour and one line says which rule broke, from the solver's
predicate. ALIBI never compares a placement with the hidden solution. A
wrong but legal placement shows nothing until it leads to a conflict.

### 7.4 The reveal

When all N people stand and every clue is true, the board is the solution
(the case is unique), so the killer is already known: the other person in
the victim's room. The case closes on that move: the stamp lands, the
victim's room lights, and the result card names the killer and why
(`AlibiRules.verdict`). There is no accusation step (MZ, 2026-12-07: it
covered the map and asked for an answer the board already gave).

## 8. House onboarding checklist

Every item from `docs/shell-extraction.md`:

1. **Guided first play.** `AlibiTutorialView` on one 5 by 5 board, same
   size every step: the goal; one person per row and column; a clue
   removes cells; a worked placement; a worked conflict; a practice case
   the player solves; the murder rule and the accusation. Gated by
   `alibi.hasSeenTutorial`; the rules sheet replays it.
2. **A "why" for every failure.** §7.3 and §7.4, from the solver.
3. **Explainer.** "How a case narrows": a live board where the player turns
   clues on one by one and watches each person's cells shrink, then sees
   the closed-group rule on one example.
4. **Hints that teach.** Two steps, as EST: first the rule and the person
   ("Look at Ben's clue."), then the cells it removes. A hint marks the run
   hinted: it keeps a personal best and never reaches the leaderboard.
5. **Play Style.** Which rule tiers the player solves without hints, how
   often hints are used and on which rule, wrong accusations, average time
   per pack. `ALIBIStats` over `LevelStore`.
6. **Screenshots** of the tutorial, the explainer and the board.

## 9. Code layout

```
ALIBI/App/        ALIBIApp, ALIBIIdentity
ALIBI/Models/     AlibiCase, Clue, AlibiSolver, AlibiGenerator, AlibiTheme,
                  AlibiPacks, AlibiGame (one run: moves, undo, clock, hint,
                  accusation), ALIBIStats, ALIBILeaderboard, ALIBITelemetry
ALIBI/Views/      title, level grid, game, board, tray, tutorial, explainer,
                  play style, settings, leaderboards
ALIBI/Resources/  Assets.xcassets
appstore/alibi/   app.json, appstore.md, review notes, metadata
```

Rules live in `Models/`. Views read the solver and the game. The rooms
overlay starts in `ALIBI/Views/`; it moves into `GridKit` only when a second
region puzzle needs it (same rule as `docs/game-factory.md`).

Shell and GridKit changes expected:

- `GridBoardView` takes a drop from outside the grid (the tray drag). This
  is a GridKit change; EST, SEEP and DIG must still build.
- `project.yml`: the `ALIBI` target, scheme and entitlements (Game Center).
- `telemetry/worker.js`: the `alibi` product and its activity keys,
  deployed before the first TestFlight build sends.

## 10. Build order

Each phase ends with `xcodegen generate` and a clean build of all four
schemes. One commit per phase.

1. **Model and solver.** `AlibiCase`, `Clue`, `AlibiSolver` with tiers,
   `countSolutions`. Unit tests on hand-made cases for every rule.
2. **Generator.** Rooms, furniture, placement, clues, verify. A test that
   generates 100 cases per pack with fixed seeds and checks uniqueness,
   tier and the murder rule. Measure the 8 by 8 time.
3. **Playable board.** Target, title, game screen, place, mark, undo,
   conflicts, accusation, one pack. First build to MZ's iPhone.
4. **Packs and daily.** Three packs, level grid, stars, daily and streak.
5. **Checklist.** Tutorial, hints, explainer, Play Style.
6. **Shell.** Settings, leaderboards, telemetry product, support purchase,
   icons, `appstore/alibi/`.

## 11. Defaults chosen (MZ can overrule)

- Generated cases with hand-written themes, not hand-written cases.
- Sizes 5, 6, 8. No 7 by 7 pack.
- Conflicts show at once; wrong but legal placements never show.
- "Show candidates" off by default; auto-cross on by default.
- Leaderboards are pack totals, as SEEP. The daily is never ranked.
- No multiplayer in version 1. ALIBI does not use `ClaimRace` or the table
  layer.

## 12. Steps for MZ

- Check the App Store name and the trademark for "ALIBI" in games before
  `appstore.sh alibi create`.
- Create the app record and set Pricing and Availability in the web UI
  (the two steps the API cannot do).
- Accept or change the defaults in §11.

## 13. Progress

Phases 1 to 3, 2026-12-06:

- `AlibiCase` (floor, clues, text), `AlibiRules` (conflicts, murder rule,
  accusation), `AlibiSolver` (the eight rules in three tiers, the text for
  each step, `countSolutions`), `AlibiTheme` (cottage, manor, grand hotel),
  `AlibiGenerator`, `AlibiPacks` (packs, levels, daily, progress),
  `AlibiGame` (one run). `ALIBITests` covers conflicts, the murder rule, one
  solver rule, uniqueness of generated cases, seeds, and a full solve by
  hints alone. CI runs it.
- Generator choices that differ from section 4. Clues are added against
  tier 1 and 2 only, then the drop pass runs at the pack's full tier: tier 3
  during the add step took seconds. The what-if rule tries only people with
  four cells or fewer, fewest first.
- Generation time on an M-series laptop, optimized build, 30 cases each:
  Cottage 2 ms median, Manor 21 ms median and 108 ms worst, Grand Hotel
  255 ms median and 1 s worst. The case builds off the main actor behind a
  "Setting the scene" spinner. Generated cases measured: 0 of 90 with more
  than one answer; Grand Hotel needs tier 3 in 19 of 30.
- The board: tap a person in the roster, then a cell. The roster is also
  the tab strip for the case file: one person's clues show at a time, the
  last person tapped, picked up or named by a hint. Tapping a placed
  person's own cell again puts them down; it never removes them. Removing
  is Back to roster in the case file, or a long press on the cell. Tap an
  empty cell to cross it out. Drag from the tray is not built:
  it needs a drop API on `GridBoardView`.
- Furniture uses SF Symbols for now. The icon is a placeholder drawn by a
  script. Both are replaced before the store.
- Not built yet: tutorial, explainer, Play Style, settings, leaderboards,
  telemetry product, support purchase, alternate icons, `appstore/alibi/`
  (phases 5 and 6).

## 14. Pixel art study (2026-12-06)

`studio/alibi/` draws cases as top-down pixel art with depth: a back wall
above the top row and short walls where rooms meet. The art is four sheets
from Codex image generation (floors, walls, furniture, people, prompts in
`studio/alibi/sheets/*.txt`); the board is composed from the case grid, so
it is the same picture for the same seed. See `studio/alibi/README.md`.

In the app since build 4 (2026-12-07): `AlibiPixelBoardView` draws the same
board from tiles baked by `scripts/alibi-bake-pixel.swift`, with crosses,
person badges, conflicts and hints on top. A chrome button switches to the
plain plan. Follow-ups are issues #12 to #21.

Build 7 (2026-12-07), the 8-bit pass: ALIBI installs its own `GameLook`
(brick, ivy and brass accents, parchment or dark wood, square pixel buttons,
monospaced labels) and a 5 by 7 pixel font for titles. The title screen
shows a house generated from the day with three people and a body. In a
case the map takes the full width; under it a roster of sprites, one slot
per person, empty while that person is on the map; under that the clues in
two columns, each headed by the person's sprite. Letters are gone from the
pixel board. A person who breaks a rule stands on a red ring. Room names
seek a corner of their room, off the floor.

Build 25 (2026-12-08): two sets of rules, shown apart. The grid's rules
(one per row and column) mark the shared row or column with a dashed
brass edge and give both people a brass ring; the status line says "Row
or column". A broken clue (or the murder rule) gives a red ring, turns
the clue red in the case file, and the status line says "Clue broken".
Blocking furniture refuses a person: nobody lands, they stay in hand, and
the status line says why.

Build 9: the chrome shows only the clock; the map is sized from the screen
width; roster slots are one fixed square. Every two rooms that touch get
one door (decoration only, from the plan).

Phases 5 and 6, build 10 (2026-12-07): the five-step tutorial with a
practice case, the explainer, Play style, Settings (pixel house, immersive
mode, keep awake, reset), three Game Center leaderboards of pack totals,
the `alibi` telemetry product, the support purchase, the pixel icon and the
listing draft in `appstore/alibi/`. ALIBI is free like EST (MZ,
2026-12-07). Before 1.0 shipped (MZ, 2026-12-09), the support purchase
also opens the other themes and their app icons; the country house,
the ski chalet, the leaderboards and the daily stay free. Left: the screenshot UI tests and the App Store record.
