local ADDON, ns = ...
local CATEGORIES = {
    { "world", "World kills" },
    { "dungeon", "Dungeon kills" },
    { "rested", "Rested bonus" },
    { "quest", "Quests" },
    { "dungeonquest", "Dungeon quests" },
    { "explore", "Exploration" },
    { "other", "Other / unidentified" },
}

local window, overviewButton, levelsButton, content, currentPage
-- Widgets are pooled and reused on every redraw. WoW never frees frames or
-- font strings, so creating new ones per refresh would leak memory.
local fontPool, fontUsed = {}, 0
local barPool, barUsed = {}, 0

local function Font(parent, size, template)
    fontUsed = fontUsed + 1
    local fs = fontPool[fontUsed]
    if not fs then
        fs = content:CreateFontString(nil, "OVERLAY")
        fontPool[fontUsed] = fs
    end
    fs:SetFontObject(template or "GameFontNormal")
    fs:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", size or 12, "")
    fs:ClearAllPoints()
    fs:SetJustifyH("LEFT")
    fs:SetText("")
    fs:Show()
    return fs
end

local function Bar(height)
    barUsed = barUsed + 1
    local bar = barPool[barUsed]
    if not bar then
        bar = CreateFrame("StatusBar", nil, content)
        bar:SetStatusBarTexture("Interface\\TARGETINGFRAME\\UI-StatusBar")
        bar.bg = bar:CreateTexture(nil, "BACKGROUND")
        bar.bg:SetAllPoints()
        bar.bg:SetColorTexture(0.12, 0.12, 0.12, 0.85)
        barPool[barUsed] = bar
    end
    bar:SetSize(350, height)
    bar:ClearAllPoints()
    bar:Show()
    return bar
end

local function ClearContent()
    for i = 1, fontUsed do fontPool[i]:Hide() end
    for i = 1, barUsed do barPool[i]:Hide() end
    fontUsed, barUsed = 0, 0
end

local function AddLine(y, left, right, header)
    local l = Font(content, header and 13 or 12, header and "GameFontHighlight" or "GameFontNormal")
    l:SetPoint("TOPLEFT", 14, y); l:SetText(left)
    local r = Font(content, header and 13 or 12, header and "GameFontHighlight" or "GameFontNormal")
    r:SetPoint("TOPRIGHT", -18, y); r:SetJustifyH("RIGHT"); r:SetText(right or "")
    return y - (header and 28 or 24)
end

local function FormatDuration(hours)
    hours = math.max(0, math.floor(hours + 0.5))
    local days = math.floor(hours / 24)
    local rem = hours % 24
    if days > 0 then return days .. "d " .. rem .. "h" end
    return rem .. "h"
end

local function CurrentRested()
    if ns.GetRestedInfo then
        local current, maximum = ns.GetRestedInfo()
        return current or 0, maximum or 0
    end
    return 0, 0
end

local function AddProgressBar(y, label, value, maximum, colour)
    local name = Font(content, 11, "GameFontNormal")
    name:SetPoint("TOPLEFT", 14, y)
    name:SetText(label)
    local amount = Font(content, 11, "GameFontHighlight")
    amount:SetPoint("TOPRIGHT", -16, y)
    amount:SetJustifyH("RIGHT")
    amount:SetText(ns.Num(value) .. " / " .. ns.Num(maximum))
    local bar = Bar(12)
    bar:SetPoint("TOPLEFT", 14, y - 17)
    bar:SetMinMaxValues(0, math.max(1, maximum))
    bar:SetValue(math.max(0, math.min(value, maximum)))
    bar:SetStatusBarColor(colour[1], colour[2], colour[3], 0.9)
    return y - 42
end

local function AddBreakdownBar(y, label, value, total, colour)
    local left = Font(content, 11, "GameFontNormal")
    left:SetPoint("TOPLEFT", 14, y)
    left:SetText(label)
    local right = Font(content, 11, "GameFontHighlight")
    right:SetPoint("TOPRIGHT", -16, y)
    right:SetJustifyH("RIGHT")
    right:SetText(ns.Num(value) .. "  " .. (total > 0 and (math.floor(value / total * 100 + 0.5) .. "%") or "0%"))
    local bar = Bar(9)
    bar:SetPoint("TOPLEFT", 14, y - 16)
    bar:SetMinMaxValues(0, math.max(1, total))
    bar:SetValue(math.max(0, value))
    bar:SetStatusBarColor(colour[1], colour[2], colour[3], 0.9)
    return y - 36
end

local function DrawOverview()
    ClearContent()
    local C = ns.char
    if not C then return end
    local y = -12
    y = AddLine(y, "Lifetime XP earned", ns.Num(C.total), true)
    y = AddLine(y, "Rested XP bonus earned", ns.Num(C.rested or 0))
    y = y - 8

    local rested, restedMax = CurrentRested()
    local percent = restedMax > 0 and (rested / restedMax * 100) or 0
    y = AddLine(y, "CURRENT RESTED XP", string.format("%.0f%%", percent), true)
    y = AddProgressBar(y, "Rested pool", rested, restedMax, { 0.1, 0.65, 0.95 })
    if restedMax > 0 then
        local _, _, _, remainingHours = ns.GetRestedInfo()
        y = AddLine(y, "To full (logged out at an inn/city)", FormatDuration(remainingHours or 0))
    else
        y = AddLine(y, "To full", "Unavailable at current level")
    end
    y = y - 8

    y = AddLine(y, "XP SOURCE BREAKDOWN", "XP / SHARE", true)
    local colours = {
        world = { 0.25, 0.72, 0.32 },
        dungeon = { 0.25, 0.55, 0.9 },
        rested = { 0.35, 0.85, 0.85 },
        quest = { 0.85, 0.68, 0.2 },
        dungeonquest = { 0.95, 0.5, 0.2 },
        explore = { 0.65, 0.48, 0.85 },
        other = { 0.55, 0.55, 0.55 },
    }
    local total = C.total or 0
    for _, item in ipairs(CATEGORIES) do
        local value = (C.cat and C.cat[item[1]]) or 0
        y = AddBreakdownBar(y, item[2], value, total, colours[item[1]])
    end

    y = y - 6
    local level = ns.level or C.level or 1
    local L = C.levels and C.levels[level]
    y = AddLine(y, "Current level: " .. level, L and ns.Num(L.xp) .. " XP tracked" or "0 XP tracked", true)
    y = AddLine(y, "Rested bonus earned this level", ns.Num(L and L.rested or 0))
    local note = Font(content, 10, "GameFontDisableSmall")
    note:SetPoint("TOPLEFT", 14, y - 2); note:SetPoint("RIGHT", content, "RIGHT", -14, 0)
    note:SetJustifyH("LEFT")
    note:SetText("Rested pool estimates assume offline time in an inn or capital city. Well Rested talent bonuses are included when detected.")
    content:SetHeight(math.max(700, -y + 70))
end

local function DrawLevels()
    ClearContent()
    local C = ns.char
    if not C then return end
    local y = -12
    y = AddLine(y, "LEVEL", "XP EARNED", true)
    local levels = {}
    for level, rec in pairs(C.levels or {}) do levels[#levels + 1] = { level = tonumber(level) or level, rec = rec } end
    table.sort(levels, function(a,b) return a.level > b.level end)
    if #levels == 0 then y = AddLine(y, "No level data yet", "") end
    for _, item in ipairs(levels) do
        local L = item.rec
        y = AddLine(y, "Level " .. tostring(item.level), ns.Num(L.xp or 0))
        for _, cat in ipairs(CATEGORIES) do
            local value = L.cat and L.cat[cat[1]] or 0
            if value > 0 then y = AddLine(y, "   " .. cat[2], ns.Num(value)) end
        end
        y = y - 6
    end
    content:SetHeight(math.max(700, -y + 30))
end

local function SelectPage(page)
    currentPage = page
    if page == "levels" then DrawLevels() else DrawOverview() end
    if overviewButton then
        PanelTemplates_SetTab(window, page == "overview" and 1 or 2)
    end
end

local function CreateWindow()
    if window then return end
    window = CreateFrame("Frame", "XPLedgerFrame", UIParent, "BasicFrameTemplateWithInset")
    window:SetSize(430, 430)
    window:SetPoint("CENTER")
    window:SetMovable(true); window:EnableMouse(true); window:RegisterForDrag("LeftButton")
    window:SetScript("OnDragStart", window.StartMoving); window:SetScript("OnDragStop", window.StopMovingOrSizing)
    window:SetClampedToScreen(true); window:Hide()
    -- The template's close button may call HideUIPanel, which ignores frames that are not
    -- registered UI panels on some clients, so hide the window directly.
    local close = window.CloseButton or _G["XPLedgerFrameCloseButton"]
    if close then
        close:SetScript("OnClick", function() window:Hide() end)
        close:SetFrameLevel(window:GetFrameLevel() + 10)
    end
    tinsert(UISpecialFrames, "XPLedgerFrame") -- Escape closes the window
    local version = ns.version
    if version and version ~= "dev" and not version:match("^v") then version = "v" .. version end
    window.TitleText:SetText(version and ("XP Ledger " .. version) or "XP Ledger")
    overviewButton = CreateFrame("Button", nil, window, "PanelTabButtonTemplate")
    overviewButton:SetID(1); overviewButton:SetText("Overview"); overviewButton:SetPoint("TOPLEFT", window, "BOTTOMLEFT", 10, 2)
    levelsButton = CreateFrame("Button", nil, window, "PanelTabButtonTemplate")
    levelsButton:SetID(2); levelsButton:SetText("By level"); levelsButton:SetPoint("LEFT", overviewButton, "RIGHT", -8, 0)
    PanelTemplates_SetNumTabs(window, 2); PanelTemplates_SetTab(window, 1)
    overviewButton:SetScript("OnClick", function() SelectPage("overview") end)
    levelsButton:SetScript("OnClick", function() SelectPage("levels") end)

    local scroll = CreateFrame("ScrollFrame", nil, window, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", window, "TOPLEFT", 8, -34)
    scroll:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -30, 8)
    content = CreateFrame("Frame", nil, scroll)
    content:SetSize(380, 700)
    scroll:SetScrollChild(content)
    window:SetScript("OnShow", function() SelectPage(currentPage or "overview") end)
end

function ns.Refresh()
    if not window or not window:IsShown() then return end
    SelectPage(currentPage or "overview")
end

function ns.ToggleWindow()
    CreateWindow()
    if window:IsShown() then window:Hide() else window:Show() end
end

SLASH_XPLEDGER1 = "/xpl"
SLASH_XPLEDGER2 = "/xpledger"
SlashCmdList.XPLEDGER = function(msg)
    msg = type(msg) == "string" and msg:lower():match("^%s*(.-)%s*$") or ""
    if msg == "quests" then
        if ns.PrintQuests then ns.PrintQuests() end
    elseif msg == "debug" then
        if ns.db then
            ns.db.debug = not ns.db.debug
            print("XP Ledger: debug output " .. (ns.db.debug and "on" or "off"))
        end
    else
        ns.ToggleWindow()
    end
end
