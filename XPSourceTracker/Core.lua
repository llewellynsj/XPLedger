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

function ns.InitDB()
    XPSourceTrackerDB = XPSourceTrackerDB or { characters = {} }
    XPSourceTrackerDB.characters = XPSourceTrackerDB.characters or {}
    ns.db = XPSourceTrackerDB
end

function ns.GetLevelRecord(level)
    local C = ns.char
    C.levels[level] = C.levels[level] or { xp = 0, rested = 0, cat = {} }
    return C.levels[level]
end

function ns.Commit(category, amount, rested, questID)
    local C = ns.char
    amount = tonumber(amount) or 0
    rested = tonumber(rested) or 0
    if not C or amount <= 0 then return end
    local level = ns.level or C.level or 1
    -- The gain that causes a level-up can be committed just after
    -- PLAYER_LEVEL_UP (chat ordering, or the delayed reconcile). Credit gains
    -- in that short window to the level they were earned at.
    if ns.levelUpAt and ns.prevLevel and GetTime() - ns.levelUpAt < 2 then
        level = ns.prevLevel
    end
    C.total = (C.total or 0) + amount
    C.cat[category] = (C.cat[category] or 0) + amount
    C.rested = (C.rested or 0) + rested
    local L = ns.GetLevelRecord(level)
    L.xp = L.xp + amount
    L.cat[category] = (L.cat[category] or 0) + amount
    L.rested = L.rested + rested
    if questID then
        C.questIDs = C.questIDs or {}
        local q = C.questIDs[questID] or { xp = 0, count = 0 }
        q.xp = q.xp + amount
        q.count = q.count + 1
        C.questIDs[questID] = q
    end
    ns.evGain = (ns.evGain or 0) + amount
    if ns.Refresh then ns.Refresh() end
end
