local ADDON, ns = ...

local function GetWellRestedRank()
    if type(GetNumTalentTabs) ~= "function" or type(GetNumTalents) ~= "function" or type(GetTalentInfo) ~= "function" then
        return 0
    end
    for tab = 1, (GetNumTalentTabs() or 0) do
        for index = 1, (GetNumTalents(tab) or 0) do
            local name, _, _, _, rank = GetTalentInfo(tab, index)
            if name == "Well Rested" then
                return tonumber(rank) or 0
            end
        end
    end
    return 0
end

function ns.GetRestedInfo()
    local current = 0
    if type(GetXPExhaustion) == "function" then
        local value = GetXPExhaustion()
        if type(value) == "number" and value > 0 then current = value end
    end

    local levelXP = type(UnitXPMax) == "function" and tonumber(UnitXPMax("player")) or 0
    local rank = GetWellRestedRank()
    local talentBonus = 1 + (0.04 * rank)
    local maximum = levelXP > 0 and (levelXP * 1.5 * talentBonus) or 0
    if maximum > 0 then current = math.min(current, maximum) end
    local percent = maximum > 0 and (current / maximum * 100) or 0

    -- Base rested accrual is 5% of a level per 8 hours in an inn/capital.
    -- Well Rested increases both the accumulation rate and the cap by 4% per rank.
    local ratePerHour = levelXP > 0 and (levelXP * 0.05 / 8 * talentBonus) or 0
    local hours = ratePerHour > 0 and math.max(0, (maximum - current) / ratePerHour) or nil
    return current, maximum, percent, hours, rank
end

local function FormatDuration(hours)
    if type(hours) ~= "number" then return "Unavailable" end
    local totalMinutes = math.max(0, math.floor(hours * 60 + 0.5))
    local days = math.floor(totalMinutes / 1440)
    local remaining = totalMinutes % 1440
    local hrs = math.floor(remaining / 60)
    local mins = remaining % 60
    if days > 0 then return string.format("%dd %dh", days, hrs) end
    if hrs > 0 then return string.format("%dh %dm", hrs, mins) end
    return string.format("%dm", mins)
end

local function Number(value)
    if ns.Num then return ns.Num(value) end
    return tostring(math.floor((tonumber(value) or 0) + 0.5))
end

local function ExtendExperienceTooltip()
    if not GameTooltip or not GameTooltip:IsShown() then return end
    local current, maximum, percent, hours, rank = ns.GetRestedInfo()
    if maximum <= 0 then return end

    local poolLineFound = false
    local lineCount = GameTooltip:NumLines() or 0
    for i = 1, lineCount do
        local left = _G["GameTooltipTextLeft" .. i]
        if left and left:GetText() then
            local text = tostring(left:GetText())
            local lower = string.lower(text)
            if lower == "rested" then
                left:SetText("Rested XP")
            elseif lower:find("normal experience gained from monsters", 1, true) then
                left:SetText(string.format("%s / %s (%.0f%%)", Number(current), Number(maximum), percent))
                poolLineFound = true
            end
        end
    end

    -- If the client uses different wording, preserve its tooltip and add our
    -- information rather than risking removal of an unrelated line.
    if not poolLineFound then
        GameTooltip:AddLine(string.format("Rested XP: %s / %s (%.0f%%)", Number(current), Number(maximum), percent), 1, 1, 1)
    end
    GameTooltip:AddDoubleLine("Time to full (inn/city)", FormatDuration(hours), 0.75, 0.75, 0.75, 1, 1, 1)
    if rank and rank > 0 then
        GameTooltip:AddLine(string.format("Well Rested: %d/5", rank), 0.65, 0.65, 0.65)
    end
    GameTooltip:Show()
end

local function HookXPBar()
    local bars = {}
    if _G.MainMenuExpBar then bars[#bars + 1] = _G.MainMenuExpBar end
    if _G.MainMenuBarExpBar then bars[#bars + 1] = _G.MainMenuBarExpBar end
    local managerBar = _G.StatusTrackingBarManager and _G.StatusTrackingBarManager.bars and _G.StatusTrackingBarManager.bars[1]
    if managerBar then bars[#bars + 1] = managerBar end
    for _, bar in ipairs(bars) do
        if bar and bar.HookScript then
            bar:HookScript("OnEnter", function()
                -- Run after the Blizzard tooltip handler has populated GameTooltip.
                ExtendExperienceTooltip()
            end)
            return true
        end
    end
    return false
end

local hookFrame = CreateFrame("Frame")
hookFrame:RegisterEvent("PLAYER_LOGIN")
hookFrame:SetScript("OnEvent", function()
    HookXPBar()
end)
