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

Daily Whodunit Logic Grid

### promotional_text

Place every suspect on the floor plan using pure logic. One daily case for everyone, 180 free cases, zero guessing, no ads.

### description

Someone in the house was murdered, and every suspect has an alibi. Put each person on the floor plan so every clue holds: one person per row, one per column, and nobody standing on blocking furniture. When the last person is in place, the victim's room holds one other person: your killer.

PURE LOGIC, ZERO GUESSING

Every case is built on your device and verified by a solver before you see it. If logic alone cannot place everyone in exactly one way, the case is discarded and rebuilt. You never have to guess.

HINTS THAT EXPLAIN WHY

Stuck on a deduction? The hint gives you the solver's next step in plain words: the reason first, then the cell. Conflicts show clearly too: two people sharing a row or column get a brass ring, while a broken clue turns red.

ONE DAILY CASE FOR EVERYONE

Every day brings one shared 6 by 6 case in a rotating themed world, with a streak tracking your consecutive days. Play offline whenever you want.

NINE ILLUSTRATED WORLDS

Start with 90 cases across the Country House (Cottage, Manor, Grand Hotel, from 5 by 5 up to 8 by 8) and 90 more in the Ski Chalet, all free. Support ALIBI unlocks seven more worlds, each with 90 cases, its own rooms, suspects and app icon: Neon Megablock, Space Station, 1920s Ocean Liner, Masquerade, Frontier Town, Desert Dig and Haunted Castle.

LEARN IN TWO MINUTES

An illustrated tour walks through every rule on the board, lets you choose your help level (Guided, Standard or Strict), and ends with a small case you solve yourself. The Idea screen steps through a live case one deduction at a time so you can see how the solver thinks.

NO ADS, NO SUBSCRIPTION

The Country House, the Ski Chalet, the daily case and Game Center leaderboards are free for everyone. Support ALIBI is one optional purchase, paid once, that unlocks the remaining worlds and app icons.

ALIBI is open source. Every case, character, clue and illustration is original. Made for iPhone by Michell Zappa at Centaur Labs.

### keywords

murdoku,murdle,deduction,elimination,cozy,mystery,whodunnit,sleuth,detective,suspect,riddle,offline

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
