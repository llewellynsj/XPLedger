XP Source Tracker 0.4.0

A lightweight World of Warcraft addon that tracks character XP by source.

Install:
1. Extract the XPSourceTracker folder into Interface/AddOns.
2. Enable XP Source Tracker at the character selection screen.
3. Type /xpst or /xptrack to open the window.

Features:
- Lifetime XP totals by source and per-level breakdown.
- World kills, dungeon kills, rested bonus, quests, dungeon quests, exploration, and other/unidentified XP.
- Dungeon quests are told apart from ordinary quests by the quest's Dungeon tag, its quest-log header being a dungeon name, the quest lists of the DungeonJournal addon when it is loaded, or a manual list in DungeonQuests.lua.
- Window title shows the addon version.
- Rested XP pool meter showing current amount against the estimated cap, including the Well Rested talent when detectable.
- Estimate of time remaining to fill the rested pool, assuming the character logs out in an inn or capital city; includes Well Rested accumulation bonus when detectable.
- Adds rested pool and time-to-full information to the base XP bar tooltip, replacing the redundant rested explanatory line when recognized.
- Rested bonus is its own source and is not counted in world kills, dungeon kills or other.
- Turned-in quests are kept in SavedVariables with their title, quest-log header and tag, so the classification can be reviewed.

Notes:
- Rested XP accrues while logged out. The estimate assumes the faster inn/capital-city rate (5% of a level every 8 hours); logging out elsewhere is slower.
- The rested pool is read from GetXPExhaustion. Its decrease is used to estimate the rested bonus consumed by kills, rather than relying only on the combat chat message format.
- The Well Rested talent is detected by scanning the classic talent API for the talent name; each rank is treated as +4% accumulation and +4% cap, matching the 2/5 tooltip (+8%).
- On WoW Forever the kill message gives base XP only; the rested bonus is the extra XP-bar gain, sized from the rested pool decrease and booked as "Rested bonus". If a client's kill message already includes the bonus, it is moved out of the kill source instead.
- Quest details are read from the quest log while the quest is in it, because the turn-in event fires after it has left the log.
- XP gained before installing the addon is not reconstructed.
- This is an early build; verify the figures in-game, especially after kills that consume rested XP and around level-ups.

Slash commands:
/xpst or /xptrack - open or close the window
/xpst quests - list recorded turned-in quests in chat (ID, title, XP, quest-log header, tag, and whether it counted as a dungeon quest)

## Development

The addon itself lives in the `XPSourceTracker/` folder of this repo (the folder name must match the `.toc`). Rather than copying it into the game, link it into AddOns with a directory junction from an elevated or normal Command Prompt, for the WoW Forever client:

    mklink /J "F:\Games\Blizzard\World of Warcraft\_forever_\Interface\AddOns\XPSourceTracker" "C:\Users\Llew\OneDrive\Documents\repos\XPST\XPSourceTracker"

Edits in the repo then show up in-game after a `/reload`. Release zips go in `dist/`, which is ignored by git.

## Changelog

### 0.4.0
- Window title shows the addon version.
- Rested bonus is its own source and is no longer counted in kills or other/unidentified. A one-time migration moves past rested bonus out of other/unidentified.
- Dungeon quests are tracked as their own source, detected from the quest tag, a dungeon quest-log header, the DungeonJournal addon's quest lists, or a manual ID list.
- New `/xpst quests` command.

### 0.3.1
- Fixed a memory leak where the window recreated its widgets on every refresh.
- XP from the gain that causes a level-up is now credited to the level it was earned in.

### 0.3.0
- Initial tracked version.
