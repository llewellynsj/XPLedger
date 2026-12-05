// Generates the dungeon quest table for XPSourceTracker from a local Questie install.
// Usage: node gen_dungeon_quests.js <QuestieDatabaseDir> <outFile>
const fs = require('fs');
const path = require('path');
const [dbDir, outFile] = process.argv.slice(2);

const DUNGEONS = {
  2437: "Ragefire Chasm", 718: "Wailing Caverns", 1581: "The Deadmines", 209: "Shadowfang Keep",
  719: "Blackfathom Deeps", 717: "The Stockade", 721: "Gnomeregan", 491: "Razorfen Kraul",
  796: "Scarlet Monastery", 722: "Razorfen Downs", 1337: "Uldaman", 1176: "Zul'Farrak",
  2100: "Maraudon", 1477: "Sunken Temple", 1417: "Sunken Temple", 1584: "Blackrock Depths",
  1585: "Blackrock Depths", 1583: "Blackrock Spire", 2557: "Dire Maul", 2057: "Scholomance",
  2017: "Stratholme",
  // Quest-log (AreaTable) IDs that differ from the map IDs above
  133: "Gnomeregan", 1717: "Razorfen Kraul", 1517: "Uldaman", 978: "Zul'Farrak",
};

// --- minimal Lua table-literal parser ---
function parseValue(s, i) {
  const ws = () => { while (i < s.length) { if (/\s/.test(s[i])) i++; else if (s.startsWith('--', i)) { while (i < s.length && s[i] !== '\n') i++; } else break; } };
  function value() {
    ws();
    const c = s[i];
    if (c === '{') {
      i++; const arr = []; const map = {}; let pos = 1;
      for (;;) {
        ws();
        if (s[i] === '}') { i++; break; }
        if (s[i] === '[') {
          i++; const k = value(); ws(); if (s[i] !== ']') throw new Error('expected ] at ' + i); i++; ws();
          if (s[i] !== '=') throw new Error('expected = at ' + i); i++;
          map[k] = value();
        } else {
          arr[pos++] = value();
        }
        ws(); if (s[i] === ',' || s[i] === ';') i++;
      }
      return { arr, map };
    }
    if (c === '"' || c === "'") {
      const q = c; i++; let out = '';
      while (s[i] !== q) { if (s[i] === '\\') { i++; const e = s[i]; out += e === 'n' ? '\n' : e; i++; } else out += s[i++]; }
      i++; return out;
    }
    const m = /^(-?\d+(?:\.\d+)?|nil|true|false)/.exec(s.slice(i, i + 40));
    if (!m) throw new Error('unexpected ' + JSON.stringify(s.slice(i, i + 30)) + ' at ' + i);
    i += m[1].length;
    if (m[1] === 'nil') return null;
    if (m[1] === 'true') return true;
    if (m[1] === 'false') return false;
    return Number(m[1]);
  }
  const v = value();
  return [v, i];
}

const questFile = fs.readFileSync(path.join(dbDir, 'Classic', 'classicQuestDB.lua'), 'utf8');
const keysSrc = questFile.slice(questFile.indexOf('QuestieDB.questKeys'));
const zIdx = Number(/\['zoneOrSort'\]\s*=\s*(\d+)/.exec(keysSrc)[1]);
const nameIdx = Number(/\['name'\]\s*=\s*(\d+)/.exec(keysSrc)[1]);

const quests = {};
const lineRe = /^\[(\d+)\] = (\{.*\}),\s*$/;
let parsed = 0, failed = 0;
for (const line of questFile.split(/\r?\n/)) {
  const m = lineRe.exec(line);
  if (!m) continue;
  try {
    const [t] = parseValue(m[2], 0);
    quests[Number(m[1])] = { name: t.arr[nameIdx], zone: t.arr[zIdx] };
    parsed++;
  } catch (e) { failed++; }
}

// zoneOrSort corrections from classicQuestFixes.lua
const zoneIDs = {};
const zsrc = fs.readFileSync(path.join(dbDir, 'Zones', 'data', 'zoneIds.lua'), 'utf8');
for (const m of zsrc.matchAll(/^\s*([A-Z0-9_]+)\s*=\s*(-?\d+)/gm)) zoneIDs[m[1]] = Number(m[2]);
const fixes = fs.readFileSync(path.join(dbDir, 'Corrections', 'classicQuestFixes.lua'), 'utf8');
let current = null, corrections = 0;
for (const line of fixes.split(/\r?\n/)) {
  const h = /^\s{8}\[(\d+)\]\s*=\s*\{/.exec(line);
  if (h) current = Number(h[1]);
  const z = /\[questKeys\.zoneOrSort\]\s*=\s*([^,]+),/.exec(line);
  if (z && current && quests[current]) {
    const v = z[1].trim();
    let zone;
    if (/^-?\d+$/.test(v)) zone = Number(v);
    else if (v.startsWith('zoneIDs.')) zone = zoneIDs[v.slice(8)];
    else zone = -1; // sortKeys.* (class, profession, event): not a dungeon
    if (zone !== undefined) { quests[current].zone = zone; corrections++; }
  }
}

// Unconditional blacklist entries (value literally `true`)
const bl = fs.readFileSync(path.join(dbDir, 'Corrections', 'QuestieQuestBlacklist.lua'), 'utf8');
const blacklisted = new Set();
for (const m of bl.matchAll(/^\s*\[(\d+)\]\s*=\s*true\s*,/gm)) blacklisted.add(Number(m[1]));

const byDungeon = {};
let removed = 0;
for (const [id, q] of Object.entries(quests)) {
  const d = DUNGEONS[q.zone];
  if (!d) continue;
  if (blacklisted.has(Number(id))) { removed++; continue; }
  (byDungeon[d] = byDungeon[d] || []).push({ id: Number(id), name: q.name });
}

const names = Object.keys(byDungeon).sort();
const today = new Date().toISOString().slice(0, 10);
const version = process.env.QUESTIE_VERSION || '?';
let out = `local ADDON, ns = ...\n\n` +
`-- GENERATED FILE. Do not edit by hand; regenerate instead.\n` +
`-- Source: Questie ${version} Classic Era quest database (Database/Classic/classicQuestDB.lua),\n` +
`-- with its classicQuestFixes zoneOrSort corrections, minus unconditionally blacklisted quests.\n` +
`-- Every quest whose zoneOrSort (the quest-log header) is a classic 5-player dungeon. Raids are not included.\n` +
`-- Generated ${today}.\n` +
`ns.GENERATED_DUNGEON_QUESTS = {\n`;
const counts = {};
for (const d of names) {
  const list = byDungeon[d].sort((a, b) => a.id - b.id);
  counts[d] = list.length;
  out += `    -- ${d} (${list.length})\n`;
  for (const q of list) out += `    [${q.id}] = ${JSON.stringify(d).replace(/\\"/g, '"')}, -- ${String(q.name).replace(/[\r\n]/g, ' ')}\n`;
}
out += `}\n`;
fs.writeFileSync(outFile, out);
console.log(JSON.stringify({ parsed, failed, corrections, blacklisted: blacklisted.size, removed, counts, total: Object.values(counts).reduce((a, b) => a + b, 0) }, null, 1));
// Set DUMP_ZONES=1 to list non-dungeon zones with quest counts, for checking the ID table.
if (process.env.DUMP_ZONES) {
  const z = {};
  for (const [id, q] of Object.entries(quests)) { if (q.zone > 0 && !DUNGEONS[q.zone]) { (z[q.zone] = z[q.zone] || []).push(q.name); } }
  for (const [k, v] of Object.entries(z).sort((a, b) => b[1].length - a[1].length)) console.log(k, v.length, v.slice(0, 3).join(' | '));
}
