# XP Ledger changelog

## 0.5.0
- First public release, renamed from XP Source Tracker to XP Ledger.
- Open the window with `/xpl` (or `/xpledger`).
- `/xpl quests` lists your turned-in quests and whether each counted as a dungeon quest.
- `/xpl debug` prints a diagnostic line after each XP gain.
- The window's close button works, and Escape closes the window.
- Saved data carries over from XP Source Tracker. Before your first login with XP Ledger, copy `WTF\Account\<account>\SavedVariables\XPSourceTracker.lua` to `XPLedger.lua` in the same folder.

## 0.4.x
- Rested bonus is its own source and is never counted in world or dungeon kills.
- Dungeon quests are tracked separately from ordinary quests, using a built-in list of about 400 WoW Forever dungeon quests from ForeverDB.
- The window title shows the addon version.

## 0.3.x
- Lifetime and per-level XP breakdown by source.
- Fixed a memory leak in the window.
- XP from the gain that causes a level-up counts towards the level it was earned in.
