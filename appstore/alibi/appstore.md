# ALIBI App Store listing

Draft. Edit here, then run `node appstore/metadata.mjs --app alibi`. Human-facing
copy goes through the humanizer skill before it ships. The store name waits
on MZ's name and trademark check (docs/alibi.md, section 12).

Search plan. The App Store indexes the name, the subtitle and the keyword
field, not the description. A word counts once across the three, so the
keyword field never repeats a word from the name or subtitle. "murdoku" sits
in the keyword field, where it ranks without being in the visible title.
"Murder sudoku" in the name catches the generic search. The visible copy
(promotional text and description) never names Murdoku (MZ, 2026-12-08);
the name stays only in the keyword field and the studio's search preview. MURDOKU is a filed trademark
(UK00004336152, priority from a Canadian filing, class 9 and 28 cover
games), so it stays out of the name and the subtitle. App Review can reject
a trademark in metadata under guideline 2.3.7. If it does, remove
"murdoku" from the keyword field first.

## Platform: iOS (com.centaur-labs.alibi)

### name

ALIBI - Murder Sudoku Puzzle

### subtitle

Daily whodunit logic grid

### promotional_text

A murder sudoku, free on your phone. Read the alibis and put every suspect on the floor plan. Get it right and the killer has nowhere to hide.

### description

Someone in the house was murdered, and everyone else says where they were. Put each person on the floor plan so that every clue is true: one person per row, one per column, and nobody standing on the furniture. When the last person is in place, the victim's room holds exactly one other person, and the case closes on your killer. ALIBI is free.

HOW IT PLAYS

ALIBI is a murder sudoku, a grid deduction puzzle with a body in it. The clues read like a detective's notes: "Finn was next to a bookcase." "Cleo was not in the pantry." Each clue rules out cells. Cross them off and the house fills in.

EVERY CASE HAS ONE ANSWER

Your phone builds every case, and a solver checks it before you see it. If logic alone cannot place everyone in exactly one way, the case is thrown away and built again. You never have to guess.

A HINT THAT EXPLAINS ITSELF

The hint is the solver's next step, in words. It tells you the reason first, then the cell. Two people in one row or column get a brass ring and a dashed line. A broken clue gets a red ring.

THREE HOUSES AND A DAILY CASE

A Cottage, a Manor and a Grand Hotel, thirty cases each, from 5 by 5 up to 8 by 8. Everyone gets the same new case each day, in a different themed house every day, and your streak counts the days in a row. Pack times go to Game Center.

PIXEL HOUSES

Every house is drawn in pixel art from its own floor plan, down to the wallpaper, the rugs and the suspects. Tired of country houses? Themed houses take the same kind of case to a neon tower block, a space station, a 1920s ocean liner and more, each with its own cases, rooms and people. The ski chalet is free too; the other themes come with Support ALIBI.

NEW TO MURDER SUDOKU?

An illustrated tour shows every rule on the board, lets you pick how much the board helps, and ends with a small case you solve yourself. The idea screen walks through a case one deduction at a time, so you can see how the solver thinks.

ALIBI has no ads and no subscription. The country house, the ski chalet, the leaderboards and the daily case are free for everyone. Support ALIBI is one optional purchase, paid once. It opens every other theme and its app icon, adds a supporter mark and helps pay for maintenance.

ALIBI is open source. Every case, character, clue and picture in it is its own.

Made for iPhone and iPad by Michell Zappa at Centaur Labs.

### keywords

murdoku,mystery,detective,deduction,crime,killer,suspect,clue,whodunnit,sleuth,brain,riddle,pixel

### release_notes

First release. Three houses of thirty cases, a daily case, hints from the solver, an illustrated tour and an explainer.

### support_url

https://github.com/michellzappa/games/issues

### marketing_url

https://centaur-labs.io/games

### privacy_url

https://github.com/michellzappa/games/blob/main/PRIVACY.md

### copyright

2026 Michell Zappa

### primary_category

GAMES

### secondary_category

GAMES_PUZZLE
