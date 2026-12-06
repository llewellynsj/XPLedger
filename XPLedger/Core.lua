local ADDON, ns = ...
ns.name = ADDON

local function SafeNumber(v)
    if type(v) ~= "number" then return nil end
    if type(issecretvalue) == "function" then
        local ok, secret = pcall(issecretvalue, v)
        if ok and secret then return nil end
    end
    if type(canaccessvalue) == "function" then
        local ok, allowed = pcall(canaccessvalue, v)
        if ok and allowed == false then return nil end
    end
    return v
end
ns.SafeNumber = SafeNumber

function ns.Num(v)
    v = math.floor((tonumber(v) or 0) + 0.5)
    if BreakUpLargeNumbers then
        local ok, result = pcall(BreakUpLargeNumbers, v)
        if ok and type(result) == "string" then return result end
    end
    return tostring(v)
end

local function GetMetadata(field)
    local fn = (C_AddOns and type(C_AddOns.GetAddOnMetadata) == "function" and C_AddOns.GetAddOnMetadata)
        or (type(GetAddOnMetadata) == "function" and GetAddOnMetadata)
    if not fn then return nil end
    local ok, value = pcall(fn, ADDON, field)
    if ok and type(value) == "string" and value ~= "" then return value end
end
ns.version = GetMetadata("Version")
-- Unpackaged copies (a git checkout) still carry the packager's
-- @project-version@ placeholder, so show "dev" for those.
if ns.version and ns.version:sub(1, 1) == "@" then ns.version = "dev" end

function ns.InitDB()
    -- Carry data over from the addon's old name, XP Source Tracker. Its saved
    -- variable is declared in the .toc so it still loads; once adopted it is
    -- cleared so it stops being saved.
    if XPLedgerDB == nil and type(XPSourceTrackerDB) == "table" then
        XPLedgerDB = XPSourceTrackerDB
    end
    XPSourceTrackerDB = nil
    XPLedgerDB = XPLedgerDB or { characters = {} }
    XPLedgerDB.characters = XPLedgerDB.characters or {}
    ns.db = XPLedgerDB
end

function ns.GetLevelRecord(level)
    local C = ns.char
    C.levels[level] = C.levels[level] or { xp = 0, rested = 0, cat = {} }
    C.levels[level].cat = C.levels[level].cat or {}
    return C.levels[level]
end

-- The gain that causes a level-up can be committed just after
-- PLAYER_LEVEL_UP (chat ordering, or the delayed reconcile). Credit gains
-- in that short window to the level they were earned at.
local function CommitLevel()
    local level = ns.level or (ns.char and ns.char.level) or 1
    if ns.levelUpAt and ns.prevLevel and GetTime() - ns.levelUpAt < 2 then
        level = ns.prevLevel
    end
    return level
end

local function QuestTitle(questID)
    local info = ns.char and ns.char.questInfo and ns.char.questInfo[questID]
    if info and info.title then return info.title end
    local fn = (C_QuestLog and type(C_QuestLog.GetTitleForQuestID) == "function" and C_QuestLog.GetTitleForQuestID)
        or (C_QuestLog and type(C_QuestLog.GetQuestInfo) == "function" and C_QuestLog.GetQuestInfo)
    if fn then
        local ok, title = pcall(fn, questID)
        if ok and type(title) == "string" and title ~= "" then return title end
    end
end

function ns.Commit(category, amount, rested, questID)
    local C = ns.char
    amount = tonumber(amount) or 0
    rested = tonumber(rested) or 0
    if not C or amount <= 0 then return end
    local level = CommitLevel()
    -- "rested" is its own source; C.rested / L.rested track the same figure
    -- so the "Rested XP bonus earned" lines stay in step with it.
    if category == "rested" then rested = rested + amount end
    C.total = (C.total or 0) + amount
    C.cat[category] = (C.cat[category] or 0) + amount
    C.rested = (C.rested or 0) + rested
    local L = ns.GetLevelRecord(level)
    L.xp = (L.xp or 0) + amount
    L.cat[category] = (L.cat[category] or 0) + amount
    L.rested = (L.rested or 0) + rested
    if questID then
        C.questIDs = C.questIDs or {}
        local q = C.questIDs[questID] or { xp = 0, count = 0 }
        q.xp = q.xp + amount
        q.count = q.count + 1
        q.category = category
        q.level = level
        local info = C.questInfo and C.questInfo[questID]
        q.title = q.title or QuestTitle(questID)
        if info then
            q.header = info.header
            q.tag = info.tag
            q.tagID = info.tagID
            q.suggestedGroup = info.suggestedGroup
        end
        if ns.IsDungeonQuest then
            local _, reason = ns.IsDungeonQuest(questID)
            q.reason = reason
        end
        C.questIDs[questID] = q
    end
    ns.evGain = (ns.evGain or 0) + amount
    local window = ns.DebugWindow and ns.DebugWindow()
    if window then
        window.split[category] = (window.split[category] or 0) + amount
    end
    if ns.Refresh then ns.Refresh() end
    return level
end

-- Moves XP already committed from one source to another (for example a
-- rested bonus that turned out to be included in a kill message). The
-- lifetime total does not change.
function ns.MoveXP(from, to, amount, level)
    local C = ns.char
    amount = tonumber(amount) or 0
    if not C or amount <= 0 or from == to then return 0 end
    amount = math.min(amount, C.cat[from] or 0)
    if amount <= 0 then return 0 end
    C.cat[from] = (C.cat[from] or 0) - amount
    C.cat[to] = (C.cat[to] or 0) + amount
    if ns.debugWindow then
        local split = ns.debugWindow.split
        split[from] = (split[from] or 0) - amount
        split[to] = (split[to] or 0) + amount
    end
    local L = ns.GetLevelRecord(level or CommitLevel())
    local levelAmount = math.min(amount, L.cat[from] or 0)
    L.cat[from] = (L.cat[from] or 0) - levelAmount
    L.cat[to] = (L.cat[to] or 0) + levelAmount
    if to == "rested" then
        C.rested = (C.rested or 0) + amount
        L.rested = (L.rested or 0) + levelAmount
    end
    if ns.Refresh then ns.Refresh() end
    return amount
end

-- One-time move of past rested bonus out of "other". Before 0.4.0 the bonus
-- reached the XP bar without a matching chat message, so the reconcile
-- booked it as other/unidentified, while C.rested counted it separately.
function ns.MigrateRested()
    local C = ns.char
    if not C or C.migratedRested then return end
    local function Move(rec)
        rec.cat = rec.cat or {}
        local m = math.min(tonumber(rec.rested) or 0, tonumber(rec.cat.other) or 0)
        if m > 0 then
            rec.cat.other = rec.cat.other - m
            rec.cat.rested = (rec.cat.rested or 0) + m
        end
    end
    Move(C)
    for _, L in pairs(C.levels or {}) do
        if type(L) == "table" then Move(L) end
    end
    C.migratedRested = true
end
