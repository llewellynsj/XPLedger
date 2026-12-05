local ADDON, ns = ...

-- The built-in list, ns.DUNGEON_QUEST_IDS ([questID] = "Dungeon name"), is in
-- DungeonQuestData.lua, generated from ForeverDB (GPL-3.0) at build time.

-- Manual overrides, checked before the built-in list.
-- [questID] = true counts the quest as a dungeon quest;
-- [questID] = false forces it to count as an ordinary quest.
ns.DUNGEON_QUEST_OVERRIDES = {
}

-- Quest-log headers (zone names) that mean the quest belongs to a dungeon.
-- Dungeon names from the built-in list, and from DungeonJournal when it is
-- loaded, are added too.
ns.DUNGEON_HEADERS = {
    ["Ragefire Chasm"] = true,
    ["Wailing Caverns"] = true,
    ["The Deadmines"] = true,
    ["Deadmines"] = true,
    ["Shadowfang Keep"] = true,
    ["Blackfathom Deeps"] = true,
    ["The Stockade"] = true,
    ["The Stockades"] = true,
    ["Stormwind Stockade"] = true,
    ["Gnomeregan"] = true,
    ["Razorfen Kraul"] = true,
    ["Scarlet Monastery"] = true,
    ["Razorfen Downs"] = true,
    ["Uldaman"] = true,
    ["Zul'Farrak"] = true,
    ["Maraudon"] = true,
    ["The Temple of Atal'Hakkar"] = true,
    ["Temple of Atal'Hakkar"] = true,
    ["Sunken Temple"] = true,
    ["Blackrock Depths"] = true,
    ["Blackrock Spire"] = true,
    ["Lower Blackrock Spire"] = true,
    ["Upper Blackrock Spire"] = true,
    ["Dire Maul"] = true,
    ["Scholomance"] = true,
    ["Stratholme"] = true,
}
-- Every dungeon named in the built-in list is a dungeon header too.
for _, name in pairs(ns.DUNGEON_QUEST_IDS or {}) do
    if type(name) == "string" then ns.DUNGEON_HEADERS[name] = true end
end

local DUNGEON_TAG_IDS = { [81] = true }
if type(LE_QUEST_TAG_DUNGEON) == "number" then DUNGEON_TAG_IDS[LE_QUEST_TAG_DUNGEON] = true end
if type(Enum) == "table" and type(Enum.QuestTag) == "table" and type(Enum.QuestTag.Dungeon) == "number" then
    DUNGEON_TAG_IDS[Enum.QuestTag.Dungeon] = true
end

-- Optional extra: when the DungeonJournal addon is loaded, its live quest
-- lists (including quests it adds at runtime) are read once, as
-- questID -> dungeon name. The built-in list works without it.
local fdjQuests
local function LoadJournalQuests()
    if fdjQuests then return fdjQuests end
    fdjQuests = {}
    local fdj = _G.ForeverDungeonJournal_NS
    local db = type(fdj) == "table" and fdj.DB
    if type(db) ~= "table" then
        fdjQuests = nil -- not loaded (yet); try again next time
        return {}
    end
    pcall(function()
        for name, dungeon in pairs(db) do
            if type(name) == "string" and type(dungeon) == "table" then
                ns.DUNGEON_HEADERS[name] = true
                if type(dungeon.quests) == "table" then
                    for _, quest in ipairs(dungeon.quests) do
                        if type(quest) == "table" and type(quest.id) == "number" then
                            fdjQuests[quest.id] = name
                        end
                    end
                end
            end
        end
    end)
    return fdjQuests
end

-- Returns isDungeon, reason.
function ns.IsDungeonQuest(id)
    id = tonumber(id)
    if not id then return false, nil end
    local override = ns.DUNGEON_QUEST_OVERRIDES[id]
    if override ~= nil then return override and true or false, "manual override" end
    local builtIn = ns.DUNGEON_QUEST_IDS and ns.DUNGEON_QUEST_IDS[id]
    if builtIn then return true, "built-in list: " .. builtIn end
    local journal = LoadJournalQuests()[id]
    if journal then return true, "DungeonJournal: " .. journal end
    local info = ns.char and ns.char.questInfo and ns.char.questInfo[id]
    if info then
        if info.tagID and DUNGEON_TAG_IDS[info.tagID] then return true, "quest tag" end
        if type(info.tag) == "string" and info.tag:lower() == "dungeon" then return true, "quest tag" end
        if info.header and ns.DUNGEON_HEADERS[info.header] then return true, "quest log header" end
    end
    return false, nil
end

-- Returns tagID, tagName for a quest, from whichever API this client has.
local function GetTag(questID)
    local fn = (C_QuestLog and type(C_QuestLog.GetQuestTagInfo) == "function" and C_QuestLog.GetQuestTagInfo)
        or (type(GetQuestTagInfo) == "function" and GetQuestTagInfo)
    if not fn or not questID then return nil, nil end
    local ok, a, b = pcall(fn, questID)
    if not ok then return nil, nil end
    if type(a) == "table" then
        local id, name
        pcall(function() id, name = a.tagID, a.tagName end)
        return type(id) == "number" and id or nil, type(name) == "string" and name or nil
    end
    return type(a) == "number" and a or nil, type(b) == "string" and b or nil
end

-- Reads quest log entry i as a common shape, or nil.
local function ReadEntry(i)
    if C_QuestLog and type(C_QuestLog.GetInfo) == "function" then
        local ok, info = pcall(C_QuestLog.GetInfo, i)
        if ok and type(info) == "table" then
            local entry
            pcall(function()
                entry = {
                    title = info.title, level = info.level, isHeader = info.isHeader and true or false,
                    questID = info.questID, suggestedGroup = info.suggestedGroup,
                }
            end)
            if entry then return entry end
        end
    end
    if type(GetQuestLogTitle) ~= "function" then return nil end
    local ok, r1, r2, r3, r4, r5, r6, r7, r8, r9 = pcall(GetQuestLogTitle, i)
    if not ok or r1 == nil then return nil end
    if type(r4) == "number" then
        -- title, level, questTag, suggestedGroup, isHeader, isCollapsed, isComplete, isDaily, questID
        return { title = r1, level = r2, tag = type(r3) == "string" and r3 ~= "" and r3 or nil,
            suggestedGroup = r4, isHeader = r5 and true or false, questID = r9 }
    end
    -- title, level, suggestedGroup, isHeader, isCollapsed, isComplete, frequency, questID
    return { title = r1, level = r2, suggestedGroup = r3, isHeader = r4 and true or false, questID = r8 }
end

local function NumEntries()
    local fn = (C_QuestLog and type(C_QuestLog.GetNumQuestLogEntries) == "function" and C_QuestLog.GetNumQuestLogEntries)
        or (type(GetNumQuestLogEntries) == "function" and GetNumQuestLogEntries)
    if not fn then return 0 end
    local ok, n = pcall(fn)
    return ok and tonumber(n) or 0
end

-- QUEST_TURNED_IN fires after the quest has left the log, so remember what
-- the log says about each quest while it is still there.
function ns.ScanQuestLog()
    local C = ns.char
    if not C then return end
    C.questInfo = C.questInfo or {}
    local header
    for i = 1, NumEntries() do
        local e = ReadEntry(i)
        if e then
            if e.isHeader then
                header = type(e.title) == "string" and e.title or nil
            elseif type(e.questID) == "number" and e.questID > 0 then
                local tagID, tagName = GetTag(e.questID)
                C.questInfo[e.questID] = {
                    title = type(e.title) == "string" and e.title or nil,
                    level = tonumber(e.level),
                    header = header,
                    suggestedGroup = tonumber(e.suggestedGroup),
                    tag = tagName or e.tag,
                    tagID = tagID,
                }
            end
        end
    end
end

-- Brings recorded quests in line with the current dungeon quest rules, so
-- quests turned in before a quest was known to be a dungeon quest (or
-- before 0.4.0) move between "quest" and "dungeonquest". Safe to run on
-- every login: a quest only moves when its category changes. Records from
-- before 0.4.0 have no level, so only the lifetime totals move for them.
function ns.ReclassifyQuests()
    local C = ns.char
    if not C or type(C.questIDs) ~= "table" then return end
    C.cat = C.cat or {}
    for id, q in pairs(C.questIDs) do
        if type(q) == "table" and (q.category == nil or q.category == "quest" or q.category == "dungeonquest") then
            local from = q.category or "quest"
            local isDungeon, reason = ns.IsDungeonQuest(id)
            local to = isDungeon and "dungeonquest" or "quest"
            local amount = math.min(tonumber(q.xp) or 0, C.cat[from] or 0)
            if from ~= to and amount > 0 then
                C.cat[from] = (C.cat[from] or 0) - amount
                C.cat[to] = (C.cat[to] or 0) + amount
                local L = q.level and C.levels and C.levels[q.level]
                if type(L) == "table" and type(L.cat) == "table" then
                    local levelAmount = math.min(amount, L.cat[from] or 0)
                    L.cat[from] = (L.cat[from] or 0) - levelAmount
                    L.cat[to] = (L.cat[to] or 0) + levelAmount
                end
            end
            q.category = to
            q.reason = reason
        end
    end
end

local lastScan, scanQueued = 0, false
local function ThrottledScan()
    local now = GetTime()
    if now - lastScan >= 1 then
        lastScan = now
        ns.ScanQuestLog()
    elseif not scanQueued and C_Timer and C_Timer.After then
        scanQueued = true
        C_Timer.After(1, function()
            scanQueued = false
            lastScan = GetTime()
            ns.ScanQuestLog()
        end)
    end
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("QUEST_ACCEPTED")
frame:RegisterEvent("QUEST_LOG_UPDATE")
frame:SetScript("OnEvent", ThrottledScan)

function ns.PrintQuests()
    local C = ns.char
    local out = DEFAULT_CHAT_FRAME
    local function P(s) if out then out:AddMessage(s) else print(s) end end
    if not C or type(C.questIDs) ~= "table" then P("XP Source Tracker: no quests recorded."); return end
    local ids = {}
    for id in pairs(C.questIDs) do ids[#ids + 1] = id end
    table.sort(ids, function(a, b) return (tonumber(a) or 0) < (tonumber(b) or 0) end)
    P(string.format("XP Source Tracker: %d turned-in quests", #ids))
    for _, id in ipairs(ids) do
        local q = C.questIDs[id]
        local counted
        if q.category == "dungeonquest" then counted = "|cffff8033dungeon quest|r"
        elseif q.category == "quest" then counted = "quest"
        else
            local now = ns.IsDungeonQuest(id)
            counted = "quest (before 0.4.0" .. (now and ", now detected as dungeon" or "") .. ")"
        end
        P(string.format("%s  %s  %s XP  [%s]  tag: %s  -> %s%s", tostring(id), q.title or "?", ns.Num(q.xp or 0),
            q.header or "?", q.tag or "-", counted, q.reason and (" (" .. q.reason .. ")") or ""))
    end
end
