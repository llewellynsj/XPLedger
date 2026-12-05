// Generates XPSourceTracker/DungeonQuestData.lua from ForeverDB, the open WoW Forever
// database (https://github.com/foreverfraddons/forever-db, GPL-3.0).
//
// A quest counts as a dungeon quest when its zoneOrSort (the header it sits under in the
// quest log) is a 5-player dungeon. Dungeon areas come from ForeverDB's `dng` table, minus
// raids, battlegrounds and other non-dungeons listed in EXCLUDED_AREAS below.
// ForeverDB is only read here, at build time; the addon never needs it.
//
// Usage (Node.js; VS Code's bundled runtime works with ELECTRON_RUN_AS_NODE=1):
//   1. Download forever.zip from https://github.com/foreverfraddons/forever-db/releases
//      and extract it somewhere outside this repository.
//   2. node tools/gen_foreverdb_dungeon_quests.js <path to extracted ForeverDB folder> XPSourceTracker/DungeonQuestData.lua
const fs = require('fs');
const path = require('path');
const [dbDir, outFile] = process.argv.slice(2);
if (!dbDir || !outFile) { console.error('usage: gen_foreverdb_dungeon_quests.js <ForeverDB folder> <outFile>'); process.exit(2); }

// Areas in `dng` that are not 5-player dungeons.
const EXCLUDED_AREAS = {
  2159: "Onyxia's Lair", 2677: 'Blackwing Lair', 2717: 'Molten Core', 1977: "Zul'Gurub",
  3428: "Temple of Ahn'Qiraj", 3429: "Ruins of Ahn'Qiraj", 3456: 'Naxxramas',
  2597: 'Alterac Valley', 3277: 'Warsong Gulch', 3358: 'Arathi Basin',
  2257: 'Deeprun Tram',
};
// 5-player dungeons whose area is missing from `dng` (no entrance recorded there).
const EXTRA_AREAS = {
  16985: "The Shaper's Terrace",
};

const luaFiles = fs.readdirSync(dbDir).filter(f => /^ForeverDB(_\d+)?\.lua$/.test(f)).sort();
const src = luaFiles.map(f => fs.readFileSync(path.join(dbDir, f), 'utf8')).join('\n');
const toc = fs.readFileSync(path.join(dbDir, 'ForeverDB.toc'), 'utf8');
const dbVersion = ((/^## Version:\s*(.+)$/m.exec(toc) || [])[1] || '?').trim();
const dbHash = (/hash="([0-9a-f]+)"/.exec(src) || [])[1] || '?';

// Rows of a table written as chunks of `local t = D.<name>` ... `t[id]=value` ... `end)()`.
function table(name) {
  const out = {}; const marker = 'local t = D.' + name + '\n';
  let start = src.indexOf(marker);
  while (start >= 0) {
    const end = src.indexOf('end)()', start);
    for (const line of src.slice(start, end).split('\n')) {
      const m = /^t\[(\d+)\]=(.*)$/.exec(line.trimEnd());
      if (m) out[+m[1]] = m[2];
    }
    start = src.indexOf(marker, end);
  }
  return out;
}
// The n-th positional field (1-based) of a Lua table literal, as raw text.
function field(lit, n) {
  let depth = 0, f = 1, buf = '', inS = false;
  for (let i = 1; i < lit.length - 1; i++) {
    const c = lit[i];
    if (inS) { buf += c; if (c === '\\') { buf += lit[++i]; continue; } if (c === '"') inS = false; continue; }
    if (c === '"') { inS = true; buf += c; continue; }
    if (c === '{') depth++; if (c === '}') depth--;
    if (c === ',' && depth === 0) { if (f === n) return buf; f++; buf = ''; continue; }
    buf += c;
  }
  return f === n ? buf : undefined;
}
const luaString = (raw) => raw && raw[0] === '"' ? JSON.parse(raw) : undefined;

const dng = table('dng'), qx = table('qx'), quest = table('quest');
const ZONE_OR_SORT = 11; // qx field holding QuestieDB's zoneOrSort

const dungeonName = {};
for (const [area, lit] of Object.entries(dng)) if (!EXCLUDED_AREAS[area]) dungeonName[area] = luaString(field(lit, 1));
for (const [area, name] of Object.entries(EXTRA_AREAS)) dungeonName[area] = name;

const byDungeon = {};
for (const [id, lit] of Object.entries(qx)) {
  const zone = +field(lit, ZONE_OR_SORT);
  const name = dungeonName[zone];
  if (!name) continue;
  const title = quest[id] ? luaString(field(quest[id], 1)) : undefined;
  (byDungeon[name] = byDungeon[name] || []).push({ id: +id, title });
}

const today = new Date().toISOString().slice(0, 10);
let out = 'local ADDON, ns = ...\n\n' +
  '-- GENERATED FILE. Do not edit by hand; run tools/gen_foreverdb_dungeon_quests.js instead.\n' +
  `-- Source: ForeverDB ${dbVersion} (data hash ${dbHash}), https://github.com/foreverfraddons/forever-db\n` +
  '-- Its quest data comes from QuestieDB (WoW Forever) and the other projects credited in README.md.\n' +
  '-- Licence: GPL-3.0. Every quest whose quest-log header (zoneOrSort) is a 5-player dungeon.\n' +
  `-- Generated ${today}. [questID] = "Dungeon name", -- quest title\n` +
  'ns.DUNGEON_QUEST_IDS = {\n';
const counts = {};
for (const name of Object.keys(byDungeon).sort()) {
  const list = byDungeon[name].sort((a, b) => a.id - b.id);
  counts[name] = list.length;
  out += `    -- ${name} (${list.length})\n`;
  for (const q of list) out += `    [${q.id}] = ${JSON.stringify(name)}, -- ${(q.title || '?').replace(/[\r\n]/g, ' ')}\n`;
}
out += '}\n';
fs.writeFileSync(outFile, out);
console.log(JSON.stringify({ dbVersion, dbHash, quests: Object.values(counts).reduce((a, b) => a + b, 0), counts }, null, 1));
