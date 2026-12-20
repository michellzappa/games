# EST — agent notes

EST is a SwiftUI iPhone/iPad spinoff of the card game SET. 81 cards, four traits,
three values each. The app name shuffles its letters in-app (EST/TSE/STE/…);
the canonical product name is EST.

## Build

XcodeGen is the source of truth. Never hand-edit `EST.xcodeproj`.

```
xcodegen generate
xcodebuild -project EST.xcodeproj -scheme EST -destination 'generic/platform=iOS Simulator' build CODE_SIGNING_ALLOWED=NO
```

Run `xcodegen generate` after adding or removing a source file under `EST/`.
A missing new file surfaces as misleading "has no member" errors in other
files, not as "file not found". Files under `Packages/` are picked up by SPM
without a regenerate.

## Packages

`docs/shell-extraction.md` is the plan and the progress log. The repo is
the monorepo for the Centaur Labs games. `docs/game-factory.md` is the bar
every game must pass and the pipeline a new game follows (pitch, rule
probe in `studio/<game>/sim.mjs`, grey box, look, store). The next game is
TIDE, in grey box: `docs/tide.md`.

- `Packages/GameShell`: chrome, `Appearance`, `GameAccent`, buttons, glass,
  audio, confetti, telemetry, feedback, support purchase, Game Center,
  `LeaderboardView`, `RunStore`, `GameIdentity`. No game logic, no `Card`.
  `CatalogGame` (MoreGames.swift) lists the games live in the App Store for
  Settings > More games, with a 120 px icon each in `Resources/`. Add a game
  there when it goes live, and to the Games group on centaur-labs.io
  (michellzappa/blog, `lib/apps.ts`). `MoreGamesButton` puts one other
  game (`CatalogGame.suggestion`, one per UTC day) under the buttons of
  every result screen except ALIBI's, whose result must fit without
  scrolling. Telemetry counts `more_games_shown` and
  `more_games_<product>_opened`; the Worker allows both for every game.
  The plan behind it is `docs/centaur-club.md`. The local type check
  below cannot see `Bundle.module`; CI can.
- `Packages/GridKit`: grid primitives for square-cell puzzle games.
  `GridLayout` is the one copy of the cell-fit math; every board view in
  EST reads its side, frames and centers from it. `GridBoardView` reports
  taps and drags as `(row, column)`. `LevelStore` keeps pack progress.
  `SeededGenerator` and `Seed` make a level a seed and a daily a date; a
  board generator must take a `RandomNumberGenerator`, never call
  `.random()` directly.
- Everything the app reaches must be `public`, including memberwise inits,
  which Swift never makes public: write the `init` by hand. A missing
  `public` shows as "inaccessible due to 'internal' protection level", or,
  inside a large SwiftUI expression, as "unable to type-check this
  expression in reasonable time". Extract the row into a function first, and
  the real error appears.
- `GameIdentity.install(_:)` runs in the `App` initializer, before any shell
  code. Every persisted key, Info.plist key, header and product id derives
  from `GameIdentity.current.product`, so EST's stored keys did not change.
- Shell views take game content as parameters: `SupportView(confetti:)`,
  `LeaderboardView(boards:onOpen:)`, `ConfettiView(colors:shape:)`,
  `SettingsView(about:confetti:look:game:afterPrivacy:)`. EST's versions are
  `ConfettiView.cards()`, `ESTLeaderboardView`, `ESTSettingsView`.
- Card-only look settings live in `CardAppearance` (fill style), not in the
  shell `Appearance`.
- A game styles the shell through `GameLook`, installed in the `App`
  initializer next to `GameIdentity`: the three accent colours, the screen
  background, the button shape (`.rounded` glass or `.pixel` square with a
  hard outline and drop) and the font design. `GameAccent`,
  `Appearance.gameBackground` and `GameButtonStyle` read it. A game with no
  look (EST, SEEP, DIG) is unchanged. Do not write a game's own buttons or
  colours to get a different look: extend `GameLook`.
- Haptics follow the factory standard (`docs/haptics.md`). Play them by
  name through `GameHaptics.swift` (`.haptic(.on, trigger:)`, or a model's
  `HapticPulse`); it is the only file that may call `sensoryFeedback`.
  CI runs `node vendor/factory/haptics.mjs --check`. No game has a haptics
  setting: the system setting is the switch. `vendor/factory/` is synced
  from the factory repo with `node ~/Dev/factory/tools/sync.mjs .`; never
  edit it here.

- Rating prompts follow the factory standard (`standards/ratings.md`). Each
  app has one `<App>/App/RatingPrompt.swift` holding `RatingPrompt.shared`,
  a `RatingPromptController.native` from `HouseKitCore` and `HouseKitUI`
  (`michellzappa/housekit`, pinned exact in `project.yml`). Only a file named
  `RatingPrompt` may call a review API. A screen calls the helper by event
  name: `recordSatisfaction()` on the post-round screen after a win (EST: a
  finished solo round, SEEP: a won board, DIG: a cleared board, ALIBI: a
  solved case, once the end card shows), never after a loss; `cancelPending()`
  when the person leaves that screen; `recordError()` on a user-facing error.
  The shell reports its own errors (feedback delivery) through
  `UserFacingError.report()`, and each `App` initializer installs the
  handler. The prompt stays silent in a simulator, under XCTest, on CI and in
  a screenshot run (`ESTTelemetry.isAutomatedRun`). The pacing is the house
  default. CI runs `node vendor/factory/ratings.mjs --check`. Android has its
  own prompt file, `android/.../RatingPrompt.kt` (see "Android" below).

- Android lives in `android/` (Kotlin, Compose, package `com.centaurlabs.est`;
  spec in `docs/android.md`). The laptop has no JDK or Android SDK: never run
  Gradle here. CI (`.github/workflows/android.yml`) assembles the debug APK
  and runs the JVM unit tests; for a local check use `remote-build` on the
  mini. It follows the same two house standards as iOS. Haptics play by name
  through `GameHaptics.kt`, the only Android file that may call a platform
  haptic API. The rating prompt is `RatingPrompt.kt` (pacing controller with
  unit tests, the only file that calls Play In-App Review). `GameModel.recordFinish`
  calls `recordSatisfaction()` once per finished solo round (full deck, Quick
  27 or the daily deal); a party round never does. `cancelPending()` runs
  when a round starts, restores or ends, and when the activity leaves
  RESUMED. `MainActivity.followRatingPrompts` waits `settleDelayMs` and then
  launches the review. The prompt stays silent in debug builds, under a
  monkey or a test harness. Android has no network, feedback or nearby
  surface, so no `recordError()` call site exists yet: a new error notice
  must call it.

Versioning: `MARKETING_VERSION` and `CURRENT_PROJECT_VERSION` live in
`project.yml`. Before every agent validation/build, bump
`CURRENT_PROJECT_VERSION` by 1, then run `xcodegen generate`; never reuse a
build number for a new build. This applies to ordinary work-in-progress builds
as well as builds handed to MZ for testing. Keep `MARKETING_VERSION` unchanged
unless the task is a release/versioning task. Settings shows the numbers.

The shared scheme is declared in `project.yml` (`scheme: testTargets: []`).
Do not remove it: without it a regenerate leaves the project scheme-less and
`xcodebuild -scheme EST` fails.

macOS ships bash 3.2, where `"${array[@]}"` on an empty array trips `set -u`.
Use `${a[@]+"${a[@]}"}` when an argument is optional. This broke
`scripts/appstore.sh` only when the App Review phone was omitted.

The green gate is a clean build. MZ tests by hand — do not boot simulators or
drive the UI unless asked.

## Screenshots and UI tests

`appstore/devices.mjs` is the single source of truth for device classes. Every
script reads the simulator name, pixel size, and ASC display type from it.
Apple requires a screenshot set for every device class the app supports, so
iPhone and iPad are both mandatory while TARGETED_DEVICE_FAMILY is "1,2".

- A SwiftUI `Form` is lazy. A row below the fold is absent from the
  accessibility tree, not merely unhittable, so `waitForExistence` fails before
  any scroll happens. Scroll first, then re-check existence each pass. This is
  what `scrollToTap` in `ScreenshotTests.swift` does.
- Wait on `GameExitButton` to detect a running game. The deck pile is not
  universal: the iPad duel table seats players instead of showing piles.
- `capture.sh` exports attachments even when the test fails, then exits
  non-zero. A failed run still holds its captures and the UI hierarchy at the
  failure, which is the only way to diagnose a device-specific break.
- `capture.sh` keeps only lowercase-slug names. A failed run also exports UI
  hierarchies, debug descriptions, synthesized events, snapshots, and a screen
  recording.
- The renderer refuses to render a missing capture unless `--allow-missing` is
  passed. A silent placeholder once produced six blank iPad panels that passed
  size validation and were ready to upload.

## Invariants

- Card identity: `id = (count-1)*27 + tint*9 + symbol*3 + fill`. The set math
  in `Card.swift` uses trit sums mod 3; `completing(_:_:)` derives the unique
  third card. Do not duplicate set-validation logic anywhere else.
- Table rules live only in `GameEngine`: 12 cards, deal +3 while no EST is
  present, replace in place when at 12, compact when above 12.
- A match celebrates for `GameEngine.celebrationDuration` before replacements
  deal; input is blocked meanwhile and the solo clock ends at the final match
  moment, not after its celebration. `onAutoAdvance` fires after the engine
  advances on its own — the network host rebroadcasts there.
- Buttons: every control the player taps uses `GameButtonStyle` through
  `.buttonStyle(.game(role, tint:, size:))` in `ButtonStyles.swift`. Three
  rules: one `.primary` per screen, tints come from `GameAccent` (mapped onto
  the active card palette, never the system accent), and a row is one size so
  it cannot taper or wrap. Do not use `.bordered` or
  `.borderedProminent` in game UI. Settings is a Form and keeps native rows.
- Every card-shaped surface draws through `CardChrome` in `CardView.swift`:
  the face, the back, a pile layer, an empty slot. It owns the corner
  fraction, the surface color, and the two border colors. Do not write a
  `RoundedRectangle` for a card anywhere else. The piles once used their own
  radius and their own gray, so a themed board sat above mismatched piles.
- Liquid Glass: use the `glassPanel`/`glassButtonSurface` helpers in
  `GlassHelpers.swift` (iOS 26 glass, material fallback). Do not call
  `glassEffect` directly elsewhere.
- One interrupted solo run survives a relaunch. `GameEngine.savedRun(hintUsed:)`
  and `restore(_:)` move the table as card ids; `SoloRunStore` holds the JSON
  in UserDefaults and drops a run older than three days. A restored run sets
  `wasPaused`, so it keeps a personal best and never reaches the leaderboard.
  Ending a game from the exit dialog clears the save, because the dialog
  promises the run is lost. Party and network runs are never saved.
- `GameFlipButton` turns the card symbols to face another player, through the
  `estCardRotation` environment value that `CardView` reads. Only the symbols
  turn: the grid keeps the same cards in the same cells, so a player reading
  the table does not lose their place. It sits opposite `GameExitButton` in the
  same chrome row, and only on shared-device screens: solo and local party. A
  network game gives every player their own device, so it has no flip button.
  Every tap is a quarter turn, on every screen: half a turn moves only
  triangles and the three-symbol arrangement, so it reads as almost nothing.
- `PartySession` wraps `GameEngine` for one-device multiplayer. Solo views talk
  to `GameEngine` directly.
- Multi-device party (`NetworkPartySession`) runs over a `GKMatch` (online or
  nearby via Game Center matchmaking). The device with the lowest gamePlayerID
  is host and owns the only real `GameEngine`; clients send buzz/select events
  and render full-state JSON snapshots (`NetMessages.swift`). Times cross the
  wire as remaining seconds, never dates. Claim/lockout rules live in
  `ClaimRace.Configuration`; local and network party sessions reuse them; do
  not fork them.
- `NetworkPartySession` runs over a `PartyTransport`: `GameCenterTransport`
  (a `GKMatch`) or `NearbyParty` (MultipeerConnectivity, no internet, no
  Game Center sign-in). Player ids are opaque strings and the lowest id is
  host. `NearbyParty` gives the host an id that starts with `0-` and a joiner
  one that starts with `1-`, so the device that opened the table runs the
  engine. Ids cross the wire in a lobby `hello` after each connection opens.
  Nearby reliability rules (spotty joins and mid-game drops on real phones):
  reuse the stored `MCPeerID` (a fresh one leaves stale copies in other
  browsers); retry a join on a fresh `MCSession` before showing a failure;
  give a dropped device `NearbyParty.reconnectGrace` seconds to come back
  before `onPlayerLeft` fires; keep the screen awake in the lobby and in a
  network game, because a locked screen backgrounds the app and the system
  drops every peer link. Encryption is `.optional`: it still connects to a
  build that uses `.required`, but `.none` would not.
  The service type `est-party` must match `NSBonjourServices` in
  `project.yml`. `EST/Info.plist` is generated by XcodeGen from the `info:`
  block, because array keys cannot use `INFOPLIST_KEY_` settings; its
  version keys point at `MARKETING_VERSION` and `CURRENT_PROJECT_VERSION`.
- `BoardGridView` and `PilesView` take plain values (with engine convenience
  initializers) so local engines and remote snapshots share the same views.
- A network game ends only when fewer than `PartySession.minimumPlayerCount`
  devices remain. Otherwise the player leaves their seat and play continues;
  their won cards stay out of play, so the deck math is unchanged.
- Host migration: the lowest gamePlayerID among connected devices is host, so
  a host that leaves hands the role to the next device. The new host rebuilds
  authority from its last snapshot through `GameEngine.adoptAsHost`. The
  snapshot carries `outOfPlayIDs` and per-player `collectedIDs`, all of them
  cards that were face up, so nothing secret crosses the wire; the remaining
  deck is reshuffled locally because its order was never sent. A trio that was
  still celebrating resolves during the handover, and no claim survives it.
  Palette slots are pinned per player in `colorIndexes`, so a departing player
  does not recolor the rest.
- Real matchmaking needs the app record + Game Center capability live in App
  Store Connect; two signed-in devices (or device + simulator) are needed to
  test it.
- Only leaving the app pauses a solo run, and only a paused run (or a
  restored one, or a hinted one) stays off the leaderboard. The exit and
  hint dialogs and `.inactive` (Control Center, Notification Center) keep
  the clock running. They used to pause, which silently disqualified most
  full-deck runs. The HUD shows a `nosign` mark beside the timer once a run
  is unranked.
- The solo hint has two steps: one card of a set, then a second card of the
  same set. The third is never shown. `hintSet` resets when the table
  changes.
- EST does not show `GKAccessPoint`: it floated over the top-leading corner
  whatever the layout. The title toolbar has a Leaderboards button instead.
- `GameCenterManager.submit(_:completion:)` reports the Game Center error.
  EST counts `leaderboard_submitted` and `leaderboard_submit_failed` in
  telemetry; a failure count with no successes means the leaderboards are
  not live.
- Leaderboards go live only when they are added to an app version in App
  Store Connect (version page, Game Center section) and that version is
  submitted. `scripts/appstore.sh setup` creates them but does not attach
  them, so `submit` stops until `LEADERBOARDS_ATTACHED=1` says someone
  checked.
- Game Center leaderboard IDs: `est.solo.completion.time` (full 81-card solo)
  and `est.quick.completion.time` (Quick 27). Scores are centiseconds
  (elapsed-time format, ascending). Both must be created in App Store Connect
  with exactly these IDs before submission works.
- Quick 27 is `GameEngine.Variant.quick`: 27 cards that hold one trait at
  its first value (`Card.quickDeck(holding:)`), 9 on the table. The player
  picks the trait on the Solo menu (`quickTrait` UserDefaults key, fill by
  default). Every choice shares the one Quick leaderboard and personal best:
  the decks are the same game under a relabeling.
- `PlayerStats` adds `fastestSet`, `longestStreak` and `currentStreak` as
  optionals, so a snapshot from an older build still decodes. Never add a
  non-optional field to `Snapshot`: a failed decode resets every stat.
  `RunInsight` holds one run's numbers for the game-over card.
- `GameEngine.start(variant:using:)` takes a generator; `GameEngineTests`
  seeds it so every table-rule test reproduces.
- The daily deal (`RootView.Screen.daily`, `SoloGameView(isDaily:)`) is the
  full deck shuffled by `Seed.daily(salt: "est")` on the UTC day. It is never
  saved (the saved solo run stays untouched), never ranked, and skips the
  hint warning. `DailyStore` keeps today's best and a streak of consecutive
  UTC days with a finished daily. Changing the salt or the shuffle changes
  every player's daily.
- Trait explanations come from `Card.audit(_:_:_:)`, which returns one
  `TraitVerdict` per trait. `violationDescriptions` and the tutorial's
  `TraitAuditView` both read it; do not restate the rule in a view.
- `TrainingView` is the "Is this a set?" drill, opened from the title
  screen. Questions come from `Card.trainingTrio()`: half sets, most of the
  rest near misses from `nearMissTrio()`. The answer reads `TraitAuditView`.
  Near misses lean toward the traits missed in play
  (`PlayerStats.mismatchesByTrait`, through `nearMissTrio(breaking:)`); every
  trait keeps a weight of at least one.
  The best streak is the `trainingBestStreak` UserDefaults key.
- `TutorialView` is the guided tour (goal, traits, worked set, worked non-set,
  practice board, table rules). First launch shows it over the title screen,
  gated by the `hasSeenTutorial` UserDefaults key; the rules sheet replays it.
  Every card it draws is `TutorialView.cardSide`, on every step: fixed cells,
  not flexible grid columns, because a `CardView` inside a `ScrollView` has no
  reliable height to grow into, and a card that changes size between steps
  reads as a different kind of thing.
- Look settings live in `Appearance.shared` (theme, motion, contrast) and
  `CardAppearance.shared` (fill style). `Card.Tint.color` delegates to the
  active theme through `GameAccent`; never hardcode card colors in views.
  The icon generator script keeps its own baked colors.
- Signing is automatic with no team hardcoded in `project.yml`, so forks can
  choose their own Apple Developer account. App Store archive scripts require
  `EST_TEAM_ID`; simulator builds still need `CODE_SIGNING_ALLOWED=NO`.
- iPhone and iPad (`TARGETED_DEVICE_FAMILY: 1,2`); iPhone remains portrait,
  while iPad supports portrait and landscape so four seats can use every edge.
  Square-ish large-screen iPhone windows use the same responsive four-seat
  layout when there is enough room.
- Solo rules MZ decided (2026-08-29): no mismatch penalty, auto-deal the extra
  3 cards, matchmaking open to friends + nearby + strangers. A hinted solo run
  keeps the local personal best but never submits to the leaderboard.
- Modes MZ decided: solo and duel. The UI exposes two-player duel on iPhone,
  and two- or four-player one-device tables on iPad; iPad matchmaking can also
  fill the existing four-player network roster.
- Never attach `.task` to a `Group` whose branches are mutually exclusive.
  SwiftUI applies the modifier to each branch. A state change that switches the
  branch destroys that view and cancels the task that set the state. This kept
  Community on "Loading…" forever. `CommunityView` in GameShell holds a
  `Phase` enum inside one stable `List`, and the `.task` sits on the `List`.
- Telemetry: the shell counts `launches` in `TelemetryCoordinator.start()`;
  a game never records its own launch key. Simulators, XCTest and screenshot
  runs send nothing (`ESTTelemetry.isAutomatedRun`), so CI cannot reach the
  Worker. Settings > Community is the shell's, one per game.

## SEEP

The second app, a flood-fill puzzle. `SEEP/` mirrors `EST/`: `App/`,
`Models/`, `Views/`, `Resources/`. Build:

```
xcodebuild -project EST.xcodeproj -scheme SEEP -destination 'generic/platform=iOS Simulator' build CODE_SIGNING_ALLOWED=NO
```

- `FloodBoard` owns the one move (flood the corner region) and the greedy
  solver. `FloodGame` owns a round: par is the greedy move count, the limit
  is par + 3, stars are 3 at par, 2 one over, 1 for a finish. Do not put
  rules in views.
- A level is a seed: `Seed.level(pack:index:)`. Changing a pack id, the
  level count, or `FloodBoard.generate` changes every board players have
  already seen. Add a new pack instead.
- The daily is `Seed.daily(salt: "seep")` on the UTC day, 14 by 14, five
  colors. No daily leaderboard; the streak is local.
- Leaderboards `seep.pool.moves`, `seep.lake.moves`, `seep.ocean.moves`:
  total best moves over all 30 boards, submitted only when every board is
  done and none was hinted. Integer, ascending. Create them in App Store
  Connect with these ids.
- Telemetry keys are `SEEPEvent`; the Worker whitelists them under `seep`.
  Adding a key means editing both.
- Icons: `swift scripts/generate-seep-icon.swift <AppIcon png>` then
  `generate-app-icons.swift orchard|dusk` for the alternates.

## DIG

The third app, a minesweeper. `DIG/` mirrors `SEEP/`. Build with
`-scheme DIG`.

- `MineBoard` owns the board and the three moves: dig (floods zeros),
  flag, chord. `MineSolver` owns the two rules (saturation, subset) and is
  the one source for hints, the loss reason, and no-guess verification. Do
  not restate a rule in a view.
- The start cell is seeded and always a zero. `MineLevel.board()` retries
  seeds until the solver clears the board without a guess, or the size's
  `noGuessAttempts` run out; the second value marks a board "may need a
  guess". Quarry (16 by 30, 99 mines) never verifies; Patch verifies on
  the first try 85 percent of the time; the whole search is under 300 ms.
- Leaderboards `dig.patch.time`, `dig.field.time`, `dig.quarry.time`:
  centiseconds, ascending, floors 100 / 1000 / 3000. A hinted round and a
  daily never submit.
- `GridBoardView` gained `onLongPress`; a long press cancels the tap.
- `TimeFormat` moved from EST into the shell.
- Home has three secondary controls in every game (MZ, 2026-12-09): Help,
  Leaderboards, Settings, as icons in the top bar, in that order.
  `homeToolbar(onHowToPlay:onIdea:onLeaderboards:onSettings:)` (GameShell)
  draws them; EST keeps its own Rules button in the same place and order.
  `HelpMenu` holds How to play and The idea; Play style is a Settings row,
  `PlayStyleSettingsRow`, in Data. Do not add a fourth control to home.

## TIDE

The fifth app, an edge-matching tile puzzle. `TIDE/` mirrors `DIG/`.
Build with `-scheme TIDE`; `TIDETests` is its unit target. Spec and
progress: `docs/tide.md`.

- `TidePool` is the one judge of a placement, of a closed square and of
  its free colours. `TideGame` owns the turn: the hand of two, the other
  tile to the bottom of the stack, washing when nothing fits, colour
  choice, one step of undo. Do not restate a rule in a view or a bot.
- A pool is a seed: `TideLevel.stack()`. A shore's colour and tile counts
  freeze at release; changing them, the stack generator or the shore
  order changes every pool players have seen.
- `TideCoach` is the one strategy: the in-game hint (with its reason
  line), the tutorial's sample and practice pools, and `TideBot` in
  `TIDETests` all use it. A hinted pool never reaches a leaderboard.
- The tutorial (`TideTutorialView`) teaches on scripted pools
  (`TideLesson`, real `TidePool` rules, fixed tiles) and ends with a
  practice pool: `TideLevel.practice`, four colours and 18 tiles.
- `TideBot` (in `TIDETests`) is the rule probe on the real model.
  `testShoreWinRatesMatchTheProbe` fails when a rule or count change moves
  Coral Cove out of its band. Retune tile counts, never the rule.
- `GridLayout` is ambiguous with SwiftUI's: write `GridKit.GridLayout`.
- The bloom plays `GameAudio.chime(step:)`, one note up the scale per
  anemone, so a finished pool plays a small tune.
- Telemetry keys are `TIDEEvent`, plus `shore_<id>_won` and
  `shore_<id>_lost`; the Worker whitelists them under `tide`.
- No support purchase and no app record yet.
- Art: Nano Banana 3 sheets in `studio/tide/sheets` (sand, stones,
  creatures, icon), made with `python3 scripts/tide-art-nb3.py <sheet>`
  (each sheet attaches the earlier ones as its style reference; `--edit`
  fixes one cell). Bake with `xcrun swiftc scripts/tide-bake-pixel.swift
  -o <tmp>/bake && <tmp>/bake` (the `swift` interpreter crashes on it) to
  `TIDE/Resources/Pixel` and the app icon. `TideArt` loads it. A tile is
  a stone slab with a creature centred on each edge midpoint, clipped by
  the slab, so two matching tiles show one whole creature.
- `studio/art-ledger.jsonl` logs the token counts of every art call
  (TIDE onward), so art spend can be counted.

## App Store Connect

Every script takes the app first: `./scripts/appstore.sh <app> <command>`,
`appstore/capture.sh <app> <device>`, `node appstore/metadata.mjs --app
<app>`. `appstore/<app>/app.json` holds the names, bundle id, scheme,
categories, leaderboards and screenshot order; `appstore/<app>/appstore.md`
is the listing copy. See `appstore/README.md`.

EST: the app record is `6806817604` (in `app.json`). The App Store name is
`EST - Card Trios`; the product name stays EST. SEEP and DIG: no record
yet; `appId` is empty until `create` runs, then `setup` creates the three
leaderboards each, and `seep.support` / `dig.support` follow the same IAP
steps as EST.

`scripts/appstore.sh` needs `asc` 4.x and `jq`. Version 3.x has no
`ELAPSED_TIME_CENTISECOND` formatter, and 4.x renamed flags the script uses.

One App Store Connect API key serves every app in the team. Reuse it. Do not
make a second key:

```
export EST_TEAM_ID=992N457T8D
export EST_ASC_SECRETS=~/.cartogram-secrets
```

Order matters in `setup`. Each rule below comes from a failed run:

- Do not pass `--bundle-id` to `asc app-setup info set`. App creation binds the
  bundle ID. Sending it again fails with "already been used".
- `PUZZLE` is a subcategory of `GAMES`, not a second category. Use
  `--primary GAMES --primary-subcategory-one GAMES_PUZZLE`.
- Create the Game Center detail before the leaderboards. A new app record has
  none, and the leaderboard call fails without one. The detail also clears the
  runtime error `GKError 15`, `5019 no game matching descriptor`.
- Use `grep`, not `rg`. `rg` is absent from some PATHs. The old `rg` check
  failed open and reported a false "asc does not support
  ELAPSED_TIME_CENTISECOND".
- Availability failure must not stop the run. It used to abort `setup` before
  the leaderboards were created.

In-app purchase product IDs accept only letters, digits, periods, and
underscores. The bundle ID `com.centaur-labs.est` has a hyphen, so the support
purchase cannot mirror it. The ID is `est.support`, matching the short scheme
of the Game Center IDs. It lives in `SupportStore.swift` and
`Config/ESTSupport.storekit`, and both must agree with App Store Connect.

Apple requires a screenshot set for every device class the app supports. EST
ships `TARGETED_DEVICE_FAMILY: 1,2`, so iPhone and iPad sets are both
mandatory. `appstore/devices.mjs` is the single source of truth for the device
classes; `appstore/validate.mjs` fails when a class has no screenshots.

These rules come from the real 1.0.0 publish. Each one failed first:

- Pass `--build-number` from `project.yml`. In local-build mode `asc publish`
  auto-resolves the build number from `--initial-build-number` (default 1) and
  ignores `CURRENT_PROJECT_VERSION`. Build 1 of 1.0.0 shipped that way, so the
  number Settings showed did not match the repo. `publish_app` now reads
  `project.yml` and passes it.
- Creating an app in the web UI makes a version named `1.0`, not `1.0.0`. The
  binary carries `CFBundleShortVersionString` from `MARKETING_VERSION`, and a
  build cannot attach to a version with a different string. Rename the version
  with `asc versions update --version-id ID --version 1.0.0`.
- Apple rejects `whatsNew` on an app that has never been released: "Attribute
  'whatsNew' cannot be edited at this time". Generate metadata with
  `INITIAL_RELEASE=1` until 1.0.0 ships (`EST_INITIAL_RELEASE` still works).
- App Review details require `contactPhone`. The script fails up front now.
- `asc review details-create` leaves `demoAccountRequired` true, which makes
  App Review expect credentials EST does not have. The script pins it false.
- App Privacy is not "Data Not Collected". Diagnostics default to on, so EST
  transmits Usage Data (product interaction), Diagnostics, and a weekly
  rotating device identifier. All are unlinked and not used for tracking. If
  the diagnostics default changes, this declaration changes with it.

Toolchain for App Store builds (1.1.1, 2026-09-28). App Store Connect
refuses a build from Xcode 27.1: "Build SDK build is not yet supported" and
"Build Xcode build is not yet supported". The error shows only at submit,
after the upload succeeds. This Mac has only Xcode 27.1. The Mac mini
(`mini4p.local`, Xcode 26.3) builds the archive, and this Mac signs and
uploads it:

1. Push the release commit.
2. MZ runs `ssh -4 -t mini4p.local '~/Dev/_/ios-est/scripts/mini-archive.sh
   EST'` in the macOS Terminal app. `scripts/mini-archive.sh` pulls,
   regenerates, unlocks the login keychain, and archives to
   `build/<scheme>.xcarchive`. It prints the version, build and Xcode.
3. Here: copy the archive back, then `xcodebuild -exportArchive` with
   `method app-store-connect`. This Mac holds the Apple Distribution
   certificate. Export re-signs but keeps `DTXcode`, so Apple sees Xcode
   26.3.
4. `asc publish appstore --app APP_ID --ipa EST.ipa --version X --build-number
   N --metadata-dir appstore/est/metadata --wait`, then
   `./scripts/appstore.sh est submit`.

iPhone Duo (2026-10-24). Only an iOS 27.1 SDK binary fills the Duo inner
display: a 26.x binary runs in a 375 x 667 phone window with black borders.
This Mac now has the Xcode 27.1 release from the App Store (27A9275), and App
Store Connect accepts its builds. EST 1.2.0 build 179 shipped with
`./scripts/appstore.sh est publish` straight from this Mac. The mini route
above is for Xcode 26.x builds only, and those are not Duo-ready.

- The inner display ignores the iPhone portrait lock and reports regular
  width and height, so EST gets its iPad layouts there. Size decisions read
  the window, never `UIScreen.main`: the window changes when the player opens
  or closes the device.
- Toolbar items move into the Duo side rail on their own. Home puts
  Leaderboards, Rules and Settings in `.toolbar` for that reason.
- The Duo simulator needs the iOS 27.1 runtime, and that runtime runs only
  the Duo; other iPhones use the 27.0 runtime. `simctl` cannot fold or
  unfold: MZ does it in DeviceHub (`Xcode.app/Contents/Applications`), which
  replaces the Simulator app in Xcode 27.
- App Store Connect has an iPhone Duo screenshot type. Apple requires it from
  April 2027 for 27.1 SDK apps; `appstore/devices.mjs` has no Duo class yet.

Each rule below comes from a failed attempt:

- Use `ssh -4`. `mini4p.local` also resolves to an IPv6 address that does
  not connect.
- The terminal pane in the Claude desktop app cannot take a hidden password.
  `ssh` and `ssh-copy-id` hang there, and typed text shows in clear. Run
  password steps in the macOS Terminal app.
- Each SSH session has its own keychain lock. An unlock in one session does
  not carry to the next, and codesign fails with `errSecInternalComponent`.
  The unlock and the archive must run in one session, as `mini-archive.sh` does.
- The mini cannot export. The API key has no cloud-signing permission
  ("Cloud signing permission error"), and the mini has no distribution
  certificate.
- An ad hoc archive (`CODE_SIGN_IDENTITY=-`) fails: the Game Center
  entitlement requires a provisioning profile.

Leaderboards (1.3.0, 2026-11-17). EST's two leaderboards were never live
before 1.3.0: they had no localization, and Apple refuses a leaderboard with
none ("Leaderboards must have at least one localization"). `setup` now
creates an en-US localization named after `referenceName`, also for a board
that exists already. A new leaderboard goes live only inside a review
submission, and the version page's Game Center section does not list it: open
Game Center, open each leaderboard, and use Add for Review on the draft
submission. Then add the version with `asc review items-add` and submit the
submission (the commands below). An outdated Paid Applications Agreement
blocks Add for Review with an "Agreement Update" dialog; MZ accepts it under
Business.

An in-app purchase is a separate review item with its own readiness rules.
`est.support` stays MISSING_METADATA until all three exist:

- a version-scoped localization, `asc iap versions localizations create`. The
  description is capped at 45 characters.
- availability, `asc iap pricing availability set`. Read the app's own
  territory list from `asc pricing availability territory-availabilities` and
  reuse it, so the purchase matches the app instead of drifting.
- a review screenshot, `asc iap review-screenshots create`. Use this command,
  not `asc iap versions images`. That one manages the promotional image, which
  demands its own dimensions and fails every device screenshot with
  IMAGE_INCORRECT_DIMENSIONS. The review screenshot endpoint accepts a plain
  1320x2868 capture. The 640x920 size in Apple's help text is a red herring
  for this endpoint.

Add the in-app purchase to the review submission before submitting. `asc
review submit` attaches only the build, and a submitted review submission
refuses new items with "reviewSubmission state does not allow adding more
items". Build the submission by hand when a version ships an in-app purchase:

```
asc review submissions-create --app APP_ID --platform IOS
asc review items-add --submission SUB --item-type appStoreVersions --item-id VERSION_ID
asc review items-add --submission SUB --item-type inAppPurchaseVersions --item-id IAP_VERSION_ID
asc review submissions-submit --id SUB --confirm
```

To recover from a submission that is missing an item, cancel it with
`asc review submissions-update --id SUB --canceled=true --confirm`. The version
then reads DEVELOPER_REJECTED, which means editable again, not rejected by
Apple. Rebuild the submission with every item and submit again.

Two steps need the App Store Connect web UI. The `asc` web session fails at
Apple's session-info step with status 401, and the public API rejects the
availability bootstrap:

- Creating the app record.
- Pricing and Availability. EST is free in every territory except China
  mainland. China requires a government ISBN for a game that carries an in-app
  purchase, and EST carries the support purchase.

## ALIBI

The fourth app, a murder-mystery placement puzzle. `ALIBI/` mirrors
`DIG/`. Build with `-scheme ALIBI`; `ALIBITests` is its unit target. The spec
and progress log is `docs/alibi.md`.

- `AlibiRules` is the one judge of a placement (conflicts, the murder rule,
  the verdict). `AlibiSolver` is the one source for hints, difficulty
  tiers and generator checks. Do not restate a rule or a clue in a view;
  clue text comes from `Clue.text`.
- Cell sets are `UInt64` masks, so a board is at most 8 by 8.
- A case is a seed: `Seed.level(pack: pack.storeID, index:)`. Changing a
  theme, the clue list, the generator or a pack's spec changes every case
  players have seen: bump `AlibiPack.generatorVersion` instead, which renames
  every pack id and the daily salt.
- The generator must never draw from a `Set` or `Dictionary` in iteration
  order: Swift seeds hashing per process, so the same seed made a different
  case on every launch (caught by `testALevelIsASeed`). Iterate
  `Furniture.allCases` or sort first.
- 8 by 8 generation can take a second. Build a case off the main actor, as
  `AlibiGameView` does.
- The pixel board (`AlibiPixelBoardView`) draws art baked into
  `ALIBI/Resources/Pixel` by `swift scripts/alibi-bake-pixel.swift` from
  the Nano Banana 3 sheets in `studio/alibi/sheets` (see `.claude/skills/alibi-pixel-art/SKILL.md`
  and `scripts/alibi-art-nb3.py`). Rebake after a sheet changes.
  The atlas cell order is the sheet order; the studio page draws the same
  board, so a layout change goes in both (issue #20). Room labels avoid
  furniture only: a label that avoided the solution would leak it. The
  plain plan is only a fallback for missing art; there is no toggle (MZ,
  2026-12-07).
  The bake (`128 px` across all themes) applies the art rules: one shared saturation-weighted 192-colour palette, crisp 1-px `#1E1822` outline on light/mid foreground edges, furniture inside its cell, big-headed chibi people (`~80%` cell height, horizontal 45-degree victim), and a locked Plan-Oblique Top-Down Orthographic camera (square grid, parallel lines, head-on front faces, zero converging lines or 3/4 rotation). Floors stay muted (`0.42`–`0.50` saturation on warm skins, `0.78` on Neon, `0.76` contrast) while a case is in play. Windows spawn and draw only on the north back wall (`r == 0`).
  `AlibiScene` is what the board draws (floor, figures, crosses, marks); a
  case builds it from `AlibiGame`, the title screen from a floor generated
  from the UTC day (never a playable case, so it spoils nothing).
  Room names sit at a room corner, a little off the floor: top left first,
  then top right, bottom left, bottom right, the first that touches no
  other name. People show as sprites everywhere (`PersonGlyph`); the letter
  token is only for the plain plan. A placed person leaves a shadow at 20
  percent in their roster slot. Two rule sets show apart
  (`Conflict.Kind.isHouseRule`): a shared row or column gives both people
  a brass ground ring and marks the line with a dashed brass edge; a
  broken clue or murder rule gives a red ring and turns the clue red in
  the case file. Blocking furniture refuses a person
  (`AlibiGame.refusal`): nobody lands and they stay in hand. ALIBI installs `GameLook.alibi`
  (brick, ivy, brass, parchment, softened modern-indie cards and `.rounded` type, tuned to `#1E1822` ink).
  Doors are decoration chosen from the plan alone (`AlibiPixelBoardView.doors(in:)`,
  studio `doorsOf`): one per pair of north-south touching rooms, in a north wall face
  (vertical walls remain unbroken; no vertical door gaps). No rule
  or clue reads them; do not add one without a generator version bump.
  Blocking furniture fills its cell with ink hatching (not on the title
  picture) and stands two units taller; a seat or a rug lies flat on bare
  floor (app and studio). MZ, 2026-12-08: the old square contact shadow
  did not read as "not here". VoiceOver reads the pixel board
  cell by cell through `AlibiAccessibleCell`, with the same words as the
  plain plan (`AlibiGame.accessibilityLabel(cell:)`).
  A grid (a dark and a light line, 1.5 art pixels each, between cells) sits on the floor,
  under walls and sprites, in cases, the tutorial, the explainer and the
  title house (MZ, 2026-12-08: the title reads as the same square board). Settings turns it off (`alibiGrid`).
  Settings also switches `alibiHelpLevel` (`guided`, `standard`, `strict`): Guided shades blocking furniture and occupied rows/columns while holding a person, Standard checks rows/columns and clues live, and Strict holds broken-clue warnings until everyone stands (no star penalty).
  When the last person stands and no rule breaks, the case is solved:
  there is no accusation step. The map dims everything but the victim's
  room, the killer gets the red ring, and the result replaces the roster
  under the map, so the solved map stays in view.
  The result never scrolls (MZ, 2026-12-08): verdict, then time and
  stars on one line, then Back and Next case side by side. Confetti is a
  burst of about 3 s over the map, gone before anyone reaches a button.
  The solved moment is one view, `AlibiCaseClosedStamp`, drawn by
  `AlibiMap` in a case and in the tutorial: a red pixel stamp that lands
  on the map with a success haptic. From the moment everyone stands, the
  map lights the victim's room. The result waits 1.6 s so the
  stamp is seen first; the tutorial adds confetti and a line pointing to
  Play.
- ALIBI's shell mirrors DIG: `AlibiTutorialView` opens on the first
  launch and from How to play. Every concept is a numbered rule with its
  own picture on the plan (MZ, 2026-12-09): the case and its suspects,
  one per row and column, furniture, clues about places and clues about
  people (each cycling through every clue kind, built from the demo
  case), the rules together, the murder with the stamp, the marks
  (brass ring, red ring, crosses), then the help level the player picks
  (onboarding sets `alibiHelpLevel`), then a 4 by 4 practice case the
  learner closes. `AlibiExplainerView` steps through the solver's own
  deductions; `AlibiPlayStyleView`, `AlibiSettingsView`,
  `AlibiLeaderboardView`. The game screen and the tutorial share
  `AlibiCaseParts.swift` (map, roster, case file, status line).
  A case opens with the first person in hand (`selected = 0`), matching
  the open case file, so the first tap on the map places them.
  The case file shows one person's clues (`AlibiGame.reading`); the roster
  is its tab strip. A second tap on a person never removes them: removing
  is Back to roster or a long press.
  Tutorial cases are `AlibiLevel.practice(n, size:)`, never recorded.
- Home follows EST's (MZ, 2026-12-08): everything fits one screen, the
  secondary screens are icons in the top bar (a NavigationStack for its
  toolbar, which also keeps the title clear of the camera), and one panel
  asks one thing at a time: Play (today's case, Houses), then the
  theme's houses with Back and Change theme.
- Themes: a pack is a theme and a size (`AlibiPack(theme:size:)`). The
  houses page shows the chosen theme (`alibiTheme`) and its three houses, small,
  medium and large; Change opens every theme, the country house first
  (Cottage, Manor, Grand Hotel, the only ranked packs, ids unchanged).
  The others: neon, space station, liner, masquerade, frontier, desert
  dig, haunted castle, ski chalet, each house named in `AlibiSkin.houses`.
  A themed pack has its own 30 cases with its own `AlibiTheme` (room
  choice and furniture mix), drawn and told in its `AlibiSkin`; the daily
  walks through every theme, one a day (`AlibiLevel.dailySkin`), free in
  all of them, so a player meets the themes they have not bought. The
  country house and the ski chalet are free (`AlibiSkin.isFree`, listed
  first); every other theme and its app icon opens with the support
  purchase (`AlibiSkin.isOpen(supporter:)`, MZ, 2026-12-09, before 1.0
  shipped, so nothing free became paid). The picker draws each theme's
  house (`AlibiScene.skin` draws a scene in a theme other than the
  current one). A locked theme opens a preview with the purchase, and
  buying switches to it; a locked icon opens `SupportView`. The title
  falls back to the country house without overwriting the stored choice.
  Home: the house is up to 266 points wide and shrinks first on a short
  screen; Today's case shows the victim sprite.
  Screenshot runs open every theme. The shell's support screen lists a
  game's own perks and what stays free (`GameIdentity.supportPerks`,
  `supportNote`). Theme
  rooms carry country-house names so each keeps its art slots
  (`Floor.artRoomNames`); the skin renames rooms, people (by initial, so
  the sprite and token letter stay) and furniture nouns, and blocking is
  unchanged. `AlibiSkin.current` is the skin of the case on screen: the
  game view sets it before the case draws, the title sets it back.
  Each skin has sheets in `studio/alibi/sheets/<id>`, baked with
  `swift scripts/alibi-bake-pixel.swift <id>` to `alibi-<id>-*` at 128 art
  pixels and 192 saturation-weighted colours (with `repeatCrop` bounded to
  64..124 px so quiet floors keep variation): at lower palette budgets,
  minority hues (like Neon's green Hydro garden) collapse to gray. Floors and walls are drawn with the skin's mockup
  (`studio/alibi/mockups`) attached as the style reference, and furniture
  and people chain the mockup plus `floors-hd.png` and `walls-hd.png`.
  `AlibiSkin.chrome` holds the colours drawn in code (trim, doors, glass,
  plaques, shadows, floor reflections, and how quiet floors go in play). Sprite slots keep their roles,
  with two rules: the victim (slot 14) and floor outline (slot 15) lie flat horizontally left-to-right
  on the floor plane in the same 45-degree head-on orthographic view as the furniture; and never put the words
  `cook`, `chef`, `hat`, or `moustache` in `people` prompts (even negative
  mentions trigger the cartoon chef sprite). Names
  follow each sprite's gender (`AlibiSkin.genders`). Fix one sprite with
  `scripts/alibi-art-nb3.py --edit`, then rebake.
  `GameLook.alibi` sets `hasThemes: false`, so Settings hides the theme
  picker and the supporter screens do not offer Dusk.
- Leaderboards `alibi.cottage.time`, `alibi.manor.time`,
  `alibi.hotel.time`: the sum of the best unhinted time over all 30 cases
  of a pack (`AlibiProgress.clean`), centiseconds, ascending, floor 6000.
  Submitted only when every case has an unhinted solve. The daily is
  never ranked.
- Telemetry keys are `AlibiEvent`; the Worker whitelists them under
  `alibi`. Adding a key means editing both.
- Telemetry (every game): the week's record is resent 5 s after any count
  (`TelemetryCoordinator.scheduleFlush`) and when the app goes to the
  background; the cohort is fixed at the week's first send. Every game
  counts `games_started`, `games_completed`, `daily_started`,
  `daily_completed`; ALIBI adds `theme_<skin id>_started` and
  `house_<size>_started`. Read it with `node telemetry/report.mjs`. The
  house rule is the factory's `standards/telemetry.md` §5.
- The icon is drawn from the baked tiles:
  `swift scripts/generate-alibi-icon.swift ALIBI/Resources/Assets.xcassets/AppIcon.appiconset/Icon-1024.png`.
  Rerun it after a rebake. The alternate icons (Settings > App icon) are
  the same scene in a themed house: `swift scripts/generate-alibi-icon.swift
  alibi-<skin> ALIBI/Resources/Assets.xcassets/AppIcon<Skin>.appiconset/Icon-1024.png`,
  then a 180 px copy into `IconPreview<Skin>.imageset` (`sips -Z 180`). The list
  lives in `ALIBI/Models/AlibiAppIcon.swift` and in project.yml's
  `ASSETCATALOG_COMPILER_ALTERNATE_APPICON_NAMES`; change both together.
- A local type check without Xcode: emit `GridKit` and `GameShell` modules
  with `xcrun swiftc -emit-module` against the iphonesimulator SDK, then
  `swiftc -typecheck -I <dir>` the `ALIBI` sources.

## Studios

Live pages, served from the repo root (`python3 -m http.server 8765`),
starting at `studio/`. `studio/nav.js` holds the one page list and draws
the bar on every page; a new page loads it and gets a line there.

- `studio/appstore/`: every app's App Store panels, drawn by
  `appstore/panel.mjs`, the same module `render-product-page.mjs` uses, so
  the page shows what the export writes. It also shows the store search
  result and the name, subtitle and keyword limits. Panel colours are
  palette names from `appstore/<app>/palette.json`, which
  `node appstore/palette.mjs` writes from the Swift source; rerun it after
  a colour changes in `Appearance.swift` or `GameLook.alibi` (CI checks). Edits stay in the
  browser until "Copy product-page.json" is pasted into the repo.
- `studio/alibi/`: the pixel board. `studio/alibi/icon.html`: icon concepts
  drawn from the baked tiles. Use this icon copies the pick and its link;
  the chosen concept then goes into `scripts/generate-alibi-icon.swift`.

Releases follow the factory store standard §11: one rerunnable command,
`./scripts/release.sh <app>` (add `--submit` for the review submission).
It runs setup, availability (every territory but China mainland), the
support purchase, the build (`scripts/upload-build.sh`: archive, export with
a manual "<app> App Store" profile, because Xcode here has no account and
the API key cannot cloud-sign), the listing and panels, review details,
App Privacy from `appstore/<app>/privacy.json`, and `asc validate`. Render
panels first with `appstore/render.sh <app>` (Playwright on the mini). The
review contact (`EST_REVIEW_EMAIL`, `EST_REVIEW_PHONE`) lives in
`~/.cartogram-secrets`. App Privacy needs `asc web auth login` once per Mac.
The internal TestFlight group "Team" gets every build.

## Not built yet

- ALIBI 1.0.0 went to App Review on 2026-12-08 with manual release.
  Apple held it under guideline 2.1, Information Needed (2026-12-09): a
  screen recording on a physical device from launch through a solved case
  and the purchase screen, plus written answers. The answers are
  `appstore/alibi/review-notes.txt`. Read Resolution Center text with
  `asc web review show --app APP_ID` (web session); reply with
  `asc web review reply`. The version now uses build 34. App Privacy lives in `appstore/<app>/privacy.json`
  (pulled from EST's published answers; every game sends the same telemetry).
