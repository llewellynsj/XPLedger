local ADDON, ns = ...
local frame = CreateFrame("Frame")
local patterns, explorePattern, basePrefix
local lastRestedPool

local function CompileFormat(fmt)
    if type(fmt) ~= "string" then return end
    local out, order, nextArg = { "^" }, {}, 1
    local i = 1
    while i <= #fmt do
        local c = fmt:sub(i, i)
        if c == "%" then
            if fmt:sub(i + 1, i + 1) == "%" then out[#out + 1] = "%%"; i = i + 2
            else
                local idx, spec = fmt:sub(i):match("^%%(%d+)%$([sd])")
                local len
                if idx then idx = tonumber(idx); len = #tostring(idx) + 3
                else spec = fmt:sub(i):match("^%%([sd])"); if spec then idx = nextArg; nextArg = nextArg + 1; len = 2 end end
                if not spec then return end
                order[#order + 1] = { index = idx, kind = spec }
                out[#out + 1] = spec == "d" and "([%+%-]?%d+)" or "(.-)"
                i = i + len
            end
        else
            if c:find("[%^%$%(%)%.%[%]%*%+%-%?]") then out[#out + 1] = "%" .. c else out[#out + 1] = c end
            i = i + 1
        end
    end
    out[#out + 1] = "$"
    return table.concat(out), order
end

local function Extract(order, captures)
    local args = {}
    for i, spec in ipairs(order) do
        local v = captures[i]
        args[spec.index] = spec.kind == "d" and tonumber(v) or v
    end
    return args
end

local function BuildPatterns()
    patterns = {}
    for key, value in pairs(_G) do
        if type(key) == "string" and type(value) == "string" and (key:find("^COMBATLOG_XPGAIN") or key:find("^COMBATLOG_XPLOSS")) then
            local p, o = CompileFormat(value)
            if p then patterns[#patterns + 1] = { key = key, pattern = p, order = o, length = #value } end
        end
    end
    table.sort(patterns, function(a,b) return a.length > b.length end)
    local base = _G.COMBATLOG_XPGAIN_FIRSTPERSON
    if type(base) == "string" then
        local p, o = CompileFormat(base)
        if p then
            p = p:gsub("%$$", ""):gsub("%%%.$", "")
            basePrefix = { pattern = p, order = o }
        end
    end
    local p, o = CompileFormat(_G.ERR_ZONE_EXPLORED_XP)
    if p then explorePattern = { pattern = p, order = o } end
end

local function ParseXP(text)
    if not patterns then BuildPatterns() end
    for _, item in ipairs(patterns) do
        local captures = { text:match(item.pattern) }
        if captures[1] ~= nil then
            local a = Extract(item.order, captures)
            if item.key:find("XPLOSS") then return "loss" end
            local unnamed = item.key:find("UNNAMED") ~= nil
            local name, baseXP
            if unnamed then baseXP = a[1] else name, baseXP = a[1], a[2] end
            if type(baseXP) == "number" then
                local rested = tonumber(text:match("%(%+(%d+)%s") or 0)
                if rested == 0 and item.key:find("EXHAUSTION[12]") then
                    for i = 3, 6 do
                        if type(a[i]) == "string" then
                            local n = a[i]:match("^%+?(%d+)$")
                            if n then rested = tonumber(n); break end
                        end
                    end
                end
                return unnamed and "unnamed" or "kill", name, baseXP, rested
            end
        end
    end
    local name, xp = text:match("^(.-) dies, you gain (%d+) experience")
    if name then return "kill", name, tonumber(xp), tonumber(text:match("%(%+(%d+)%s") or 0) end
    if basePrefix then
        local captures = { text:match(basePrefix.pattern) }
        if captures[1] ~= nil then
            local a = Extract(basePrefix.order, captures)
            if a[1] and type(a[2]) == "number" then
                return "kill", a[1], a[2], tonumber(text:match("%(%+(%d+)%s") or 0)
            end
        end
    end
    xp = text:match("^You gain (%d+) experience")
    if xp then return "unnamed", nil, tonumber(xp), 0 end
end

local function ParseExplore(text)
    if not explorePattern then BuildPatterns() end
    if explorePattern then
        local captures = { text:match(explorePattern.pattern) }
        if captures[1] ~= nil then
            local a = Extract(explorePattern.order, captures)
            if a[1] and type(a[2]) == "number" then return a[1], a[2] end
        end
    end
    local area, xp = text:match("^Discovered (.-): (%d+) experience gained")
    if area then return area, tonumber(xp) end
end

local function InstanceCategory()
    if IsInInstance then
        local inside, kind = IsInInstance()
        if inside and kind == "party" then return "dungeon" end
    end
    return "world"
end

-- GetXPExhaustion reports the remaining rested pool. On a rested kill the
-- pool is consumed by the full (base + bonus) XP amount, so half the pool
-- decrease is the rested bonus actually added to the XP award.
local function ReadRestedPool()
    if not GetXPExhaustion then return nil end
    local value = GetXPExhaustion()
    if type(value) ~= "number" or value < 0 then return 0 end
    return value
end

local Reconcile, QueueReconcile

-- Debug window: what happened between two reconciles, printed by
-- "/xpst debug". Opened by the first XP-related event of a window.
local function DebugWindow()
    if not ns.debugWindow then
        ns.debugWindow = { chat = 0, chatRested = 0, barStart = ns.barGain or 0, poolBefore = lastRestedPool, split = {} }
    end
    return ns.debugWindow
end
ns.DebugWindow = DebugWindow

local function PrintDebug(w, restedBooked)
    if not (ns.db and ns.db.debug) or not w then return end
    local poolAfter = ReadRestedPool() or 0
    local poolBefore = w.poolBefore or poolAfter
    local parts = {}
    for cat, amount in pairs(w.split) do
        if amount ~= 0 then parts[#parts + 1] = cat .. " " .. amount end
    end
    table.sort(parts)
    local text = string.format("|cff33ccccXPST|r chat %d (rested in msg %d) | bar +%d | pool %d -> %d (drop %d) | rested booked %d | %s",
        w.chat, w.chatRested, (ns.barGain or 0) - w.barStart, poolBefore, poolAfter, poolBefore - poolAfter,
        restedBooked, #parts > 0 and table.concat(parts, ", ") or "no split")
    if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage(text) else print(text) end
end

local function UpdateRestedPool()
    if not ns.char then return end
    local current = ReadRestedPool()
    if current == nil then return end
    if lastRestedPool and current < lastRestedPool then DebugWindow() end
    if lastRestedPool == nil then
        lastRestedPool = current
    elseif current < lastRestedPool then
        local bonus = math.floor((lastRestedPool - current) / 2 + 0.5)
        if bonus > 0 then
            -- Booked as the "rested" source by the next reconcile, once the
            -- XP bar gain for the same award is known.
            ns.pendingRested = (ns.pendingRested or 0) + bonus
            QueueReconcile()
        end
        lastRestedPool = current
    else
        -- A larger pool means rested XP accrued; never count that as usage.
        lastRestedPool = current
    end
    ns.char.restedPool = current
end

Reconcile = function()
    ns.reconcileQueued = false
    local r = ns.pendingRested or 0
    ns.pendingRested = 0
    local kills = ns.windowKill
    ns.windowKill = nil
    local restedBooked = 0
    local missing = (ns.barGain or 0) - (ns.evGain or 0)
    if r > 0 then
        -- On this client the kill message gives base XP only, so the bonus
        -- shows up as bar gain with no matching event.
        local restedPart = math.min(r, math.max(missing, 0))
        if restedPart > 0 then
            ns.Commit("rested", restedPart) -- also raises evGain by restedPart
            missing = missing - restedPart
            restedBooked = restedPart
        end
        -- Clients whose kill message already includes the bonus: move the
        -- rest of it out of the kill source it was booked under.
        local excess = r - restedPart
        if excess > 0 and kills then
            for _, cat in ipairs({ "dungeon", "world" }) do
                local amount = kills[cat] or 0
                if excess > 0 and amount > 0 then
                    local moved = ns.MoveXP(cat, "rested", math.min(excess, amount))
                    excess = excess - moved
                    restedBooked = restedBooked + moved
                end
            end
        end
    end
    if missing > 0 then
        local pending = ns.pendingQuest
        ns.pendingQuest = nil
        if pending and GetTime() - pending.time < 6 then
            local category = ns.IsDungeonQuest and ns.IsDungeonQuest(pending.id) and "dungeonquest" or "quest"
            ns.Commit(category, missing, 0, pending.id)
        else
            ns.Commit("other", missing)
        end
    elseif missing < 0 then
        ns.evGain = ns.barGain
    end
    local debugWindow = ns.debugWindow
    ns.debugWindow = nil
    PrintDebug(debugWindow, restedBooked)
end

QueueReconcile = function()
    if ns.reconcileQueued then return end
    ns.reconcileQueued = true
    C_Timer.After(0.8, Reconcile)
end

local function OnXPUpdate()
    if not ns.char then return end
    local xp, maxXP = ns.SafeNumber(UnitXP("player")), ns.SafeNumber(UnitXPMax("player"))
    if not xp or not maxXP then return end
    DebugWindow()
    UpdateRestedPool()
    if ns.lastXP == nil then ns.lastXP, ns.lastMax = xp, maxXP; return end
    local delta
    if maxXP ~= ns.lastMax or xp < ns.lastXP then delta = math.max(0, ns.lastMax - ns.lastXP) + xp
    else delta = xp - ns.lastXP end
    ns.lastXP, ns.lastMax = xp, maxXP
    if delta > 0 and delta < 50000000 then ns.barGain = (ns.barGain or 0) + delta; QueueReconcile() end
end

local function OnLogin()
    ns.InitDB()
    local name, realm = UnitName("player"), GetRealmName and GetRealmName() or "Unknown"
    local key = tostring(name) .. "-" .. tostring(realm)
    local C = ns.db.characters[key]
    if not C then C = { name = name, realm = realm, total = 0, rested = 0, cat = {}, levels = {}, questIDs = {}, firstSeen = time() }; ns.db.characters[key] = C end
    C.cat, C.levels = C.cat or {}, C.levels or {}
    C.questIDs, C.questInfo = C.questIDs or {}, C.questInfo or {}
    ns.char, ns.charKey = C, key
    ns.level = ns.SafeNumber(UnitLevel("player")) or C.level or 1
    C.level = ns.level
    ns.lastXP, ns.lastMax = ns.SafeNumber(UnitXP("player")), ns.SafeNumber(UnitXPMax("player"))
    ns.barGain, ns.evGain = 0, 0
    lastRestedPool = ReadRestedPool()
    C.restedPool = lastRestedPool or 0
    ns.GetLevelRecord(ns.level)
    ns.MigrateRested()
    if ns.ScanQuestLog then pcall(ns.ScanQuestLog) end
    if ns.ReclassifyQuests then pcall(ns.ReclassifyQuests) end
    if ns.Refresh then ns.Refresh() end
end

frame:RegisterEvent("PLAYER_LOGIN")
frame:RegisterEvent("PLAYER_XP_UPDATE")
frame:RegisterEvent("UPDATE_EXHAUSTION")
frame:RegisterEvent("PLAYER_LEVEL_UP")
frame:RegisterEvent("CHAT_MSG_COMBAT_XP_GAIN")
frame:RegisterEvent("QUEST_TURNED_IN")
frame:RegisterEvent("CHAT_MSG_SYSTEM")
frame:RegisterEvent("UI_INFO_MESSAGE")
frame:SetScript("OnEvent", function(_, event, ...)
    if event == "PLAYER_LOGIN" then OnLogin()
    elseif event == "PLAYER_XP_UPDATE" then OnXPUpdate()
    elseif event == "UPDATE_EXHAUSTION" then UpdateRestedPool()
    elseif event == "PLAYER_LEVEL_UP" then
        local newLevel = ns.SafeNumber((...)) or ((ns.level or 1) + 1)
        ns.prevLevel, ns.levelUpAt = ns.level, GetTime()
        ns.level = newLevel; ns.char.level = newLevel; ns.GetLevelRecord(newLevel)
        if ns.Refresh then ns.Refresh() end
    elseif event == "CHAT_MSG_COMBAT_XP_GAIN" then
        local text = ...
        if type(text) == "string" then
            local kind, _, xp, rested = ParseXP(text)
            if kind == "kill" and xp then
                local category, amount = InstanceCategory(), xp + (rested or 0)
                local w = DebugWindow()
                w.chat = w.chat + amount
                w.chatRested = w.chatRested + (rested or 0)
                ns.Commit(category, amount, 0)
                -- Remembered until the next reconcile, in case the rested
                -- bonus turns out to be included in this amount.
                ns.windowKill = ns.windowKill or {}
                ns.windowKill[category] = (ns.windowKill[category] or 0) + amount
            end
        end
    elseif event == "QUEST_TURNED_IN" then
        local id, reward = ...
        id, reward = ns.SafeNumber(id), ns.SafeNumber(reward) or 0
        if id then
            if reward > 0 then
                local category = ns.IsDungeonQuest and ns.IsDungeonQuest(id) and "dungeonquest" or "quest"
                ns.Commit(category, reward, 0, id)
            else ns.pendingQuest = { id = id, time = GetTime() } end
        end
    elseif event == "CHAT_MSG_SYSTEM" or event == "UI_INFO_MESSAGE" then
        local a, b = ...
        local text = event == "UI_INFO_MESSAGE" and (type(b) == "string" and b or a) or a
        if type(text) == "string" then
            local area, xp = ParseExplore(text)
            if area and xp and xp > 0 then
                if ns.lastExploreArea ~= area or not ns.lastExploreTime or GetTime() - ns.lastExploreTime > 5 then
                    ns.lastExploreArea, ns.lastExploreTime = area, GetTime()
                    ns.Commit("explore", xp)
                end
            end
        end
    end
end)
