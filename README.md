# XP Ledger

A lightweight World of Warcraft addon for **WoW Forever** that shows where your character's XP comes from.

## Features

- Lifetime XP totals by source, plus a breakdown for each level:
  world kills, dungeon kills, rested bonus, quests, dungeon quests, exploration, and other/unidentified XP.
- **Rested bonus** is its own source. It is never counted in world or dungeon kills.
- **Dungeon quests** are told apart from ordinary quests. A quest counts as a dungeon quest when:
  - it is in the addon's built-in list of about 400 dungeon quests (every quest that sits under a 5-player dungeon's name in the quest log, generated from ForeverDB), or
  - it sat under a dungeon's name in your quest log, or
  - it carries the Dungeon quest tag, or
  - the DungeonJournal addon is loaded and lists it (optional; not required).
- Quests recorded earlier are reclassified at login whenever the rules or the list change.
- A rested XP meter showing your current rested pool against its cap, with an estimate of the time until it is full. The Well Rested talent is included when it can be detected.
- Rested pool and time-to-full details added to the XP bar tooltip.

## Install

1. Download the latest release from CurseForge or from this repository's Releases page.
2. Extract the `XPLedger` folder into `World of Warcraft\_forever_\Interface\AddOns`.
3. Enable XP Ledger at the character selection screen.
4. Type `/xpl` in game.

## Slash commands

| Command | What it does |
| --- | --- |
| `/xpl` or `/xpledger` | Open or close the window |
| `/xpl quests` | List recorded turned-in quests in chat: ID, title, XP, quest-log header, tag, and whether each counted as a dungeon quest (and why) |
| `/xpl debug` | Toggle a diagnostic line in chat after each XP gain: chat-reported XP, XP bar gain, rested pool before and after, rested bonus booked, and the split by source |

## How it works

- XP gains are taken from the XP bar (`PLAYER_XP_UPDATE`) and attributed using the combat, quest and exploration messages that arrive alongside them. Anything left unexplained is booked as other/unidentified.
- The rested bonus is sized from how much the rested pool (`GetXPExhaustion`) drops. If the kill message already included the bonus, it is moved out of the kill source.
- The time-to-full estimate assumes you log out in an inn or capital city (5% of a level every 8 hours). Logging out elsewhere is slower.
- Quest details are read from the quest log while the quest is still in it, because the turn-in event fires after it has left.
- XP gained before installing the addon is not reconstructed.

## Development

The addon lives in the `XPLedger/` folder of this repository (the folder name must match the `.toc`). To work on it, link that folder into your AddOns folder with a directory junction, then use `/reload` in game after each change:

    mklink /J "<WoW>\_forever_\Interface\AddOns\XPLedger" "<repo>\XPLedger"

An unpackaged checkout shows "dev" as its version in the window title.

`XPLedger/DungeonQuestData.lua` is generated from [ForeverDB](https://github.com/foreverfraddons/forever-db) by `tools/gen_foreverdb_dungeon_quests.js` (Node.js). Download `forever.zip` from ForeverDB's releases, extract it outside this repository, then run:

    node tools/gen_foreverdb_dungeon_quests.js <extracted ForeverDB folder> XPLedger/DungeonQuestData.lua

ForeverDB is only used at build time; the addon does not need it installed.

## Releases

Releases are built by the [BigWigsMods packager](https://github.com/BigWigsMods/packager) in GitHub Actions (`.github/workflows/release.yml`, `.pkgmeta`). To release:

1. Add the new version to the changelog below.
2. Create and push an annotated tag:

       git tag -a v0.5.0 -m "v0.5.0"
       git push origin v0.5.0

The packager writes the tag into the `.toc` version, builds the zip, creates a GitHub release and uploads it to CurseForge. CurseForge uploads need the repository secret `CF_API_KEY` (a CurseForge API token) and the project ID in the `.toc` (`## X-Curse-Project-ID`).

## Licence and credits

XP Ledger is free software, licensed under the GNU General Public License v3.0 (see [LICENSE](LICENSE)).

The built-in dungeon quest list (`XPLedger/DungeonQuestData.lua`) is generated from **[ForeverDB](https://github.com/foreverfraddons/forever-db)** by Fatedfr and contributors, distributed under GPL-3.0. ForeverDB's quest data comes from:

- **[QuestieDB](https://github.com/Questie/QuestieDB)** (WoW Forever data and corrections) by the Questie team, GPL-3.0
- **[VMaNGOS](https://github.com/vmangos/core)** world database, GPL-2.0-or-later
- **[cMaNGOS classic-db](https://github.com/cmangos/classic-db)**, GPL-3.0
- **[pfQuest](https://github.com/shagu/pfQuest)** database by Shagu, MIT
- **[AllTheThings](https://github.com/ATTWoWAddon/AllTheThings)**, MIT
- in-game recordings by WoW Forever players

See ForeverDB's LICENSE-DATA.txt for the full list of its sources and their licences. When the optional [DungeonJournal](https://www.curseforge.com/wow/addons/dungeonjournal) addon is installed, XP Ledger also reads its quest lists while the game is running; none of its data is included here.

World of Warcraft and related names are trademarks of Blizzard Entertainment. This addon is not affiliated with Blizzard Entertainment.

## Changelog

### 0.5.0
- Renamed from XP Source Tracker to XP Ledger. The addon folder is now `XPLedger`.
- New slash commands: `/xpl` (or `/xpledger`), `/xpl quests` and `/xpl debug`. `/xpst` and `/xptrack` are gone.
- Saved data carries over from XP Source Tracker. Before the first login with XP Ledger, copy `WTF\Account\<account>\SavedVariables\XPSourceTracker.lua` to `XPLedger.lua` in the same folder; XP Ledger picks the data up from it.

### 0.4.1
- Version now comes from the release tag.
- New `/xpst debug` diagnostics for checking rested XP in game.
- The built-in dungeon quest list is now generated from ForeverDB and covers WoW Forever's own dungeons and quest IDs. Manual overrides are in `ns.DUNGEON_QUEST_OVERRIDES` in `DungeonQuests.lua`.
- Licensed under GPL-3.0.
- Packaging for CurseForge and GitHub releases.

### 0.4.0
- Window title shows the addon version.
- Rested bonus is its own source and is no longer counted in kills or other/unidentified. A one-time migration moves past rested bonus out of other/unidentified.
- Dungeon quests are tracked as their own source. Previously recorded quests are reclassified at login.
- New `/xpst quests` command.

### 0.3.1
- Fixed a memory leak where the window recreated its widgets on every refresh.
- XP from the gain that causes a level-up is now credited to the level it was earned in.

### 0.3.0
- Initial tracked version.
