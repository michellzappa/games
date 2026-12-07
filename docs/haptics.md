# Haptics in the games

The games follow the factory standard
([standards/haptics.md](https://github.com/michellzappa/factory/blob/main/standards/haptics.md)).
Every haptic plays by its house name through
`Packages/GameShell/Sources/GameShell/GameHaptics.swift`, the only file that
calls a platform haptic API. CI runs `node vendor/factory/haptics.mjs
--check`. The system Haptics setting is the only switch: the games have no
haptics setting of their own. Buttons that open a screen play nothing.

| Haptic | Feel (iOS) | EST | SEEP | DIG | ALIBI |
|---|---|---|---|---|---|
| `tick` | selection | | | | pick a person up, put them down, open a case file from the roster |
| `on` | soft impact 0.8 | select a card | | flag on | place a person, cross a cell, undo of a removal |
| `off` | solid impact 0.4 | deselect a card | | flag off | Back to roster, hold to clear, clear a cross, restart, undo of a placement |
| `tap` | light impact | hint shown, a player buzzes in (party) | each flood move | each dig | hint (each step) |
| `success` | success | a set found, the deck cleared | | | the right killer named (the stamp lands) |
| `warning` | warning | | | | a placement breaks a rule |
| `error` | error | a wrong set | | | a wrong accusation |

`hold` is in the vocabulary for a long press that takes hold in a game's
own handling; no game uses it yet. A new moment takes a name from this
table. A new name is a change to the factory standard first.
