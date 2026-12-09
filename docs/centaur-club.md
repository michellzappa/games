# Centaur Club

The commercial plan for the Centaur Labs games. MZ, 2026-12-09.

## The idea

Centaur Labs makes a roster of high-quality games, a few new ones each
year. Every game is ad-free. The only ads in a game are the other games:
puzzle players play more than one game, so each game sends players to the
rest. Revenue comes from two purchases:

- **One game:** a one-time purchase per game. It unlocks extras in that
  game, mostly themes.
- **Centaur Club:** one subscription that unlocks the extras in every
  game.

## Decisions

- Multiplayer stays free (2026-12-09). It runs peer to peer, so it costs
  nothing, and a friend who installs the app to join a match is how new
  players arrive.
- ALIBI (2026-12-09, PR 62): the support purchase `alibi.support` opens
  every themed house and the alternate app icons. The country house, its
  leaderboards and the daily stay free. This replaces the "ALIBI stays
  free" decision of 2026-12-07. ALIBI is the first game to try option 2
  below.
- New games use an existing game model with their own name, look and twist,
  the way EST adds the letter shuffle to a known card game. A game never
  copies another game's name, art, look or levels. App Store guidelines 4.1
  (copycats) and 4.3 (spam) also reject near-copies.

## Open decision: what a purchase unlocks

Settings and the README promise that support "unlocks no gameplay". Today
that holds: every game's supporter purchase (`est.support`,
`alibi.support`, `seep.support`, `dig.support`, all through
`SupportStore` in GameShell) unlocks the supporter mark, the Dusk theme
and the warm background in EST, SEEP and DIG. ALIBI breaks the
promise on purpose (see Decisions): its purchase opens the themed houses.

A subscription for cosmetics alone sells badly: people subscribe for
something that keeps coming. Two ways to go:

1. **Keep the promise.** Purchases unlock cosmetics only: themes, app
   icons, a supporter mark other players see. Club then needs a regular
   drop of new cosmetics across every game to be worth a subscription.
2. **Change the promise** to "everything you can play today stays free".
   New content can then sit behind a purchase: ALIBI's themed houses (each
   with its own 30 cases, now behind `alibi.support`), an archive of past
   dailies, early access to new games. Nothing that is free now becomes
   paid.

ALIBI takes option 2. Not decided for the other games. The answer sets
what each single-game purchase and Club contain, and the copy in
Settings and the README.

## How Club works across apps

On iOS a subscription belongs to one app. To unlock every game:

- **Without a server (preferred):** every game sells the same Club
  subscription. A verified StoreKit 2 transaction writes the entitlement
  to a keychain access group that all the team's apps share. iCloud
  Keychain carries it to the player's other devices. Each game checks
  expiry and refunds against StoreKit on launch and drops the unlock when
  the subscription ends.
- **With a server:** Sign in with Apple plus a Worker that checks purchases
  with the App Store Server API. Works on any device, but every game needs
  a sign-in.

Every game also sells Club itself, so a game never unlocks content that it
does not also sell (guideline 3.1.1).

## Roadmap

1. **Cross-promotion (built 2026-12-09).** Every result screen except
   ALIBI's shows one other game under its buttons (`MoreGamesButton`),
   next to Settings > More games. Telemetry counts how often the button
   shows and which game a player opens from which game. Read it with
   `node telemetry/report.mjs`, and compare the opens with each game's
   installs in App Store Connect. This tests the theory before anything is
   sold.
2. **Grow the roster.** SEEP and DIG are built and have no App Store record
   yet. Releasing them doubles the live roster with no new game work.
   `docs/game-factory.md` lists the next ideas (THIRD, SIGNAL).
3. **Single-game purchase:** decide the open question above, then fill the
   purchase per game.
4. **Club:** when the roster is large enough that "every game" means
   something, and with a regular drop that makes a subscription worth
   paying for.
