XP Source Tracker 0.3.1

A lightweight World of Warcraft addon that tracks character XP by source.

Install:
1. Extract the XPSourceTracker folder into Interface/AddOns.
2. Enable XP Source Tracker at the character selection screen.
3. Type /xpst or /xptrack to open the window.

Features:
- Lifetime XP totals by source and per-level breakdown.
- World kills, dungeon kills, quests, exploration, and other/unidentified XP.
- Rested XP pool meter showing current amount against the estimated cap, including the Well Rested talent when detectable.
- Estimate of time remaining to fill the rested pool, assuming the character logs out in an inn or capital city; includes Well Rested accumulation bonus when detectable.
- Adds rested pool and time-to-full information to the base XP bar tooltip, replacing the redundant rested explanatory line when recognized.
- Rested bonus earned tracked separately from source totals.
- Quest IDs retained in SavedVariables for future quest classification.

Notes:
- Rested XP accrues while logged out. The estimate assumes the faster inn/capital-city rate (5% of a level every 8 hours); logging out elsewhere is slower.
- The rested pool is read from GetXPExhaustion. Its decrease is used to estimate the rested bonus consumed by kills, rather than relying only on the combat chat message format.
- The Well Rested talent is detected by scanning the classic talent API for the talent name; each rank is treated as +4% accumulation and +4% cap, matching the 2/5 tooltip (+8%).
- Rested XP bonus is already included in kill XP totals, so the separate rested figure must not be added to the source totals again.
- XP gained before installing the addon is not reconstructed.
- This is an early build; verify the figures in-game, especially after kills that consume rested XP and around level-ups.

Slash commands:
/xpst
/xptrack

## Development

The addon itself lives in the `XPSourceTracker/` folder of this repo (the folder name must match the `.toc`). Rather than copying it into the game, link it into AddOns with a directory junction from an elevated or normal Command Prompt, for the WoW Forever client:

    mklink /J "F:\Games\Blizzard\World of Warcraft\_forever_\Interface\AddOns\XPSourceTracker" "C:\Users\Llew\OneDrive\Documents\repos\XPST\XPSourceTracker"

Edits in the repo then show up in-game after a `/reload`. Release zips go in `dist/`, which is ignored by git.

## Changelog

### 0.3.1
- Fixed a memory leak where the window recreated its widgets on every refresh.
- XP from the gain that causes a level-up is now credited to the level it was earned in.

### 0.3.0
- Initial tracked version.
