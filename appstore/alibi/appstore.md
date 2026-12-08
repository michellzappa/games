# ALIBI App Store listing

Draft. Edit here, then run `node appstore/metadata.mjs --app alibi`. Human-facing
copy goes through the humanizer skill before it ships. The store name waits
on MZ's name and trademark check (docs/alibi.md, section 12).

Search plan. The App Store indexes the name, the subtitle and the keyword
field, not the description. A word counts once across the three, so the
keyword field never repeats a word from the name or subtitle. "murdoku" sits
in the keyword field, where it ranks without being in the visible title.
"Murder sudoku" in the name catches the generic search. The description
names Murdoku in plain words (the same kind of puzzle) and ends with a
not-affiliated line, as EST does for SET. MURDOKU is a filed trademark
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

A Murdoku-style murder puzzle, free on your phone. Read the alibis and put every suspect on the floor plan. Get it right and the killer has nowhere to hide.

### description

If you solve Murdoku puzzles on paper, ALIBI is that kind of case on your phone, and it is free. Someone in the house was murdered, and everyone else says where they were. Put each person on the floor plan so that every clue is true: one person per row, one per column, and nobody standing on the furniture. When the last person is in place, the victim's room holds exactly one other person, and the case closes on your killer.

HOW IT PLAYS

ALIBI is a murder sudoku, the same family of grid deduction puzzle as Murdoku. The clues read like a detective's notes: "Finn was next to a bookcase." "Cleo was not in the pantry." Each clue rules out cells. Cross them off and the house fills in.

EVERY CASE HAS ONE ANSWER

Your phone builds every case, and a solver checks it before you see it. If logic alone cannot place everyone in exactly one way, the case is thrown away and built again. You never have to guess.

A HINT THAT EXPLAINS ITSELF

The hint is the solver's next step, in words. It tells you the reason first, then the cell. Two people in one row or column get a brass ring and a dashed line. A broken clue gets a red ring.

THREE HOUSES AND A DAILY CASE

A Cottage, a Manor and a Grand Hotel, thirty cases each, from 5 by 5 up to 8 by 8. Everyone gets the same new case each day, and your streak counts the days in a row. Pack times go to Game Center.

PIXEL HOUSES

Every house is drawn in pixel art from its own floor plan, down to the wallpaper, the rugs and the suspects. Tired of country houses? Themed houses take the same kind of case to a neon tower block, a space station, a 1920s ocean liner and more, each with its own cases, rooms and people.

NEW TO MURDOKU-STYLE PUZZLES?

A five-step tour ends with a small case you solve yourself. The idea screen walks through a case one deduction at a time, so you can see how the solver thinks.

ALIBI has no ads and no subscription, and nothing in the game is locked. There is one optional support purchase. It pays for maintenance and gives you a supporter mark and early TestFlight builds when they are available.

ALIBI is open source. It plays the same kind of puzzle as the Murdoku books, but every case, character, clue and picture in ALIBI is its own. ALIBI is not affiliated with, sponsored by, or endorsed by Murdoku or its author.

Made for iPhone and iPad by Michell Zappa at Centaur Labs.

### keywords

murdoku,mystery,detective,deduction,crime,killer,suspect,clue,whodunnit,sleuth,brain,riddle,pixel

### release_notes

First release. Three houses of thirty cases, a daily case, hints from the solver, a five-step tour and an explainer.

### support_url

https://github.com/michellzappa/games/issues

### marketing_url

https://github.com/michellzappa/games

### privacy_url

https://github.com/michellzappa/games/blob/main/PRIVACY.md

### copyright

2026 Michell Zappa

### primary_category

GAMES

### secondary_category

GAMES_PUZZLE
