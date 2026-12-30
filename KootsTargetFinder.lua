-- Koot's Target Finder
-- Type a name, spam-click Find: the closest match is targeted and gets your
-- chosen marker. Clear removes the marker and resets everything.
-- The nearby list shows matches seen on nameplates (information only:
-- WoW: Forever does not let addons target one specific unit from a list).

local ADDON = "KootsTargetFinder"
local AUTHOR = "Kootenay Brown"
local VERSION = C_AddOns.GetAddOnMetadata(ADDON, "Version") or "?"

local MARKER_NAMES = { "Star", "Circle", "Diamond", "Triangle", "Moon", "Square", "Cross", "Skull" }
local DEFAULT_MARKER = 8 -- Skull
local MAX_ROWS, ROW_H = 25, 20
local LIST_TOP = 122   -- rows start below the header and the Name/Guild labels
local BOTTOM = 34      -- space for the status line
local INFO_H = 16      -- extra height of your target's row, for its info line
local DEFAULT_W, DEFAULT_H = 310, LIST_TOP + 4 * ROW_H + BOTTOM
local LOGO = "Interface\\AddOns\\KootsTargetFinder\\Logo"
local GOLD = { 0.90, 0.72, 0.30 }      -- borders, title, labels
local BG = { 0.07, 0.09, 0.13, 0.94 }  -- dark slate panel
local MAX_RECENT = 5
-- Found sounds, picked in Settings (the speaker on the title bar turns the sound on or off).
-- Sounds this client lacks are skipped.
local SOUNDS = {}
for _, s in ipairs({
    { name = "Raid warning", kit = SOUNDKIT.RAID_WARNING },
    { name = "Ready check", kit = SOUNDKIT.READY_CHECK },
    { name = "Alarm", kit = SOUNDKIT.ALARM_CLOCK_WARNING_3 },
}) do
    if s.kit then SOUNDS[#SOUNDS + 1] = s end
end

local db                         -- saved settings (KootsTargetFinderDB)
local charDB                     -- per-character settings: cast spell per spec (KootsTargetFinderCharDB)
local found = {}                 -- current matches: { unit, name, guild, guid, isPlayer }
local appliedKey                 -- search already applied (exact flag + text)
local pendingName                -- search typed during combat, applied after
local lastFoundGUID              -- last announced match (sound plays once per unit)
local markedGUID, markedIndex    -- unit Find marked, and with which marker (1-8)
local plateCount = 0             -- nameplates seen in the last scan
local infoText = ""              -- mob info for your target, drawn under its row
local infoNotes = ""             -- its notes (rank, skinning), on a second line when there are any

----------------------------------------------------------------------
-- Helpers
----------------------------------------------------------------------
local function Print(msg)
    print("|cff6fa8dcKoot's Target Finder:|r " .. msg)
end

local function Trim(s)
    return (s or ""):match("^%s*(.-)%s*$")
end

-- Midnight/Forever may hand addons "secret" values that can't be read
local function IsSecret(v)
    return issecretvalue and issecretvalue(v)
end

local function MarkerTexture(n)
    if n and n >= 1 and n <= 8 then return "Interface\\TargetingFrame\\UI-RaidTargetingIcon_" .. n end
    return "Interface\\Buttons\\UI-GroupLoot-Pass-Up" -- None
end

local function MarkerName(n)
    return (n and n > 0) and MARKER_NAMES[n] or "None"
end

local function TargetGUID()
    local g = UnitGUID("target")
    if g and not IsSecret(g) then return g end
end

----------------------------------------------------------------------
-- Window
----------------------------------------------------------------------
local f = CreateFrame("Frame", "KootsTargetFinderFrame", UIParent, "BackdropTemplate")
f:SetSize(DEFAULT_W, DEFAULT_H)
f:SetPoint("CENTER", UIParent, "CENTER", 0, 200)
f:SetClampedToScreen(true)
f:SetMovable(true)
f:EnableMouse(true)
f:RegisterForDrag("LeftButton")
-- Dark slate panel with a thin gold border (built-in textures only)
local PANEL = { bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 }
local panels = {}  -- every slate panel, so the opacity slider can reach them
local function PanelAlpha() return (db and db.bgAlpha) or BG[4] end
local function StylePanel(frame)
    panels[#panels + 1] = frame
    frame:SetBackdrop(PANEL)
    frame:SetBackdropColor(BG[1], BG[2], BG[3], PanelAlpha())
    frame:SetBackdropBorderColor(GOLD[1], GOLD[2], GOLD[3], 0.9)
    -- Drop-down lists stay solid whatever the opacity slider says, so what's under them can't show through
    if frame.solid then frame:SetBackdropColor(BG[1], BG[2], BG[3], 1) end
end
StylePanel(f)

local function SavePosition()
    local point, _, relPoint, x, y = f:GetPoint()
    db.pos = { point, relPoint, x, y }
end

f:SetScript("OnDragStart", function(self)
    if db.locked or InCombatLockdown() then return end
    self:StartMoving()
end)
f:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    SavePosition()
end)

local logo = f:CreateTexture(nil, "ARTWORK")
logo:SetSize(16, 16)
logo:SetPoint("TOPLEFT", 9, -7)
logo:SetTexture(LOGO)

local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
title:SetPoint("LEFT", logo, "RIGHT", 5, 0)
title:SetText("Koot's Target Finder")
title:SetTextColor(GOLD[1], GOLD[2], GOLD[3])

local divider = f:CreateTexture(nil, "ARTWORK")
divider:SetHeight(1)
divider:SetPoint("TOPLEFT", 8, -27)
divider:SetPoint("TOPRIGHT", -8, -27)
divider:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 0.5)

local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
close:SetPoint("TOPRIGHT", -2, -2)

local lockBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
lockBtn:SetSize(54, 18)
lockBtn:SetPoint("RIGHT", close, "LEFT", 0, 0)

-- Exact: lit gold when on, dim grey when off
local exactBtn = CreateFrame("Button", nil, f, "BackdropTemplate")
exactBtn:SetSize(40, 18)
exactBtn:SetPoint("RIGHT", lockBtn, "LEFT", -5, 0)
exactBtn:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
exactBtn.text = exactBtn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
exactBtn.text:SetPoint("CENTER")
exactBtn.text:SetText("Exact")
exactBtn:SetHighlightTexture("Interface\\Buttons\\WHITE8x8")
exactBtn:GetHighlightTexture():SetVertexColor(1, 1, 1, 0.08)

-- Speaker: the found sound on or off (which sound: Settings)
local speakerBtn = CreateFrame("Button", nil, f)
speakerBtn:SetSize(16, 16)
speakerBtn:SetPoint("RIGHT", exactBtn, "LEFT", -5, 0)
speakerBtn.icon = speakerBtn:CreateTexture(nil, "ARTWORK")
speakerBtn.icon:SetAllPoints()
speakerBtn:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
local soundBtn -- the Found sound button, in Settings (made there)

local edit = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
edit:SetHeight(20)
edit:SetPoint("TOPLEFT", 18, -32)
edit:SetPoint("TOPRIGHT", -14, -32)
edit:SetAutoFocus(false)
edit:SetTextInsets(0, 22, 0, 0) -- room for the recent-searches button
-- Faint hint inside the empty box; gone as soon as there is text
edit.hint = edit:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
edit.hint:SetPoint("LEFT", 2, 0)
edit.hint:SetText("Type a name or click a mob") -- shown and hidden in the box's OnTextChanged below

local recentBtn = CreateFrame("Button", nil, edit, "BackdropTemplate")
recentBtn:SetSize(20, 18)
recentBtn:SetPoint("RIGHT", edit, "RIGHT", 2, 0)
recentBtn:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
recentBtn:SetBackdropColor(0.20, 0.16, 0.06, 1)
recentBtn:SetBackdropBorderColor(GOLD[1], GOLD[2], GOLD[3], 1)
recentBtn.arrow = recentBtn:CreateTexture(nil, "ARTWORK")
recentBtn.arrow:SetSize(12, 12)
recentBtn.arrow:SetPoint("CENTER", 0, -1)
recentBtn.arrow:SetTexture("Interface\\Buttons\\Arrow-Down-Up")
recentBtn.arrow:SetVertexColor(GOLD[1], GOLD[2], GOLD[3])
recentBtn:SetHighlightTexture("Interface\\Buttons\\WHITE8x8")
recentBtn:GetHighlightTexture():SetVertexColor(1, 1, 1, 0.12)

-- Button row: [Find .......] [Clear] [marker]
-- Find and Clear are secure buttons: targeting and markers are protected
-- actions, so they run game commands (/target, /tm) from a macro.
local markerBtn = CreateFrame("Button", nil, f)
markerBtn:SetSize(24, 24)
markerBtn:SetPoint("TOPRIGHT", -12, -56)
markerBtn.icon = markerBtn:CreateTexture(nil, "ARTWORK")
markerBtn.icon:SetAllPoints()
markerBtn:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")

-- Cast toggle: your cast spell's icon. Click to turn casting on Find on or off.
local castBtn = CreateFrame("Button", nil, f, "BackdropTemplate")
castBtn:SetSize(24, 24)
castBtn:SetPoint("RIGHT", markerBtn, "LEFT", -4, 0)
castBtn:SetBackdrop({ edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
castBtn.icon = castBtn:CreateTexture(nil, "ARTWORK")
castBtn.icon:SetPoint("TOPLEFT", 1, -1)
castBtn.icon:SetPoint("BOTTOMRIGHT", -1, 1)
castBtn.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
castBtn:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")

local clearBtn = CreateFrame("Button", "KootsTargetFinderClearButton", f,
    "SecureActionButtonTemplate,UIPanelButtonTemplate")
clearBtn:SetSize(56, 24)
clearBtn:SetPoint("RIGHT", castBtn, "LEFT", -4, 0)
clearBtn:SetText("Clear")
clearBtn:RegisterForClicks("AnyUp", "AnyDown")
clearBtn:SetAttribute("type", "macro")
clearBtn:SetAttribute("macrotext", "/cleartarget")

local btn = CreateFrame("Button", "KootsTargetFinderFindButton", f,
    "SecureActionButtonTemplate,UIPanelButtonTemplate")
btn:SetHeight(24)
btn:SetPoint("TOPLEFT", 12, -56)
btn:SetPoint("RIGHT", clearBtn, "LEFT", -2, 0)
btn:SetText("Find")
-- Dim red cover, shown when the next press casts but the mob is out of range
btn.outOfRange = btn:CreateTexture(nil, "OVERLAY")
btn.outOfRange:SetPoint("TOPLEFT", 2, -2)
btn.outOfRange:SetPoint("BOTTOMRIGHT", -2, 2)
btn.outOfRange:SetColorTexture(0.55, 0, 0, 0.45)
btn.outOfRange:Hide()
btn:RegisterForClicks("AnyUp", "AnyDown")
btn:SetAttribute("type", "macro")

local listHeader = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
listHeader:SetPoint("TOPLEFT", 14, -88)
listHeader:SetPoint("TOPRIGHT", -14, -88)
listHeader:SetJustifyH("LEFT")
listHeader:SetTextColor(GOLD[1], GOLD[2], GOLD[3])

local colName = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
colName:SetPoint("TOPLEFT", 16, -(LIST_TOP - 16))
colName:SetText("Name")
colName:SetTextColor(0.6, 0.6, 0.6)
local colGuild = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
colGuild:SetText("Guild")
colGuild:SetTextColor(0.6, 0.6, 0.6)

-- List rows (display only)
local rows = {}
for i = 1, MAX_ROWS do
    local row = CreateFrame("Frame", nil, f)
    row:SetHeight(ROW_H)
    if i == 1 then -- each row hangs under the one above (your target's row is taller)
        row:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -LIST_TOP)
        row:SetPoint("TOPRIGHT", f, "TOPRIGHT", -12, -LIST_TOP)
    else
        row:SetPoint("TOPLEFT", rows[i - 1], "BOTTOMLEFT")
        row:SetPoint("TOPRIGHT", rows[i - 1], "BOTTOMRIGHT")
    end
    if i % 2 == 0 then -- faint stripe on every other row
        local stripe = row:CreateTexture(nil, "BACKGROUND", nil, -1)
        stripe:SetAllPoints()
        stripe:SetColorTexture(1, 1, 1, 0.03)
    end
    row.sel = row:CreateTexture(nil, "BACKGROUND") -- green bar for your target
    row.sel:SetAllPoints()
    row.sel:SetColorTexture(0.2, 0.8, 0.2, 0.22)
    row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.name:SetPoint("TOPLEFT", 4, -(ROW_H - 12) / 2)
    row.name:SetJustifyH("LEFT")
    row.name:SetWordWrap(false)
    row.guild = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    row.guild:SetPoint("LEFT", row.name, "RIGHT", 6, 0)
    row.guild:SetPoint("RIGHT", row, "RIGHT", -4, 0)
    row.guild:SetJustifyH("LEFT")
    row.guild:SetWordWrap(false)
    -- Mob info, shown under the name on your target's row only
    row.info = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    row.info:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -2)
    row.info:SetPoint("RIGHT", row, "RIGHT", -4, 0)
    row.info:SetJustifyH("LEFT")
    row.info:SetWordWrap(false)
    row.info:SetTextColor(0.65, 0.8, 0.95)
    -- Notes (rank, skinning) on their own line under it
    row.notes = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    row.notes:SetPoint("TOPLEFT", row.info, "BOTTOMLEFT", 0, -2)
    row.notes:SetPoint("RIGHT", row, "RIGHT", -4, 0)
    row.notes:SetJustifyH("LEFT")
    row.notes:SetWordWrap(false)
    row.notes:SetTextColor(0.65, 0.8, 0.95)
    row:Hide()
    rows[i] = row
end

-- Gear (bottom right): opens the settings panel
local gearBtn = CreateFrame("Button", nil, f)
gearBtn:SetSize(16, 16)
gearBtn:SetPoint("BOTTOMRIGHT", -24, 4)
gearBtn:SetNormalTexture("Interface\\AddOns\\KootsTargetFinder\\Gear")
gearBtn:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")

-- Quests (bottom right, left of the gear): opens the quest sidekick
local questBtn = CreateFrame("Button", nil, f)
questBtn:SetSize(16, 16)
questBtn:SetPoint("RIGHT", gearBtn, "LEFT", -4, 0)
questBtn:SetNormalTexture("Interface\\GossipFrame\\AvailableQuestIcon")
questBtn:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")

local status = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
status:SetPoint("BOTTOMLEFT", 12, 10)
status:SetPoint("BOTTOMRIGHT", -64, 10)
status:SetJustifyH("LEFT")
status:SetWordWrap(false)

local function SetStatus(text, r, g, b, big)
    status:SetFontObject(big and "GameFontNormalLarge" or "GameFontHighlightSmall")
    -- small messages may use 2 lines, so they stay readable in a narrow window
    status:SetWordWrap(not big)
    if status.SetMaxLines then status:SetMaxLines(big and 1 or 2) end
    status:SetText(text)
    status:SetTextColor(r or 1, g or 1, b or 1)
end

-- The window has a fixed size (1.30.1). Resize grips are on the Quests panel only (height),
-- with the left one mirrored so it can be reached at the right edge of the screen.
local function MirrorGrip(g)
    for _, t in ipairs({ g:GetNormalTexture(), g:GetHighlightTexture(), g:GetPushedTexture() }) do
        if t and t.SetTexCoord then t:SetTexCoord(1, 0, 0, 1) end
    end
end

----------------------------------------------------------------------
-- Matching
----------------------------------------------------------------------
-- Full name. Forever players have a first and last name, but UnitName may
-- return only the first, so try each name source and keep the longest.
local function FullName(unit)
    local ok, first, second = pcall(UnitName, unit)
    if not ok or not first or IsSecret(first) then return nil end
    if not UnitIsPlayer(unit) then return first end
    -- Keep the longest name that starts with the first name. Written out in full
    -- (no helper function) so each scan makes less throwaway memory.
    local best, n = first, #first
    if type(second) == "string" and second ~= "" and not IsSecret(second) then
        best = first .. " " .. second
    end
    local okG, g = pcall(GetUnitName, unit, true)
    if okG and type(g) == "string" and not IsSecret(g) and #g > #best and g:sub(1, n) == first then
        best = (g:gsub("%-", " "))
    end
    local okF, fn, fs = pcall(UnitFullName, unit)
    if okF and type(fn) == "string" and not IsSecret(fn) then
        if #fn > #best and fn:sub(1, n) == first then best = fn end
        if type(fs) == "string" and fs ~= "" and not IsSecret(fs) and #fn + 1 + #fs > #best
            and fn:sub(1, n) == first then
            best = fn .. " " .. fs
        end
    end
    return best
end

-- A unit matches when its name contains exactly what was typed
local function NameMatches(name)
    local want, have = db.name:lower(), name:lower()
    if db.exact then return have == want end
    return have:find(want, 1, true) ~= nil
end

-- Returns name, guild when the unit matches the current search
local function UnitMatches(unit)
    if not db.name or not UnitExists(unit) then return end
    local name = FullName(unit)
    if not name or not NameMatches(name) then return end
    local guild = UnitIsPlayer(unit) and GetGuildInfo(unit) or nil
    if IsSecret(guild) then guild = nil end
    return name, guild
end

----------------------------------------------------------------------
-- Quest objective -> mob
-- Objective text often isn't the mob's name: "Servants of Grol Freed" is
-- killed as "Servant of Grol". A quest click starts a quest hunt: the addon
-- looks at the mobs in view and searches the real name of the one that counts.
--   1. The mob's tooltip lists the objective (the game's own link), else
--   2. every word of the mob's name is in the objective (plurals allowed).
----------------------------------------------------------------------
local questHunt  -- { text = objective without the count, label = shown name, resolved, how }
local SetSearch  -- defined under Search
local QM = {}    -- quest matching helpers (one table: the file is near Lua's 200-locals limit)

-- A scroll list's bar (arrows and thumb) shows only when there is something to scroll.
function QM.AutoScrollBar(sf)
    local bar = rawget(sf, "ScrollBar") -- the template's parentKey (a field on the frame itself)
    if type(bar) ~= "table" then
        local name = sf.GetName and sf:GetName()
        bar = type(name) == "string" and _G[name .. "ScrollBar"] or nil
    end
    if type(bar) ~= "table" and sf.GetChildren then
        for _, c in ipairs({ sf:GetChildren() }) do
            if c.GetObjectType and c:GetObjectType() == "Slider" then bar = c break end
        end
    end
    if type(bar) ~= "table" or type(bar.SetShown) ~= "function" then return end
    local function check()
        local r = tonumber(sf:GetVerticalScrollRange()) or 0
        bar:SetShown(r > 1)
        if r <= 1 and (tonumber(sf:GetVerticalScroll()) or 0) > 0 then sf:SetVerticalScroll(0) end
    end
    sf:HookScript("OnScrollRangeChanged", check)
    sf:HookScript("OnSizeChanged", check)
    sf:HookScript("OnShow", check)
    check()
end

-- Lowercase, no counts, no brackets or dashes, single spaces
function QM.Norm(s)
    s = s:lower():gsub("%d+%s*/%s*%d+", " "):gsub("[%(%)%[%]:%-]", " ")
    return Trim(s:gsub("%s+", " "))
end

function QM.Words(s)
    local list = {}
    for w in s:lower():gmatch("[^%s,:;%.!%?%(%)%[%]]+") do list[#list + 1] = w end
    return list
end

-- Same word, allowing the plural forms quests use
function QM.SameWord(a, b)
    if a == b then return true end
    if #a > #b then a, b = b, a end -- a: the shorter one
    if b == a .. "s" or b == a .. "es" then return true end
    if a:sub(-1) == "y" and b == a:sub(1, -2) .. "ies" then return true end
    if a:sub(-1) == "f" and b == a:sub(1, -2) .. "ves" then return true end
    if a:sub(-2) == "fe" and b == a:sub(1, -3) .. "ves" then return true end
    if #a == #b and a:sub(-3) == "man" and b == a:sub(1, -4) .. "men" then return true end
    if #a == #b and b:sub(-3) == "man" and a == b:sub(1, -4) .. "men" then return true end
    return false
end

-- How many words of the mob's name are all found in the objective (nil = not all)
function QM.NameFits(name, objective)
    local nameWords, objWords = QM.Words(name), QM.Words(objective)
    if #nameWords == 0 or (#nameWords == 1 and #nameWords[1] <= 3) then return nil end
    for _, nw in ipairs(nameWords) do
        local hit = false
        for _, ow in ipairs(objWords) do
            if QM.SameWord(nw, ow) then hit = true break end
        end
        if not hit then return nil end
    end
    return #nameWords
end

-- "Ataeric's Staff" -> "Ataeric": an item named after its owner drops from a mob with that name
function QM.Possessive(text)
    local w = QM.ObjectiveText(text):match("^(%a[%a%-]*)'s%s")
    if w and #w >= 4 then return w end
end
-- Same word, or (5+ letters) the same letters in another order or one letter off:
-- the quest log can misspell an owner ("Corma's Heart" drops from Comar Villard)
function QM.NearWord(a, b)
    if a == b then return true end
    if #a < 5 or #b < 5 or math.abs(#a - #b) > 1 then return false end -- short names: exact only ("Bear" is not "Boar")
    if #a == #b then
        local x, y = {}, {}
        for i = 1, #a do x[i], y[i] = a:sub(i, i), b:sub(i, i) end
        table.sort(x) table.sort(y)
        if table.concat(x) == table.concat(y) then return true end -- same letters
        local diff = 0
        for i = 1, #a do if a:sub(i, i) ~= b:sub(i, i) then diff = diff + 1 end end
        return diff == 1 -- one letter changed
    end
    if #a > #b then a, b = b, a end -- one letter added: b is a with one more letter
    for i = 1, #b do if b:sub(1, i - 1) .. b:sub(i + 1) == a then return true end end
    return false
end
function QM.HasWord(name, word) -- 2 = exact word, 1 = near (misspelled), nil = no
    word = word:lower()
    local best
    for _, w in ipairs(QM.Words(name)) do
        if w == word then return 2 end
        if QM.NearWord(w, word) then best = 1 end
    end
    return best
end

-- Does the unit's tooltip list this objective (a quest line under its name)?
function QM.TooltipHas(unit, objective)
    if not C_TooltipInfo or not C_TooltipInfo.GetUnit then return false end
    local ok, data = pcall(C_TooltipInfo.GetUnit, unit)
    if not ok or type(data) ~= "table" or type(data.lines) ~= "table" then return false end
    local want = QM.Norm(objective)
    if want == "" then return false end
    for i = 2, #data.lines do -- line 1 is the mob's name
        local t = data.lines[i] and data.lines[i].leftText
        if type(t) == "string" and not IsSecret(t) and QM.Norm(t) == want then return true end
    end
    return false
end

-- The real name of a mob in view that counts for the hunt, and how it was found.
-- Each mob's tooltip is read once per hunt (hunt.checked), not on every re-check.
function QM.Resolve(hunt)
    local bestName, bestScore = nil, 0
    hunt.checked = hunt.checked or {}
    local function check(unit)
        if not UnitExists(unit) or UnitIsPlayer(unit) or UnitIsDead(unit) then return end
        local name = FullName(unit)
        if not name then return end
        local guid = UnitGUID(unit)
        if IsSecret(guid) then guid = nil end
        if not (guid and hunt.checked[guid]) then
            if guid then hunt.checked[guid] = true end
            if QM.TooltipHas(unit, hunt.text) then return name end
        end
        local score = QM.NameFits(name, hunt.text)
        local own = hunt.owner and QM.HasWord(name, hunt.owner) -- "Thule's Head": Thule Ravenclaw
        if own then score = math.max(score or 0, own == 2 and 50 or 40) end -- an exact name beats a near one
        if score and score > bestScore then bestName, bestScore = name, score end
    end
    for i = 1, 40 do
        local name = check("nameplate" .. i)
        if name then return name, "quest" end
    end
    local name = check("target")
    if name then return name, "quest" end
    if bestName then return bestName, "name" end
end

----------------------------------------------------------------------
-- Markers
-- SetRaidTarget is protected in Midnight/Forever, so markers are placed and
-- removed with /tm inside the secure Find and Clear macros. /tm toggles: the
-- same marker on a unit that already has it takes it off. Forever can also
-- hide a mob's marker from addons, so the addon remembers what Find placed.
----------------------------------------------------------------------
local function TargetMarkerIndex()
    if not UnitExists("target") then return nil end
    local g = TargetGUID()
    if UnitIsDead("target") then -- markers come off on death
        if g and markedGUID == g then markedGUID, markedIndex = nil, nil end
        return nil
    end
    local ok, idx = pcall(GetRaidTargetIndex, "target")
    if ok and not IsSecret(idx) then
        if idx and idx > 0 then
            if g then markedGUID, markedIndex = g, idx end
            return idx
        end
        if g and markedGUID == g then markedGUID, markedIndex = nil, nil end
        return nil
    end
    if g and markedGUID == g then return markedIndex end -- game won't say: use memory
end

local function UnitHasMarker(unit)
    if db.marker == 0 or UnitIsDead(unit) then return false end
    local ok, idx = pcall(GetRaidTargetIndex, unit)
    return ok and not IsSecret(idx) and idx == db.marker
end

-- Blizzard's target portrait keeps the marker after the mob dies (WoW sends
-- no marker update on death). Find that icon once and hide it on dead targets.
local portraitIcon
local function FindRaidIcon(frame, depth)
    if not frame or depth > 6 then return nil end
    if frame.RaidTargetIcon then return frame.RaidTargetIcon end
    local ok, kids = pcall(function() return { frame:GetChildren() } end)
    if not ok then return nil end
    for _, child in ipairs(kids) do
        local icon = FindRaidIcon(child, depth + 1)
        if icon then return icon end
    end
end
local function HideDeadPortraitMarker()
    if not UnitExists("target") or not UnitIsDead("target") then return end
    portraitIcon = portraitIcon or FindRaidIcon(TargetFrame, 0)
    if portraitIcon and portraitIcon:IsShown() then pcall(portraitIcon.Hide, portraitIcon) end
end

----------------------------------------------------------------------
-- Cast spell (per character, per spec)
----------------------------------------------------------------------
local function SpecKey()
    local ok, spec = pcall(GetSpecialization)
    if ok and spec and not IsSecret(spec) then return "spec" .. spec end
    return "default" -- no specs on this client
end

local function CastSpellName()
    local name = charDB and charDB.spells and charDB.spells[SpecKey()]
    return name or nil -- false = None
end

local function CastOnFind()
    return charDB and charDB.castOnFind ~= false
end

-- Pet opener: the cast press can send your pet in instead of casting your own spell,
-- with one of the pet's abilities. Stored as the cast spell "@pet"; the ability is
-- remembered per pet type (Imp, Voidwalker, Wolf...), so swapping pets switches it.
local PET = { MARK = "@pet", ATTACK_ICON = "Interface\\Icons\\Ability_GhoulFrenzy" }
function PET.Key() -- the pet out now: its family, else its name
    if not UnitExists("pet") then return nil end
    local okF, fam = pcall(UnitCreatureFamily or UnitName, "pet")
    if not okF then fam = nil end
    if type(fam) ~= "string" or IsSecret(fam) or fam == "" then fam = UnitName("pet") end
    if type(fam) ~= "string" or IsSecret(fam) or fam == "" then return nil end
    return fam
end
function PET.Abilities() -- the pet's own spells on its action bar (not Attack, Follow, Stay...)
    local list = {}
    if not UnitExists("pet") or not GetPetActionInfo then return list end
    for i = 1, (NUM_PET_ACTION_SLOTS or 10) do
        local ok, name, icon, isToken = pcall(GetPetActionInfo, i)
        if ok and type(name) == "string" and not isToken and not IsSecret(name) and name ~= "" then
            list[#list + 1] = { name = name, icon = icon }
        end
    end
    return list
end
function PET.Choice() -- ability for the pet out now; nil = attack only
    local key = PET.Key()
    local c = key and charDB and charDB.petSpells and charDB.petSpells[key]
    return c or nil
end

----------------------------------------------------------------------
-- Find and Clear macros (rebuilt out of combat whenever things change)
----------------------------------------------------------------------
-- What Find passes to /target. /target only matches the start of a name
-- ("Dread" finds Dread Swoop, "swoop" doesn't), so when the list sees a match
-- whose name doesn't start with the typed text, use its full name instead.
-- Players: first name, the only name /target matches in Forever.
local function TargetTerm()
    local typed = db.name
    if db.exact or #found == 0 then return typed end
    local t = typed:lower()
    for _, m in ipairs(found) do
        if m.name:lower():sub(1, #t) == t then return typed end
    end
    local m = found[1]
    return m.isPlayer and (m.name:match("^(%S+)") or m.name) or m.name
end

-- Find/Mark: a target you pick yourself after the last search (guid). Find marks it and
-- makes its name the search. Typing a new search drops the pick, so Find searches again.
local pick = { guid = nil, findAt = 0, mark = false, adopt = false }

local function UpdateMacros()
    if InCombatLockdown() or not db then return end
    local idx = TargetMarkerIndex()

    -- Your own pick, alive, not already what the search finds: Find marks it
    local tg = TargetGUID()
    pick.mark = (pick.guid ~= nil and tg == pick.guid and not UnitIsDead("target")
        and UnitMatches("target") == nil) and true or false

    -- Find: [take marker off a non-matching old target] /cleartarget /target <term> [/tm marker]
    -- Once your target matches and wears your marker, Find casts your spell instead.
    local label = "Find"
    if pick.mark then
        label = "Mark"
        local macro = db.marker > 0 and ("/tm [exists] !" .. db.marker) or "/stopmacro" -- !: add only
        if db.pingOnFind then macro = macro .. "\n/ping [@target,exists,nodead] attack" end
        if btn:GetAttribute("macrotext") ~= macro then btn:SetAttribute("macrotext", macro) end
    elseif db.name then
        local macro
        local targetMatches = UnitMatches("target") ~= nil
        local marked = db.marker == 0 or idx == db.marker
        local spell = CastSpellName()
        local okA, hostile = pcall(UnitCanAttack, "player", "target")
        hostile = okA and hostile and not IsSecret(hostile) and not UnitIsDead("target")
        local petMode = spell == PET.MARK
        if spell and (not petMode or UnitExists("pet")) and CastOnFind() and targetMatches and marked and hostile then
            if petMode then -- the pet's ability first, then the attack order last, so it stays and fights
                local c = PET.Choice()                       -- (an ability cast after /petattack replaces the attack order)
                macro = (c and ("/cast [@target,harm,nodead] " .. c .. "\n") or "") .. "/petattack [@target,harm,nodead]"
                label = c and ("Pet: Attack + " .. c) or "Pet: Attack"
            else
                macro = "/cast [@target,harm,nodead] " .. spell
                label = "Cast " .. spell
            end
        else
            macro = "/cleartarget\n" .. (db.exact and "/targetexact " or "/target ") .. TargetTerm()
            if idx and not targetMatches then
                macro = "/tm " .. idx .. "\n" .. macro
            end
            if db.marker > 0 and not (idx == db.marker and targetMatches) then
                -- [exists]: no error on a miss. !: add only, so a mob already wearing it keeps it
                -- (a plain /tm switches it off when Find lands on the same marked mob again)
                macro = macro .. "\n/tm [exists] !" .. db.marker
            end
            -- Ping on Find: only on the press that finds it (not on every spam), live mobs only
            if db.pingOnFind and not targetMatches then
                macro = macro .. "\n/ping [@target,exists,nodead] attack"
            end
        end
        if btn:GetAttribute("macrotext") ~= macro then btn:SetAttribute("macrotext", macro) end
    elseif btn:GetAttribute("macrotext") then
        btn:SetAttribute("macrotext", nil)
    end
    if btn:GetText() ~= label then btn:SetText(label) end -- shows what the next press does

    -- Clear: take your marker off wherever it is, then /cleartarget. A marker is on one unit
    -- at a time, so "/tm [@player] !N" pulls it onto you (your selection doesn't change)
    -- and "/tm [@player] N" switches it off you. Covers your marker, the one Find last
    -- placed and the one on your target.
    local clear, done = "", {}
    for _, n in ipairs({ db.marker, markedIndex, idx }) do
        if n and n > 0 and not done[n] then
            done[n] = true
            clear = clear .. "/tm [@player] !" .. n .. "\n/tm [@player] " .. n .. "\n"
        end
    end
    clear = clear .. "/cleartarget"
    if clearBtn:GetAttribute("macrotext") ~= clear then clearBtn:SetAttribute("macrotext", clear) end
end

----------------------------------------------------------------------
-- Nearby list
----------------------------------------------------------------------
local function VisibleRowCount(withInfo)
    local n = math.floor((f:GetHeight() - LIST_TOP - BOTTOM - (withInfo and INFO_H * (infoNotes ~= "" and 2 or 1) or 0)) / ROW_H)
    return math.max(0, math.min(n, MAX_ROWS))
end

-- Are nameplates switched on in the game's settings (enemy or friendly)?
local function NameplatesOn()
    if not GetCVar then return false end
    return GetCVar("nameplateShowEnemies") == "1" or GetCVar("nameplateShowFriends") == "1"
end

local function DrawList(plateCount)
    local targetGUID = TargetGUID()
    local hasTargetRow = false
    for _, m in ipairs(found) do
        if targetGUID and m.guid == targetGUID then hasTargetRow = true end
    end
    local showInfo = hasTargetRow and infoText ~= ""
    local shown = math.min(#found, VisibleRowCount(showInfo))
    local nameW, anyGuild = 0, false
    for i = 1, MAX_ROWS do
        local row, m = rows[i], found[i]
        if m and i <= shown then
            local isTarget = targetGUID ~= nil and m.guid == targetGUID
            local label = m.name
            local marked = UnitHasMarker(m.unit) or (isTarget and TargetMarkerIndex() == db.marker)
            if marked and db.marker > 0 then label = label .. " |T" .. MarkerTexture(db.marker) .. ":14|t" end
            if isTarget then label = label .. " (target)" end
            -- "near" = within about 28 yards; skipped quietly if the game won't say
            local okD, near = pcall(CheckInteractDistance, m.unit, 4)
            if okD and near and not IsSecret(near) then label = label .. " |cff8fd18f(near)|r" end
            row.name:SetWidth(0) -- unconstrained, so it can be measured
            row.name:SetText(label)
            row.name:SetTextColor(isTarget and 0.3 or 1, 1, isTarget and 0.3 or 1)
            row.sel:SetShown(isTarget)
            local withInfo = isTarget and showInfo
            row.info:SetText(withInfo and infoText or "")
            row.info:SetShown(withInfo)
            row.notes:SetText(withInfo and infoNotes or "")
            row.notes:SetShown(withInfo and infoNotes ~= "")
            row:SetHeight(withInfo and (ROW_H + INFO_H * (infoNotes ~= "" and 2 or 1)) or ROW_H)
            row.guild:SetText(m.guild and ("<" .. m.guild .. ">") or "")
            if m.guild then anyGuild = true end
            local fs = row.name
            nameW = math.max(nameW, fs.GetUnboundedStringWidth and fs:GetUnboundedStringWidth() or fs:GetStringWidth())
            row:Show()
        else
            row:Hide()
        end
    end
    -- Name column as wide as the longest name; guilds line up right after it
    for i = 1, shown do rows[i].name:SetWidth(nameW + 2) end
    colName:SetShown(shown > 0)
    colGuild:ClearAllPoints()
    colGuild:SetPoint("TOPLEFT", f, "TOPLEFT", 12 + 4 + nameW + 2 + 6, -(LIST_TOP - 16))
    colGuild:SetShown(shown > 0 and anyGuild)

    if not db.name then
        listHeader:SetText("Nearby:")
    elseif plateCount == 0 then
        local lead = NameplatesOn() and "No mobs in view" or "Nameplates off"
        listHeader:SetText(#found > 0 and (lead .. ": showing your target only")
            or (lead .. ": list shows your target after Find"))
    elseif #found == 0 then
        listHeader:SetText("Nearby: no matches on nameplates")
    elseif #found > shown then
        listHeader:SetText(("Nearby: %d (showing %d, drag corner for more)"):format(#found, shown))
    else
        listHeader:SetText(("Nearby: %d (green = your target)"):format(#found))
    end
end

-- Sort by name, then by unit ID so same-name units keep their order
local function ByName(a, b)
    if a.name ~= b.name then return a.name < b.name end
    return (a.guid or a.unit) < (b.guid or b.unit)
end

-- Scan nameplates and your target for matches, redraw, rebuild the macros.
-- Out of combat only: NPC names are hidden from addons during combat.
local spare = {} -- reused result tables, so the scan makes no new garbage
local function Entry(unit, name, guild, guid, isPlayer)
    local e = table.remove(spare) or {}
    e.unit, e.name, e.guild, e.guid, e.isPlayer = unit, name, guild, guid, isPlayer
    return e
end
local function Refresh()
    if not db or InCombatLockdown() then return end
    -- closed window with no search: nothing to show and nothing for Find to do, so no scan.
    -- (With a search, the scan still runs: a keybound Find works with the window closed.)
    if not db.name and not f:IsShown() then UpdateMacros() return end -- (Mark still works keybound)
    -- Quest hunt not matched to a mob yet: once one that counts is in view, search its real name.
    -- Looked for at most once a second (the click itself looks right away).
    if questHunt and not questHunt.resolved and GetTime() >= (questHunt.nextAt or 0) then
        questHunt.nextAt = GetTime() + 1
        local name, how = QM.Resolve(questHunt)
        if name then
            questHunt.resolved, questHunt.how = name, how
            if name ~= db.name then SetSearch(name, nil, true) return end -- SetSearch refreshes
        end
    end
    for i = #found, 1, -1 do spare[#spare + 1] = found[i]; found[i] = nil end
    plateCount = 0
    if db.name then
        local targetGUID = TargetGUID()
        local hasTarget = false
        for i = 1, 40 do
            local unit = "nameplate" .. i
            if UnitExists(unit) then
                plateCount = plateCount + 1
                local name, guild = UnitMatches(unit)
                if name then
                    local guid = UnitGUID(unit)
                    if IsSecret(guid) then guid = nil end
                    if guid and guid == targetGUID then hasTarget = true end
                    found[#found + 1] = Entry(unit, name, guild, guid, UnitIsPlayer(unit))
                end
            end
        end
        -- Your target always shows when it matches, even with nameplates off
        if not hasTarget then
            local name, guild = UnitMatches("target")
            if name then
                found[#found + 1] = Entry("target", name, guild, targetGUID, UnitIsPlayer("target"))
            end
        end
        table.sort(found, ByName)
    end
    if f:IsShown() then DrawList(plateCount) end
    UpdateMacros()
end

local refreshQueued = false
local function QueueRefresh()
    if refreshQueued then return end
    refreshQueued = true
    C_Timer.After(0.1, function()
        refreshQueued = false
        Refresh()
    end)
end

----------------------------------------------------------------------
-- Mob info line (your current target, out of combat)
----------------------------------------------------------------------
local RANKS = { elite = "Elite", rare = "Rare", rareelite = "Rare Elite", worldboss = "Boss" }
local CASTER_CLASSES = { MAGE = true, PRIEST = true, WARLOCK = true, SHAMAN = true, DRUID = true, EVOKER = true }
local SKIN_TYPES = { Beast = true, Dragonkin = true }

local function Safe(fn, ...)
    local ok, v = pcall(fn, ...)
    if ok and not IsSecret(v) then return v end
end

-- Dead target: does the game's own tooltip say it can be skinned?
local function CorpseSkinnable()
    if not C_TooltipInfo or not UNIT_SKINNABLE_LEATHER then return nil end
    local ok, data = pcall(C_TooltipInfo.GetUnit, "target")
    if not ok or not data or not data.lines then return nil end
    for _, line in ipairs(data.lines) do
        local t = line.leftText
        if type(t) == "string" and not IsSecret(t) and t == UNIT_SKINNABLE_LEATHER then return true end
    end
    return false
end

local function UpdateInfo() -- builds infoText for the target's row
    if InCombatLockdown() then return end -- most of this is hidden in combat
    if not UnitExists("target") then infoText, infoNotes = "", "" return end
    local parts, notes = {}, {} -- line 1: level, type, Melee or Caster; line 2: notes (rank, skinning)
    local level = Safe(UnitLevel, "target")
    if level then parts[#parts + 1] = (level < 0) and "Level ??" or ("Level " .. level) end
    if UnitIsPlayer("target") then
        local okC, className = pcall(UnitClass, "target")
        if okC and className and not IsSecret(className) then parts[#parts + 1] = className end
        parts[#parts + 1] = "Player"
    else
        local rank = RANKS[Safe(UnitClassification, "target") or ""]
        if rank then notes[#notes + 1] = rank end
        local ctype = Safe(UnitCreatureType, "target")
        if ctype then parts[#parts + 1] = ctype end
        -- Melee or caster: a mana user or a caster class is almost always a caster
        local okC, _, classFile = pcall(UnitClass, "target")
        local power = Safe(UnitPowerType, "target")
        local caster = (power == 0) or (okC and classFile and not IsSecret(classFile) and CASTER_CLASSES[classFile])
        parts[#parts + 1] = caster and "Caster" or "Melee"
        if UnitIsDead("target") then
            local skin = CorpseSkinnable()
            if skin then notes[#notes + 1] = "Skinnable" end
        elseif ctype and SKIN_TYPES[ctype] then
            notes[#notes + 1] = "Possibly skinnable"
        end
    end
    infoText = table.concat(parts, "  ·  ")
    infoNotes = table.concat(notes, "  ·  ")
end

----------------------------------------------------------------------
-- Found flash, sound and recent searches
----------------------------------------------------------------------
local flashID = 0
local function FlashFound()
    flashID = flashID + 1
    local id, pulses = flashID, 0
    local function pulse()
        if id ~= flashID then return end -- a newer flash took over
        pulses = pulses + 1
        local on = pulses % 2 == 1
        if on then f:SetBackdropBorderColor(0.3, 1, 0.3, 1) else f:SetBackdropBorderColor(GOLD[1], GOLD[2], GOLD[3], 0.9) end
        if pulses < 4 then C_Timer.After(0.18, pulse) end
    end
    pulse()
end

local function CurrentSound()
    if db.sound and not SOUNDS[db.sound] then -- before 1.30.1 "Off" was a fourth choice
        db.soundOff, db.sound = true, 1
    end
    return SOUNDS[db.sound or 1]
end

local function PlayFoundSound(preview) -- preview: play it even when the sound is off
    local s = CurrentSound()
    if s and s.kit and (preview or not db.soundOff) then PlaySound(s.kit) end
end

local function ApplySound()
    CurrentSound()
    speakerBtn.icon:SetTexture("Interface\\AddOns\\KootsTargetFinder\\" .. (db.soundOff and "Muted" or "Speaker"))
    if soundBtn then soundBtn:SetText(CurrentSound().name) end
end

speakerBtn:SetScript("OnClick", function() -- one click: on or off
    db.soundOff = not db.soundOff or nil
    ApplySound()
    PlayFoundSound()
end)
speakerBtn:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:AddLine("Found sound: " .. (db.soundOff and "off" or CurrentSound().name))
    GameTooltip:AddLine("Click to turn it " .. (db.soundOff and "on" or "off") .. ". Pick the sound in Settings.", 0.8, 0.8, 0.8)
    GameTooltip:Show()
end)
speakerBtn:SetScript("OnLeave", GameTooltip_Hide)

-- Remember searches that found something (newest first, max 5)
local function AddRecent(text)
    db.recent = db.recent or {}
    for i = #db.recent, 1, -1 do
        if db.recent[i]:lower() == text:lower() then table.remove(db.recent, i) end
    end
    table.insert(db.recent, 1, text)
    while #db.recent > MAX_RECENT do table.remove(db.recent) end
end

----------------------------------------------------------------------
-- Search
----------------------------------------------------------------------
-- keepHunt: the search comes from a quest hunt (anything else ends the hunt)
function SetSearch(text, fromBox, keepHunt)
    text = Trim(text)
    if text == "" then return end
    if not keepHunt then questHunt = nil end
    pick.guid = nil -- a new search: Find searches, even with something targeted
    pick.adopted, pick.clearAfterCombat, pick.sameTarget = nil, nil, nil -- (Mark sets its mob again right after)
    pick.found, pick.foundSame, pick.killed = nil, nil, nil
    local key = tostring(db.exact) .. "|" .. text
    if key == appliedKey then return end
    if InCombatLockdown() then
        if pendingName ~= text and not fromBox then
            Print("In combat. Search will switch to '" .. text .. "' when combat ends.")
        end
        pendingName = text
        SetStatus("Combat: '" .. text .. "' starts after combat", 1, 0.5, 0.2)
        return
    end
    pendingName = nil
    appliedKey = key
    lastFoundGUID = nil
    db.name = text
    if not fromBox then edit:SetText(text) end
    if questHunt and questHunt.item and not questHunt.resolved and not questHunt.owner then
        SetStatus("Looking for the mob that drops " .. questHunt.item, 1, 0.82, 0) -- not trying to target the item
    else
        SetStatus("Searching: " .. text .. (db.exact and " (exact)" or ""), 1, 0.82, 0)
    end
    Refresh()
end

-- Announce when your target matches (any way you got it)
local function CheckTarget()
    if not db.name or InCombatLockdown() or not UnitExists("target") then return end
    if UnitIsDead("target") then return end -- a kill gets its own message (pick.CheckKilled)
    local name = UnitMatches("target")
    if not name then return end
    local guid = TargetGUID()
    pick.found, pick.foundSame = guid or true, true -- watched for the kill (true: ID hidden)
    if guid ~= lastFoundGUID then
        lastFoundGUID = guid
        PlayFoundSound()
        FlashFound()
        AddRecent(db.name)
    end
    SetStatus("FOUND: " .. name, 0.3, 1, 0.3, true)
end

-- The search follows the box as you type
edit:SetScript("OnTextChanged", function(self, userInput)
    self.hint:SetShown(self:GetText() == "")
    if userInput then SetSearch(self:GetText(), true) end
end)
edit:SetScript("OnEnterPressed", function(self)
    SetSearch(self:GetText(), true)
    self:ClearFocus()
end)
-- (Escape in the search box: set under the recent-searches list)
edit:SetScript("OnEditFocusLost", function(self) SetSearch(self:GetText(), true) end)

-- Recent searches: arrow in the search box opens the last 5 searches that found something
local recent = CreateFrame("Frame", "KootsTargetFinderRecentList", f, "BackdropTemplate")
recent:SetPoint("TOPLEFT", edit, "BOTTOMLEFT", -6, -2)
recent:SetPoint("TOPRIGHT", edit, "BOTTOMRIGHT", 2, -2)
recent:SetFrameStrata("DIALOG")
recent.solid = true
StylePanel(recent)
recent:Hide()
if UISpecialFrames then table.insert(UISpecialFrames, "KootsTargetFinderRecentList") end -- Escape closes it
edit:SetScript("OnEscapePressed", function(self) recent:Hide() self:ClearFocus() end)
local recentRows = {}
for i = 1, MAX_RECENT + 1 do -- last row: "Clear history"
    local b = CreateFrame("Button", nil, recent)
    b:SetHeight(18)
    b:SetPoint("TOPLEFT", 4, -4 - (i - 1) * 18)
    b:SetPoint("TOPRIGHT", -4, -4 - (i - 1) * 18)
    b:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.text:SetPoint("LEFT", 4, 0)
    recentRows[i] = b
end

local function ShowRecent()
    local list = db.recent or {}
    if #list == 0 then Print("No recent searches yet.") return end
    for i, b in ipairs(recentRows) do
        if i <= #list then
            b.text:SetText(list[i])
            b.text:SetTextColor(1, 1, 1)
            b:SetScript("OnClick", function()
                recent:Hide()
                SetSearch(list[i])
            end)
            b:Show()
        elseif i == #list + 1 then
            b.text:SetText("Clear history")
            b.text:SetTextColor(0.6, 0.6, 0.6)
            b:SetScript("OnClick", function()
                recent:Hide()
                db.recent = {}
            end)
            b:Show()
        else
            b:Hide()
        end
    end
    recent:SetHeight((#list + 1) * 18 + 8)
    recent:Show()
end
recentBtn:SetScript("OnClick", function()
    if recent:IsShown() then recent:Hide() else ShowRecent() end
end)
recentBtn:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:AddLine("Recent searches")
    GameTooltip:Show()
end)
recentBtn:SetScript("OnLeave", GameTooltip_Hide)

-- Find: note which marker the macro places/removes, then update memory
-- (Secure buttons fire on mouse down and up; findBusy makes one click count once.)
local findPlaced, findRemoved, findBusy
btn:HookScript("PreClick", function(self)
    pick.findAt = GetTime() -- target changes from this press aren't your own pick
    if findBusy then return end
    pick.adopt = pick.mark
    local m = self:GetAttribute("macrotext") or ""
    findPlaced = tonumber(m:match("/tm %[exists%] !?(%d)"))
    findRemoved = m:match("^/tm %d") ~= nil
end)
btn:HookScript("PostClick", function()
    if findBusy then return end
    findBusy = true
    C_Timer.After(0.05, function()
        findBusy = nil
        if findRemoved then markedGUID, markedIndex = nil, nil end
        local g = TargetGUID()
        if findPlaced and g and not UnitIsDead("target") then
            markedGUID, markedIndex = g, findPlaced
        end
        findPlaced, findRemoved = nil, nil
        -- Mark press: your pick's name becomes the search (players too)
        if pick.adopt then
            pick.adopt = false
            local name = UnitExists("target") and FullName("target")
            if name then
                SetSearch(name)
                pick.adopted = TargetGUID() or true -- a mob you picked yourself: the search clears when it dies (true: ID hidden)
                pick.sameTarget = true      -- still targeted (in combat the game can hide its ID)
                CheckTarget()
            end
        end
        if db.name and not UnitExists("target") then
            if plateCount == 0 and not db.exact then
                -- /target only matches the start of a name; without nameplates
                -- the addon can't look up the full name for it
                if NameplatesOn() then
                    SetStatus("Not found: " .. db.name .. ". No mobs in view: move closer, or type the start of the name.", 0.8, 0.8, 0.8)
                else
                    SetStatus("Not found: " .. db.name .. ". Nameplates off: type the start of the name.", 0.8, 0.8, 0.8)
                end
            else
                SetStatus("Not found: " .. db.name, 0.8, 0.8, 0.8)
            end
        end
        Refresh()
    end)
end)

----------------------------------------------------------------------
-- Marker picker
----------------------------------------------------------------------
local picker = CreateFrame("Frame", "KootsTargetFinderMarkerList", f, "BackdropTemplate")
picker:SetSize(9 * 24 + 10, 34)
picker:SetPoint("TOPRIGHT", markerBtn, "BOTTOMRIGHT", 4, -4)
picker:SetFrameStrata("DIALOG")
picker.solid = true
StylePanel(picker)
picker:Hide()
if UISpecialFrames then table.insert(UISpecialFrames, "KootsTargetFinderMarkerList") end -- Escape closes it

local function ApplyMarker()
    markerBtn.icon:SetTexture(MarkerTexture(db.marker))
end

local function SetMarker(n)
    if InCombatLockdown() then Print("Can't change the marker during combat.") return end
    db.marker = n
    ApplyMarker()
    Refresh()
end

for i, n in ipairs({ 8, 7, 6, 5, 4, 3, 2, 1, 0 }) do -- Skull first, None last
    local b = CreateFrame("Button", nil, picker)
    b:SetSize(22, 22)
    b:SetPoint("LEFT", 5 + (i - 1) * 24, 0)
    local t = b:CreateTexture(nil, "ARTWORK")
    t:SetAllPoints()
    t:SetTexture(MarkerTexture(n))
    b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    b:SetScript("OnClick", function()
        picker:Hide()
        SetMarker(n)
    end)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine(n > 0 and MARKER_NAMES[n] or "None (no marker)")
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", GameTooltip_Hide)
end

markerBtn:SetScript("OnClick", function() picker:SetShown(not picker:IsShown()) end)
markerBtn:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:AddLine("Marker: " .. MarkerName(db.marker))
    GameTooltip:AddLine("Click to choose which marker Find places", 0.8, 0.8, 0.8)
    GameTooltip:Show()
end)
markerBtn:SetScript("OnLeave", GameTooltip_Hide)

-- Settings panel: its own locals stay inside this block, so they don't count
-- toward the 200-local cap for the rest of the file. Parts used elsewhere:
local settings, UpdateSettings, RebuildSpellList, ToggleSettings
do
----------------------------------------------------------------------
-- Settings panel: cast spell picker (offensive spells from your spellbook)
----------------------------------------------------------------------
-- Offensive (harmful) spells your character knows, for the current spec
local function GetOffensiveSpells()
    local list, seen = {}, {}
    local function add(id, name, icon)
        if not id or type(name) ~= "string" or IsSecret(name) or seen[name] then return end
        local harmful
        if C_Spell and C_Spell.IsSpellHarmful then
            harmful = Safe(C_Spell.IsSpellHarmful, id)
        elseif IsHarmfulSpell then
            harmful = Safe(IsHarmfulSpell, name)
        end
        if harmful then
            seen[name] = true
            list[#list + 1] = { id = id, name = name, icon = icon }
        end
    end
    if C_SpellBook and C_SpellBook.GetNumSpellBookSkillLines then -- modern spellbook
        local bank = Enum.SpellBookSpellBank.Player
        for i = 1, C_SpellBook.GetNumSpellBookSkillLines() or 0 do
            local line = C_SpellBook.GetSpellBookSkillLineInfo(i)
            if line and not line.shouldHide and not line.offSpecID then
                for j = line.itemIndexOffset + 1, line.itemIndexOffset + line.numSpellBookItems do
                    local it = C_SpellBook.GetSpellBookItemInfo(j, bank)
                    if it and it.itemType == Enum.SpellBookItemType.Spell and not it.isPassive and not it.isOffSpec then
                        add(it.spellID or it.actionID, it.name, it.iconID)
                    end
                end
            end
        end
    elseif GetNumSpellTabs then -- older spellbook functions
        for t = 1, GetNumSpellTabs() do
            local _, _, offset, count = GetSpellTabInfo(t)
            for j = offset + 1, offset + count do
                local name = GetSpellBookItemName(j, "spell")
                local _, id = GetSpellBookItemInfo(j, "spell")
                if name and id and not IsPassiveSpell(j, "spell") then add(id, name, GetSpellBookItemTexture(j, "spell")) end
            end
        end
    end
    table.sort(list, function(a, b) return a.name < b.name end)
    return list
end

settings = CreateFrame("Frame", "KootsTargetFinderSettings", f, "BackdropTemplate")
settings:SetSize(280, 440)
settings:SetPoint("TOPRIGHT", f, "TOPLEFT", -4, 0)  -- to the left of the window
settings:SetFrameStrata("DIALOG")
settings:EnableMouse(true)
StylePanel(settings)
settings:Hide()

local sTitle = settings:CreateFontString(nil, "OVERLAY", "GameFontNormal")
sTitle:SetPoint("TOPLEFT", 10, -9)
sTitle:SetText("Settings")
sTitle:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
sTitle.ver = settings:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall") -- the version, next to the title
sTitle.ver:SetPoint("LEFT", sTitle, "RIGHT", 6, 0)
sTitle.ver:SetText("v" .. VERSION)
local sClose = CreateFrame("Button", nil, settings, "UIPanelCloseButton")
sClose:SetPoint("TOPRIGHT", -2, -2)
sClose:SetScript("OnClick", function() settings:Hide() end)
local sDivider = settings:CreateTexture(nil, "ARTWORK")
sDivider:SetHeight(1)
sDivider:SetPoint("TOPLEFT", 8, -27)
sDivider:SetPoint("TOPRIGHT", -8, -27)
sDivider:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 0.5)

-- Cast on Find checkbox
local castCheck = CreateFrame("CheckButton", nil, settings, "UICheckButtonTemplate")
castCheck:SetSize(24, 24)
castCheck:SetPoint("TOPLEFT", 8, -32)
local castLabel = settings:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
castLabel:SetPoint("LEFT", castCheck, "RIGHT", 2, 0)
castLabel:SetText("Cast my spell on Find")
local castHint = settings:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
castHint:SetPoint("TOPLEFT", 12, -58)
castHint:SetPoint("RIGHT", -10, 0)
castHint:SetJustifyH("LEFT")
castHint:SetText("First press finds and marks. The next press casts, or sends your pet in.")

-- Current spell for this spec
local curLabel = settings:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
curLabel:SetPoint("TOPLEFT", 12, -80)
curLabel:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
local curIcon = settings:CreateTexture(nil, "ARTWORK")
curIcon:SetSize(18, 18)
curIcon:SetPoint("TOPLEFT", 12, -96)
local curName = settings:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
curName:SetPoint("LEFT", curIcon, "RIGHT", 6, 0)

local listLabel = settings:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
listLabel:SetPoint("TOPLEFT", 12, -122)
listLabel:SetText("Offensive spells you know:")
listLabel:SetTextColor(GOLD[1], GOLD[2], GOLD[3])

-- Scrolling list of spells
local scroll = CreateFrame("ScrollFrame", nil, settings, "UIPanelScrollFrameTemplate")
scroll:SetPoint("TOPLEFT", 10, -138)
scroll:SetPoint("BOTTOMRIGHT", -30, 162)
local content = CreateFrame("Frame", nil, scroll)
content:SetSize(196, 1)
scroll:SetScrollChild(content)
QM.AutoScrollBar(scroll)
settings:SetScript("OnSizeChanged", function(self) content:SetWidth(math.max(1, self:GetWidth() - 44)) end)
local spellRows = {}

local typedLabel = settings:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
typedLabel:SetPoint("BOTTOMLEFT", 12, 140)
typedLabel:SetText("Or type a spell name, then Enter:")
typedLabel:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
local typed = CreateFrame("EditBox", nil, settings, "InputBoxTemplate")
typed:SetHeight(20)
typed:SetPoint("BOTTOMLEFT", 18, 112)
typed:SetPoint("BOTTOMRIGHT", -12, 112)

-- Found sound: which sound plays when Find finds a mob. The button moves to the next one and
-- plays it (the speaker on the title bar turns the sound on or off).
local soundLabel = settings:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
soundLabel:SetPoint("BOTTOMLEFT", 12, 86)
soundLabel:SetText("Found sound:")
soundBtn = CreateFrame("Button", nil, settings, "UIPanelButtonTemplate")
soundBtn:SetSize(120, 20)
soundBtn:SetPoint("LEFT", soundLabel, "RIGHT", 8, 0)
soundBtn:SetScript("OnClick", function()
    db.sound = (db.sound or 1) % #SOUNDS + 1
    ApplySound()
    PlayFoundSound(true)
end)
soundBtn:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:AddLine("Found sound: " .. CurrentSound().name)
    GameTooltip:AddLine("Click for the next sound. The speaker on the title bar turns it on or off.", 0.8, 0.8, 0.8)
    GameTooltip:Show()
end)
soundBtn:SetScript("OnLeave", GameTooltip_Hide)

-- Ping on Find: pings the mob (with the Attack ping) when Find first targets it, so you can spot it
local pingCheck = CreateFrame("CheckButton", nil, settings, "UICheckButtonTemplate")
pingCheck:SetSize(24, 24)
pingCheck:SetPoint("BOTTOMLEFT", 8, 52)
local pingLabel = settings:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
pingLabel:SetPoint("LEFT", pingCheck, "RIGHT", 2, 0)
pingLabel:SetText("Ping the mob when Find targets it")

-- Background opacity: fades the slate backgrounds of every panel. Text,
-- buttons, icons and borders stay sharp.
local MIN_ALPHA, MAX_ALPHA = 0.2, 1
local alphaLabel = settings:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
alphaLabel:SetPoint("BOTTOMLEFT", 12, 32)
alphaLabel:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
local alphaSlider = CreateFrame("Slider", nil, settings, "BackdropTemplate")
alphaSlider:SetPoint("BOTTOMLEFT", 14, 12)
alphaSlider:SetPoint("BOTTOMRIGHT", -14, 12)
alphaSlider:SetHeight(14)
alphaSlider:SetOrientation("HORIZONTAL")
alphaSlider:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
alphaSlider:SetBackdropColor(0.12, 0.14, 0.19, 1)
alphaSlider:SetBackdropBorderColor(GOLD[1], GOLD[2], GOLD[3], 0.7)
alphaSlider:SetThumbTexture("Interface\\Buttons\\WHITE8x8")
local thumb = alphaSlider:GetThumbTexture()
if thumb then thumb:SetSize(10, 14) thumb:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 1) end
alphaSlider:SetMinMaxValues(MIN_ALPHA, MAX_ALPHA)
alphaSlider:SetValueStep(0.05)
alphaSlider:SetObeyStepOnDrag(true)

local function ApplyOpacity()
    local a = PanelAlpha()
    for _, p in ipairs(panels) do p:SetBackdropColor(BG[1], BG[2], BG[3], p.solid and 1 or a) end
    alphaLabel:SetText(("Background opacity: %d%%"):format(math.floor(a * 100 + 0.5)))
end
local syncingSlider -- true while the addon itself moves the slider
alphaSlider:SetScript("OnValueChanged", function(_, value)
    if not db or syncingSlider then return end
    value = math.max(MIN_ALPHA, math.min(MAX_ALPHA, math.floor(value * 20 + 0.5) / 20)) -- steps of 5%
    db.bgAlpha = value
    ApplyOpacity()
end)
typed:SetAutoFocus(false)

local function SpellIcon(name)
    if C_Spell and C_Spell.GetSpellInfo then
        local ok, info = pcall(C_Spell.GetSpellInfo, name)
        if ok and type(info) == "table" then return info.iconID end
    elseif GetSpellTexture then
        return Safe(GetSpellTexture, name)
    end
end

-- What the cast choice is called and shows as ("@pet" -> "Pet: Attack + Firebolt")
function PET.Name(spell)
    if spell ~= PET.MARK then return spell end
    local c = PET.Choice()
    return "Pet: " .. (c and ("Attack + " .. c) or "Attack")
end
function PET.Icon(spell)
    if spell ~= PET.MARK then return SpellIcon(spell) end
    local c = PET.Choice()
    if c then for _, a in ipairs(PET.Abilities()) do if a.name == c then return a.icon end end end
    return PET.ATTACK_ICON
end

function UpdateSettings()
    if not charDB then return end
    if math.abs((alphaSlider:GetValue() or 0) - PanelAlpha()) > 0.001 then
        syncingSlider = true
        alphaSlider:SetValue(PanelAlpha())
        syncingSlider = nil
    end
    ApplyOpacity()
    pingCheck:SetChecked(db.pingOnFind and true or false)
    castCheck:SetChecked(CastOnFind())
    local spell = CastSpellName()
    curLabel:SetText(SpecKey() == "default" and "Cast spell:" or "Cast spell for this spec:")
    curName:SetText(PET.Name(spell) or "None")
    curName:SetTextColor(spell and 1 or 0.5, spell and 1 or 0.5, spell and 1 or 0.5)
    curIcon:SetTexture(spell and (PET.Icon(spell) or "Interface\\Icons\\INV_Misc_QuestionMark") or MarkerTexture(0))
    -- Main window toggle: gold border when casting is on, grey icon when off
    local on = spell and CastOnFind()
    castBtn.icon:SetTexture(spell and (PET.Icon(spell) or "Interface\\Icons\\INV_Misc_QuestionMark") or "Interface\\Buttons\\UI-EmptySlot-Disabled")
    castBtn.icon:SetDesaturated(not on)
    castBtn.icon:SetAlpha(on and 1 or 0.5)
    if on then castBtn:SetBackdropBorderColor(GOLD[1], GOLD[2], GOLD[3], 1)
    else castBtn:SetBackdropBorderColor(0.4, 0.4, 0.4, 0.8) end
end

local function SetCastSpell(name)
    if InCombatLockdown() then Print("Can't change the cast spell during combat.") return end
    charDB.spells[SpecKey()] = name or false
    UpdateSettings()
    Refresh()
end

local function SpellRow(i)
    local row = spellRows[i]
    if row then return row end
    row = CreateFrame("Button", nil, content)
    row:SetHeight(20)
    row:SetPoint("TOPLEFT", 0, -(i - 1) * 20)
    row:SetPoint("TOPRIGHT", 0, -(i - 1) * 20)
    row:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(16, 16)
    row.icon:SetPoint("LEFT", 2, 0)
    row.text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.text:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
    row.text:SetPoint("RIGHT", -2, 0)
    row.text:SetJustifyH("LEFT")
    row.text:SetWordWrap(false)
    spellRows[i] = row
    return row
end

function RebuildSpellList()
    local ok, spells = pcall(GetOffensiveSpells)
    if not ok then spells = {} end
    local entries = { { name = nil, label = "None (don't cast)", icon = MarkerTexture(0) } }
    -- Pet opener: Attack, or Attack + one of the pet's own abilities
    local _, class = UnitClass("player")
    if UnitExists("pet") or class == "HUNTER" or class == "WARLOCK" then
        local key = PET.Key()
        if key then
            entries[#entries + 1] = { name = PET.MARK, pet = true, label = "Pet (" .. key .. "): Attack", icon = PET.ATTACK_ICON }
            for _, a in ipairs(PET.Abilities()) do
                entries[#entries + 1] = { name = PET.MARK, pet = true, ability = a.name, label = "Pet: Attack + " .. a.name, icon = a.icon }
            end
        else
            entries[#entries + 1] = { note = true, label = "Pet: summon your pet to list its abilities", icon = PET.ATTACK_ICON }
        end
    end
    for _, sp in ipairs(spells) do entries[#entries + 1] = { name = sp.name, label = sp.name, icon = sp.icon } end
    for i, e in ipairs(entries) do
        local row = SpellRow(i)
        row.icon:SetTexture(e.icon)
        row.icon:SetDesaturated(e.note and true or false)
        row.text:SetText(e.label)
        if e.note then row.text:SetTextColor(0.6, 0.6, 0.6) else row.text:SetTextColor(1, 1, 1) end
        row:SetScript("OnClick", function()
            if e.note then return end
            if e.pet and not InCombatLockdown() then
                local key = PET.Key()
                charDB.petSpells = charDB.petSpells or {}
                if key then charDB.petSpells[key] = e.ability or false end
            end
            SetCastSpell(e.name)
        end)
        row:Show()
    end
    for i = #entries + 1, #spellRows do spellRows[i]:Hide() end
    content:SetHeight(math.max(1, #entries * 20))
    if #spells == 0 then listLabel:SetText("Offensive spells you know: none found") else listLabel:SetText("Offensive spells you know:") end
end

pingCheck:SetScript("OnClick", function(self)
    if InCombatLockdown() then self:SetChecked(db.pingOnFind) Print("Can't change this during combat.") return end
    db.pingOnFind = self:GetChecked() and true or false
    Refresh()
end)

castCheck:SetScript("OnClick", function(self)
    if InCombatLockdown() then self:SetChecked(CastOnFind()) Print("Can't change this during combat.") return end
    charDB.castOnFind = self:GetChecked() and true or false
    UpdateSettings()
    Refresh()
end)
typed:SetScript("OnEnterPressed", function(self)
    local name = Trim(self:GetText())
    self:ClearFocus()
    self:SetText("")
    if name == "" then return end
    SetCastSpell(name)
    if not SpellIcon(name) then Print("Note: '" .. name .. "' isn't in your spellbook as typed. Check the spelling.") end
end)
typed:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)

function ToggleSettings()
    if settings:IsShown() then settings:Hide() return end
    RebuildSpellList()
    UpdateSettings()
    settings:Show()
end
gearBtn:SetScript("OnClick", ToggleSettings)

-- Cast toggle: left-click turns casting on or off (no spell chosen: opens Settings);
-- right-click opens Settings to change the spell
castBtn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
castBtn:SetScript("OnClick", function(_, mouse)
    if mouse == "RightButton" or not CastSpellName() then
        if not settings:IsShown() then ToggleSettings() end
        return
    end
    if InCombatLockdown() then Print("Can't change this during combat.") return end
    charDB.castOnFind = not CastOnFind()
    UpdateSettings()
    Refresh()
end)
castBtn:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    local spell = CastSpellName()
    if spell then
        GameTooltip:AddLine((spell == PET.MARK and PET.Name(spell) or ("Cast " .. spell)) .. " on Find: " .. (CastOnFind() and "|cff40ff40on|r" or "|cffff4040off|r"))
        GameTooltip:AddLine("Click to turn " .. (CastOnFind() and "off" or "on") .. ". Right-click to change the spell.", 0.8, 0.8, 0.8)
    else
        GameTooltip:AddLine("No cast spell")
        GameTooltip:AddLine("Click to pick one in Settings.", 0.8, 0.8, 0.8)
    end
    GameTooltip:Show()
end)
castBtn:SetScript("OnLeave", GameTooltip_Hide)
gearBtn:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:AddLine("Settings")
    GameTooltip:AddLine("Cast spell: " .. (PET.Name(CastSpellName()) or "None"), 0.8, 0.8, 0.8)
    GameTooltip:Show()
end)
gearBtn:SetScript("OnLeave", GameTooltip_Hide)

end -- Settings panel

-- Quest sidekick: its own locals stay inside this block, so they don't count
-- toward the 200-local cap for the rest of the file. Parts used elsewhere:
local quests, ClampQuests, qGrip, qGripL, QueueQuests, ShowQuests, ToggleQuests, AlignQuests
do

----------------------------------------------------------------------
-- Quest sidekick: your quests' objectives, click one to search for its mob
----------------------------------------------------------------------
local QUEST_ROW_H = 18
-- Width: never narrower than the main window, wide enough for long names at most.
-- Height: only as tall as the lines it shows (up to 15, then it scrolls), never taller.
local Q_MIN_LINES = 3
local Q_CHROME = 48 + 22 -- title, hint and divider above the list, grip below it
quests = CreateFrame("Frame", "KootsTargetFinderQuests", f, "BackdropTemplate")
local Q_DEFAULT_H = 220
quests:SetSize(DEFAULT_W, Q_DEFAULT_H)
quests:SetPoint("TOPLEFT", f, "BOTTOMLEFT", 0, -4) -- under the window, as wide as it (AlignQuests)
quests:SetPoint("TOPRIGHT", f, "BOTTOMRIGHT", 0, -4)
quests:EnableMouse(true)
StylePanel(quests)
quests:Hide()

local qTitle = quests:CreateFontString(nil, "OVERLAY", "GameFontNormal")
qTitle:SetPoint("TOPLEFT", 10, -9)
qTitle:SetText("Quests")
qTitle:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
local qClose = CreateFrame("Button", nil, quests, "UIPanelCloseButton")
qClose:SetPoint("TOPRIGHT", -2, -2)
-- This zone / All: gold "This zone" when filtering, grey "All" when not
local zoneBtn = CreateFrame("Button", nil, quests, "BackdropTemplate")
zoneBtn:SetSize(62, 18)
zoneBtn:SetPoint("RIGHT", qClose, "LEFT", -2, 0)
zoneBtn:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
zoneBtn.text = zoneBtn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
zoneBtn.text:SetPoint("CENTER")
zoneBtn:SetHighlightTexture("Interface\\Buttons\\WHITE8x8")
zoneBtn:GetHighlightTexture():SetVertexColor(1, 1, 1, 0.08)
local qDivider = quests:CreateTexture(nil, "ARTWORK")
qDivider:SetHeight(1)
qDivider:SetPoint("TOPLEFT", 8, -27)
qDivider:SetPoint("TOPRIGHT", -8, -27)
qDivider:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 0.5)
-- Search box: filters the list by quest name, through the whole quest log while it has text
local qSearch = CreateFrame("EditBox", "KootsTargetFinderQuestSearch", quests, "BackdropTemplate")
QM.qSearch = qSearch -- the rows (built later) release its focus when clicked
qSearch:SetHeight(18)
qSearch:SetPoint("TOPLEFT", 8, -29)
qSearch:SetPoint("TOPRIGHT", -28, -29) -- stops where the list does: the scroll bar's column (its arrows) stays clear of the box and its X
qSearch:SetAutoFocus(false)
qSearch:SetFontObject(GameFontHighlightSmall)
qSearch:SetTextInsets(6, 20, 0, 0)
qSearch:SetMaxLetters(60)
qSearch:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
qSearch:SetBackdropColor(0.05, 0.05, 0.07, 0.9)
qSearch:SetBackdropBorderColor(0.35, 0.35, 0.35, 1)
qSearch.hint = qSearch:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
qSearch.hint:SetPoint("LEFT", 6, 0)
qSearch.hint:SetText("Search quests")
qSearch.clear = CreateFrame("Button", nil, qSearch)
qSearch.clear:SetSize(14, 14)
qSearch.clear:SetPoint("RIGHT", -3, 0)
qSearch.clear:SetNormalTexture("Interface\\Buttons\\UI-StopButton")
qSearch.clear:SetHighlightTexture("Interface\\Buttons\\UI-StopButton")
qSearch.clear:GetHighlightTexture():SetAlpha(0.5)
qSearch.clear:Hide()
local qHint = quests:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
qHint:SetPoint("TOPLEFT", 12, -52)
qHint:SetPoint("RIGHT", -10, 0)
qHint:SetJustifyH("LEFT")
qHint:SetText("")

local qScroll = CreateFrame("ScrollFrame", nil, quests, "UIPanelScrollFrameTemplate")
qScroll:SetPoint("TOPLEFT", 8, -48)
qScroll:SetPoint("BOTTOMRIGHT", -28, 22)
local qContent = CreateFrame("Frame", nil, qScroll)
qContent:SetSize(210, 1)
qScroll:SetScrollChild(qContent)
QM.AutoScrollBar(qScroll)
quests:SetScript("OnSizeChanged", function(self) qContent:SetWidth(math.max(1, self:GetWidth() - 36)) end)

local questLines = 0 -- lines in the list right now
local function QuestBounds()
    local minH = Q_CHROME + math.min(questLines, Q_MIN_LINES) * QUEST_ROW_H
    local maxH = Q_CHROME + questLines * QUEST_ROW_H -- tall enough to show every line, no taller
    maxH = math.min(maxH, f:GetHeight() * 2)          -- at most twice the window (the rest scrolls)
    local bottom = f:GetBottom()                      -- and never past the bottom of the screen
    if type(bottom) == "number" then maxH = math.min(maxH, bottom - 8) end
    return minH, math.max(minH, maxH)
end
-- The panel is as wide as the window and sits right under it; only its height changes (saved),
-- so you can pull it down to see every quest it lists.
function ClampQuests(h)
    local minH, maxH = QuestBounds()
    h = h or (db and db.questSize and db.questSize[2]) or Q_DEFAULT_H
    quests:SetHeight(math.max(minH, math.min(maxH, h)))
end
function AlignQuests()
    quests:ClearAllPoints()
    quests:SetPoint("TOPLEFT", f, "BOTTOMLEFT", 0, -4)
    quests:SetPoint("TOPRIGHT", f, "BOTTOMRIGHT", 0, -4)
end
-- Height grips on both bottom corners (the left one mirrored); only dragging counts
local function QGrip(point, x)
    local g = CreateFrame("Button", nil, quests)
    g:SetSize(16, 16)
    g:SetPoint(point, x, 4)
    g:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    g:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    g:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
    if point == "BOTTOMLEFT" then MirrorGrip(g) end
    g:SetScript("OnMouseDown", function()
        if db.locked then return end
        local scale = quests:GetEffectiveScale()
        local _, startY = GetCursorPosition()
        local startH = quests:GetHeight()
        g:SetScript("OnUpdate", function()
            local _, y = GetCursorPosition()
            ClampQuests(startH - (y - startY) / scale)
        end)
    end)
    g:SetScript("OnMouseUp", function()
        if not g:GetScript("OnUpdate") then return end
        g:SetScript("OnUpdate", nil)
        db.questSize = { f:GetWidth(), quests:GetHeight() }
    end)
    g:SetScript("OnHide", function() g:SetScript("OnUpdate", nil) end)
    return g
end
f:HookScript("OnDragStop", function() ClampQuests() end) -- moved lower: less room below for the panel
qGrip = QGrip("BOTTOMRIGHT", -4)
qGripL = QGrip("BOTTOMLEFT", 4)
local qRows = {}

-- Words that end a kill objective but aren't part of the mob's name
QM.VERBS = { slain = true, killed = true, freed = true, defeated = true, destroyed = true,
    rescued = true, released = true, captured = true, cleansed = true, cured = true, healed = true,
    banished = true, tamed = true, questioned = true, awoken = true }

-- Objective without its count: "3/10 Kobold Miner slain" -> "Kobold Miner slain"
function QM.ObjectiveText(text)
    return Trim(text:gsub("^%s*%d+%s*/%s*%d+%s*", ""):gsub("%s*:?%s*%d+%s*/%s*%d+%s*$", ""))
end

-- "Kobold Miner slain: 3/10" -> "Kobold Miner", "1/3 Servants of Grol Freed" -> "Servants of Grol"
local function ObjectiveName(text)
    local name = QM.ObjectiveText(text)
    local last = name:match("%s(%S+)$")
    if last and QM.VERBS[last:lower()] then name = name:sub(1, #name - #last - 1) end
    return Trim(name)
end

-- Current zone, as the quest log's zone headings name it
local function ZoneName()
    local z = (GetRealZoneText and GetRealZoneText()) or (GetZoneText and GetZoneText()) or ""
    if IsSecret(z) then return "" end
    return z
end

-- Quests from the quest log: kill objectives and item objectives (an item a mob
-- drops), only quests that still have one to do, and (with This zone on) only
-- under your zone's heading.
local function ReadQuests(allZones)
    local list = {}
    local zoneOnly = not allZones and db.questZoneOnly ~= false
    local here = ZoneName():lower()
    -- class quests sit under your class's heading ("Warlock"): shown with This zone too
    local okC, cls = pcall(UnitClass, "player")
    cls = (okC and type(cls) == "string" and not IsSecret(cls)) and cls:lower() or ""
    local heading -- zone heading the next quests sit under
    local function add(title, zone, objectives, qid, logIndex)
        local kills, left = {}, false
        for _, o in ipairs(objectives) do
            if (o.type == "monster" or o.type == "item") and o.text and o.text ~= "" then
                kills[#kills + 1] = o
                if not o.done then left = true end
            end
        end
        if #kills == 0 then return end -- no kill or item objectives: nothing to find
        if zoneOnly and zone and here ~= "" and zone:lower() ~= here and (cls == "" or zone:lower() ~= cls) then return end
        list[#list + 1] = { title = title, objectives = kills, done = not left, qid = qid, logIndex = logIndex }
    end
    if C_QuestLog and C_QuestLog.GetNumQuestLogEntries and C_QuestLog.GetQuestObjectives then
        for i = 1, C_QuestLog.GetNumQuestLogEntries() do
            local info = C_QuestLog.GetInfo(i)
            if info and info.isHeader then
                heading = info.title
            elseif info and not info.isHidden and info.questID then
                local objectives = {}
                for _, o in ipairs(C_QuestLog.GetQuestObjectives(info.questID) or {}) do
                    objectives[#objectives + 1] = { text = o.text, type = o.type, done = o.finished,
                        have = o.numFulfilled, need = o.numRequired }
                end
                add(info.title, heading, objectives, info.questID, i)
            end
        end
    elseif GetNumQuestLogEntries then -- older quest log functions
        for i = 1, GetNumQuestLogEntries() do
            local title, _, _, isHeader = GetQuestLogTitle(i)
            if title and isHeader then
                heading = title
            elseif title then
                local objectives = {}
                for j = 1, GetNumQuestLeaderBoards(i) or 0 do
                    local text, otype, done = GetQuestLogLeaderBoard(j, i)
                    objectives[#objectives + 1] = { text = text, type = otype, done = done }
                end
                add(title, heading, objectives, nil, i)
            end
        end
    end
    -- Quests still in progress first, finished ones (ready to turn in) after; each group keeps the log's order
    local sorted = {}
    for _, q in ipairs(list) do if not q.done then sorted[#sorted + 1] = q end end
    for _, q in ipairs(list) do if q.done then sorted[#sorted + 1] = q end end
    return sorted
end

local RefreshQuests -- defined below
local function QuestRow(i)
    local row = qRows[i]
    if row then return row end
    row = CreateFrame("Button", nil, qContent)
    row:SetHeight(QUEST_ROW_H)
    row:SetPoint("TOPLEFT", 0, -(i - 1) * QUEST_ROW_H)
    row:SetPoint("TOPRIGHT", 0, -(i - 1) * QUEST_ROW_H)
    row.hl = row:CreateTexture(nil, "HIGHLIGHT")
    row.hl:SetAllPoints()
    row.hl:SetColorTexture(1, 1, 1, 0.08)
    row.sel = row:CreateTexture(nil, "BACKGROUND")
    row.sel:SetAllPoints()
    row.sel:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 0.18)
    row.text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.text:SetPoint("LEFT", 4, 0)
    row.text:SetPoint("RIGHT", -40, 0)
    row.text:SetJustifyH("LEFT")
    row.text:SetWordWrap(false)
    row.count = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.count:SetPoint("RIGHT", -2, 0)
    row:SetScript("OnEnter", function(self)
        if self.quest then
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:AddLine(self.quest.title)
            GameTooltip:AddLine("With the chat box open, click to link this quest in chat.", 0.8, 0.8, 0.8, true)
            GameTooltip:Show()
            return
        end
        if not self.mob then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(self.mob)
        GameTooltip:AddLine(self.item and "Click to search for the mob that drops it." or "Click to search for it.", 0.8, 0.8, 0.8)
        if self.item then GameTooltip:AddLine("Found when one is in view (items from herbs or chests have no mob).", 0.6, 0.6, 0.6, true) end
        GameTooltip:Show()
    end)
    row:SetScript("OnLeave", GameTooltip_Hide)
    row:SetScript("OnClick", function(self)
        if QM.qSearch then QM.qSearch:ClearFocus() end -- typing done: your keys move you again
        if self.quest then QM.LinkQuest(self.quest) return end
        if not self.mob then return end
        -- item named after its owner ("Ataeric's Staff"): search the owner's name right away
        local owner = self.item and QM.Possessive(self.objective)
        questHunt = { text = self.objective, label = owner or self.mob, owner = owner, item = self.item and self.mob or nil }
        local name, how
        if not InCombatLockdown() then name, how = QM.Resolve(questHunt) end
        if name then questHunt.resolved, questHunt.how = name, how end
        SetSearch(name or owner or self.mob, nil, true) -- no mob in view yet: the hunt finds it when one shows
        RefreshQuests()
    end)
    qRows[i] = row
    return row
end

function RefreshQuests()
    if not quests:IsShown() then return end
    local find = QM.SearchText()
    local list = ReadQuests(find ~= "") -- while searching, the whole log
    if find ~= "" then
        local hits = {}
        for _, q in ipairs(list) do
            if type(q.title) == "string" and q.title:lower():find(find, 1, true) then hits[#hits + 1] = q end
        end
        list = hits
    end
    local n = 0
    local current = db.name and db.name:lower()
    for _, q in ipairs(list) do
        n = n + 1
        local row = QuestRow(n)
        row.mob, row.objective, row.item, row.quest = nil, nil, nil, q
        row:EnableMouse(true) -- the quest name links in chat
        row.sel:Hide()
        row.text:SetPoint("LEFT", 4, 0)
        row.text:SetText((q.done and "|TInterface\\RaidFrame\\ReadyCheck-Ready:12|t " or "") .. q.title)
        if q.done then row.text:SetTextColor(0.3, 1, 0.3) else row.text:SetTextColor(GOLD[1], GOLD[2], GOLD[3]) end
        row.count:SetText("")
        row:Show()
        for _, o in ipairs(q.objectives) do
            n = n + 1
            row = QuestRow(n)
            row.quest = nil
            local name = ObjectiveName(o.text)
            local have, need = o.have, o.need
            if not (have and need) then
                local a, b = o.text:match("(%d+)%s*/%s*(%d+)")
                have, need = tonumber(a), tonumber(b)
            end
            -- Kill and item objectives are clickable, finished ones too (to farm more).
            -- An item's mob is found by the hunt: its tooltip lists the item, or its name is in the item's.
            row.item = o.type == "item" or nil
            if row.item then name = QM.ObjectiveText(o.text) end
            row.mob = name ~= "" and name or nil
            row.objective = QM.ObjectiveText(o.text)
            row:EnableMouse(row.mob ~= nil)
            local selected
            if questHunt then selected = questHunt.text == row.objective
            else selected = current == name:lower() end
            row.sel:SetShown(row.mob ~= nil and selected)
            row.text:SetPoint("LEFT", 14, 0)
            row.text:SetText((o.done and "|TInterface\\RaidFrame\\ReadyCheck-Ready:12|t " or "") .. name)
            if o.done then row.text:SetTextColor(0.3, 1, 0.3)
            elseif row.mob then row.text:SetTextColor(1, 1, 1)
            else row.text:SetTextColor(0.65, 0.8, 0.95) end
            row.count:SetText((have and need and need > 1) and (have .. "/" .. need) or "")
            row.count:SetTextColor(o.done and 0.3 or 0.85, o.done and 1 or 0.85, o.done and 0.3 or 0.85)
            row:Show()
        end
    end
    for i = n + 1, #qRows do qRows[i]:Hide() end
    qContent:SetHeight(math.max(1, n * QUEST_ROW_H))
    questLines = n
    ClampQuests()
    if #list > 0 then qHint:SetText("")
    elseif find ~= "" then qHint:SetText("No kill or collect quest matches \"" .. qSearch:GetText() .. "\".")
    elseif db.questZoneOnly ~= false and ZoneName() ~= "" then qHint:SetText("No kill or collect quests in " .. ZoneName() .. ".")
    else qHint:SetText("No kill or collect quests in your log.") end
    if #list == 0 then -- room for the message
        qContent:SetHeight(QUEST_ROW_H)
        questLines = 1
        ClampQuests()
    end
end

local function ApplyZoneBtn()
    if db.questZoneOnly ~= false then
        zoneBtn.text:SetText("This zone")
        zoneBtn:SetBackdropColor(0.30, 0.23, 0.07, 1)
        zoneBtn:SetBackdropBorderColor(GOLD[1], GOLD[2], GOLD[3], 1)
        zoneBtn.text:SetTextColor(1, 0.85, 0.35)
    else
        zoneBtn.text:SetText("All zones")
        zoneBtn:SetBackdropColor(0.10, 0.11, 0.14, 1)
        zoneBtn:SetBackdropBorderColor(0.35, 0.35, 0.35, 1)
        zoneBtn.text:SetTextColor(0.75, 0.75, 0.75)
    end
end
zoneBtn:SetScript("OnClick", function()
    db.questZoneOnly = db.questZoneOnly == false
    ApplyZoneBtn()
    RefreshQuests()
end)
zoneBtn:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:AddLine(db.questZoneOnly ~= false and "Showing kill and collect quests in this zone" or "Showing kill and collect quests in all zones")
    GameTooltip:AddLine("Click to switch.", 0.8, 0.8, 0.8)
    GameTooltip:Show()
end)
zoneBtn:SetScript("OnLeave", GameTooltip_Hide)

-- The search box's text, trimmed and lower case ("" when empty)
function QM.SearchText()
    local t = qSearch:GetText() or ""
    return (t:gsub("^%s+", ""):gsub("%s+$", "")):lower()
end
local function SearchChanged()
    local has = (qSearch:GetText() or "") ~= ""
    qSearch.hint:SetShown(not has)
    qSearch.clear:SetShown(has)
    qScroll:SetVerticalScroll(0)
    RefreshQuests()
end
qSearch:SetScript("OnTextChanged", SearchChanged)
qSearch:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
qSearch:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
qSearch:SetScript("OnEditFocusGained", function(self) self:SetBackdropBorderColor(GOLD[1], GOLD[2], GOLD[3], 1) end)
qSearch:SetScript("OnEditFocusLost", function(self) self:SetBackdropBorderColor(0.35, 0.35, 0.35, 1) end)
qSearch.clear:SetScript("OnClick", function() qSearch:SetText("") qSearch:ClearFocus() end)
quests:HookScript("OnHide", function() if (qSearch:GetText() or "") ~= "" then qSearch:SetText("") end qSearch:ClearFocus() end)

-- Put a quest's clickable link in the open chat box (the game's Shift-click way). Chat closed: nothing.
function QM.LinkQuest(q)
    if not (ChatEdit_GetActiveWindow and ChatEdit_GetActiveWindow()) or not ChatEdit_InsertLink then return false end
    local link
    if q.qid and GetQuestLink then
        local ok, l = pcall(GetQuestLink, q.qid)
        if ok and type(l) == "string" and l ~= "" and not IsSecret(l) then link = l end
    end
    if not link and q.qid and C_QuestLog and C_QuestLog.GetQuestLink then
        local ok, l = pcall(C_QuestLog.GetQuestLink, q.qid)
        if ok and type(l) == "string" and l ~= "" and not IsSecret(l) then link = l end
    end
    if not link and q.logIndex and GetQuestLink and not q.qid then -- older quest log: by log line
        local ok, l = pcall(GetQuestLink, q.logIndex)
        if ok and type(l) == "string" and l ~= "" and not IsSecret(l) then link = l end
    end
    return ChatEdit_InsertLink(link or q.title) and true or false
end

-- Is this objective (as the Quests panel names it) still open? For "Press Find to go to the next mob".
function QM.ObjectiveLeft(text)
    if not text then return false end
    for _, q in ipairs(ReadQuests(true)) do
        for _, o in ipairs(q.objectives) do
            if not o.done and QM.ObjectiveText(o.text) == text then return true end
        end
    end
    return false
end

local questQueued
function QueueQuests()
    if questQueued or not quests:IsShown() then return end
    questQueued = true
    C_Timer.After(0.2, function()
        questQueued = nil
        RefreshQuests()
    end)
end

function ShowQuests(show)
    db.questsShown = show and true or false
    quests:SetShown(show)
    if show then ApplyZoneBtn() RefreshQuests() end
end
function ToggleQuests() ShowQuests(not quests:IsShown()) end

qClose:SetScript("OnClick", function() ShowQuests(false) end)
edit:HookScript("OnTextChanged", QueueQuests) -- keeps the current search highlighted
questBtn:SetScript("OnClick", ToggleQuests)
questBtn:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:AddLine("Quests")
    GameTooltip:AddLine("Your quest mobs. Click one to search for it.", 0.8, 0.8, 0.8)
    GameTooltip:Show()
end)
questBtn:SetScript("OnLeave", GameTooltip_Hide)
end -- Quest sidekick

----------------------------------------------------------------------
-- Clear: marker off, target cleared, everything reset to defaults
----------------------------------------------------------------------
local lastClear = 0
local function ClearSearch()
    if GetTime() - lastClear < 0.3 then return end -- one click can fire twice
    lastClear = GetTime()
    if InCombatLockdown() then
        Print("Target cleared. The search box can't be cleared during combat.")
        return
    end
    -- (Markers come off through the Clear macro. The game's remove-all call is protected
    -- in Forever and was blocked, so it isn't used.)
    db.name = nil -- (your marker choice stays)
    appliedKey, pendingName, lastFoundGUID = nil, nil, nil
    markedGUID, markedIndex = nil, nil
    questHunt = nil
    pick.guid, pick.adopted, pick.clearAfterCombat, pick.sameTarget = nil, nil, nil, nil
    pick.found, pick.foundSame, pick.killed = nil, nil, nil
    edit:SetText("")
    edit:ClearFocus()
    picker:Hide()
    ApplyMarker()
    SetStatus("Search cleared.")
    Refresh()
end

local clearRemoved
clearBtn:HookScript("PreClick", function(self)
    clearRemoved = (self:GetAttribute("macrotext") or ""):find("/tm ", 1, true) ~= nil
end)
clearBtn:HookScript("PostClick", function()
    if clearRemoved then markedGUID, markedIndex = nil, nil end
    clearRemoved = nil
    ClearSearch()
end)

----------------------------------------------------------------------
-- Lock, resize, show/hide
----------------------------------------------------------------------
local function ApplyLock()
    lockBtn:SetText(db.locked and "Unlock" or "Lock")
    qGrip:SetShown(not db.locked)
    qGripL:SetShown(not db.locked)
end

lockBtn:SetScript("OnClick", function()
    db.locked = not db.locked
    ApplyLock()
end)

f:SetScript("OnSizeChanged", function()
    QueueRefresh()
    ClampQuests() -- (keeps the panel within its limits)
end)
f:SetScript("OnHide", function() picker:Hide(); recent:Hide(); settings:Hide() end)

local function ShowWindow(show)
    if InCombatLockdown() then Print("Can't show/hide during combat.") return end
    f:SetShown(show)
    db.shown = show
    if show then UpdateInfo() Refresh() end
end
close:SetScript("OnClick", function() ShowWindow(false) end)

local function ApplyExact()
    if db.exact then
        exactBtn:SetBackdropColor(0.30, 0.23, 0.07, 1)
        exactBtn:SetBackdropBorderColor(GOLD[1], GOLD[2], GOLD[3], 1)
        exactBtn.text:SetTextColor(1, 0.85, 0.35)
    else
        exactBtn:SetBackdropColor(0.10, 0.11, 0.14, 1)
        exactBtn:SetBackdropBorderColor(0.35, 0.35, 0.35, 1)
        exactBtn.text:SetTextColor(0.5, 0.5, 0.5)
    end
end

local function ToggleExact(value) -- value: true, false, or nil to switch
    if InCombatLockdown() then Print("Can't change this during combat.") return end
    if value == nil then value = not db.exact end
    db.exact = value
    ApplyExact()
    appliedKey = nil
    if db.name then SetSearch(db.name) end
end

exactBtn:SetScript("OnClick", function() ToggleExact(nil) end)
exactBtn:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:AddLine("Exact match: " .. (db.exact and "ON" or "OFF"))
    GameTooltip:AddLine("On: only the full, exact name matches.", 0.8, 0.8, 0.8)
    GameTooltip:AddLine("Off: a few letters work.", 0.8, 0.8, 0.8)
    GameTooltip:Show()
end)
exactBtn:SetScript("OnLeave", GameTooltip_Hide)

----------------------------------------------------------------------
-- Events
----------------------------------------------------------------------
local events = CreateFrame("Frame")
for _, e in ipairs({ "ADDON_LOADED",
    "PLAYER_TARGET_CHANGED", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED",
    "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "RAID_TARGET_UPDATE",
    "PLAYER_SPECIALIZATION_CHANGED", "SPELLS_CHANGED", "PET_BAR_UPDATE", "QUEST_LOG_UPDATE", "ZONE_CHANGED_NEW_AREA", "PLAYER_LOGIN" }) do
    events:RegisterEvent(e)
end
-- your pet only (not party members' pets)
if events.RegisterUnitEvent then events:RegisterUnitEvent("UNIT_PET", "player") else events:RegisterEvent("UNIT_PET") end
pcall(events.RegisterEvent, events, "GLOBAL_MOUSE_DOWN") -- click elsewhere closes the drop-down lists
events:SetScript("OnEvent", function(_, event, arg1, arg2)
    if event == "ADDON_LOADED" then
        if arg1 ~= ADDON then return end
        KootsTargetFinderDB = KootsTargetFinderDB or {}
        db = KootsTargetFinderDB
        db.exact = db.exact or false
        db.marker = db.marker or DEFAULT_MARKER
        KootsTargetFinderCharDB = KootsTargetFinderCharDB or {}
        charDB = KootsTargetFinderCharDB
        charDB.spells = charDB.spells or {}
        if db.pos then
            f:ClearAllPoints()
            f:SetPoint(db.pos[1], UIParent, db.pos[2], db.pos[3], db.pos[4])
        end
        db.size = nil -- the window has a fixed size now (older versions saved a dragged size)
        f:SetSize(DEFAULT_W, DEFAULT_H)
        f:SetShown(db.shown ~= false)
        ApplyLock()
        ApplyMarker()
        ApplySound()
        ApplyExact()
        UpdateSettings()
        db.questAlign = nil -- (test builds of 1.30.1 kept a side; the panel now spans the window)
        AlignQuests()
        ClampQuests()
        if db.questsShown then ShowQuests(true) end
        if db.name then
            local saved = db.name
            db.name = nil
            SetSearch(saved)
        else
            SetStatus("") -- nothing to say yet: the hint in the box says what to do
            Refresh()
        end
        if db.installedVersion ~= VERSION then
            Print((db.installedVersion and "Updated to v" or "Installed v") .. VERSION
                .. ". Created by " .. AUTHOR .. ". Type /tfind help for commands.")
            db.installedVersion = VERSION
        end
    elseif not db then
        return
    elseif event == "PLAYER_TARGET_CHANGED" then
        -- Not from a Find press: you picked this target yourself
        -- Your Mark pick stopped being your target, nothing else targeted, not from a
        -- Find press: it died (WoW drops the target) or you deselected it
        local lost = pick.adopted and pick.sameTarget and db.name and not UnitExists("target")
            and GetTime() - pick.findAt > 0.5
        if GetTime() - pick.findAt > 0.5 then pick.guid = TargetGUID() end
        pick.sameTarget = false -- your Mark pick is no longer the target
        pick.foundSame = false -- nor the mob Find found
        if lost then pick.ClearPick() end
        CheckTarget()
        UpdateInfo()
        HideDeadPortraitMarker()
        QueueRefresh()
    elseif event == "PLAYER_SPECIALIZATION_CHANGED" or event == "SPELLS_CHANGED"
        or (event == "UNIT_PET" and arg1 == "player") or event == "PET_BAR_UPDATE" then
        -- The pet bar updates constantly in combat (cooldowns): catch up once combat ends
        if event == "PET_BAR_UPDATE" and InCombatLockdown() then pick.petDirty = true return end
        -- New spec, spells or pet: the cast spell and the list follow it
        if settings:IsShown() then RebuildSpellList() end
        UpdateSettings()
        QueueRefresh()
    elseif event == "PLAYER_LOGIN" then
        -- 1.30.1: the addon no longer touches your settings. Versions before it turned the
        -- game's Click-to-Move on while the window was open (Walk to target); if one left it
        -- changed, put back the value you had, once.
        if charDB and charDB.spells then -- test builds of 1.30.1 could pick a macro; back to None
            for k, v in pairs(charDB.spells) do
                if type(v) == "string" and v:find("^#m:") then charDB.spells[k] = nil end
            end
        end
        if db.ctmRestore ~= nil then
            pcall(SetCVar, "autoInteract", db.ctmRestore)
            db.ctmRestore = nil
        end
        db.walkToTarget = nil
    elseif event == "QUEST_LOG_UPDATE" or event == "ZONE_CHANGED_NEW_AREA" then
        QueueQuests()
        if pick.killed and status:GetText() == pick.killed then pick.KilledStatus() end
    elseif event == "GLOBAL_MOUSE_DOWN" then
        if recent:IsShown() and not recent:IsMouseOver() and not recentBtn:IsMouseOver() then recent:Hide() end
        if picker:IsShown() and not picker:IsMouseOver() and not markerBtn:IsMouseOver() then picker:Hide() end
    elseif event == "PLAYER_REGEN_DISABLED" then
        listHeader:SetText("Nearby: paused in combat")
    elseif event == "PLAYER_REGEN_ENABLED" then
        if pick.petDirty then -- pet bar changed during the fight
            pick.petDirty = nil
            if settings:IsShown() then RebuildSpellList() end
            UpdateSettings()
        end
        if pick.clearAfterCombat then -- a search cleared in combat: the Refresh below updates the button
            pick.clearAfterCombat = nil
            -- the mob you clicked during the fight (its ID may have been hidden then) is ready for Mark
            if not pick.guid and UnitExists("target") and not UnitIsDead("target") then pick.guid = TargetGUID() end
        end
        UpdateInfo()
        if pendingName then
            local text = pendingName
            pendingName = nil
            SetSearch(text, nil, true) -- rebuilds the list (a hunt started in combat carries on)
        else
            Refresh()
        end
        CheckTarget()
    else -- nameplates or markers changed
        QueueRefresh()
    end
end)

-- Out-of-range tint: while Find reads "Cast <spell>", check the spell's range
-- on your target a few times a second. Unknown range (or a hidden answer) = no tint.
local function SpellOutOfRange(spell)
    local ok, inRange
    if C_Spell and C_Spell.IsSpellInRange then
        ok, inRange = pcall(C_Spell.IsSpellInRange, spell, "target")
    elseif IsSpellInRange then
        ok, inRange = pcall(IsSpellInRange, spell, "target")
    end
    if not ok or inRange == nil or IsSecret(inRange) then return false end
    return inRange == false or inRange == 0
end

local function UpdateRangeTint()
    local spell = CastSpellName()
    local casting = spell and btn:GetText() == "Cast " .. spell
    local out = casting and SpellOutOfRange(spell) or false
    if btn.outOfRange:IsShown() ~= out then
        btn.outOfRange:SetShown(out)
        local fs = btn:GetFontString()
        if fs then
            if out then fs:SetTextColor(1, 0.45, 0.45) else fs:SetTextColor(1, 0.82, 0) end
        end
    end
end
C_Timer.NewTicker(0.2, function() if db and f:IsShown() then UpdateRangeTint() end end)

-- Once a second: hide a dead target's leftover portrait marker, and (window open)
-- catch changes WoW sends no event for (a marked mob dying, names loading late).
-- A mob you picked yourself (Mark) is done: clear the search right away, so clicking the
-- next mob and pressing Mark works without Clear. "Done" = it died while targeted, or it
-- stopped being your target with nothing else targeted (WoW drops your target when the
-- mob dies; also when you deselect it). In combat the box and search clear at once; the
-- Find/Mark button (locked by the game in combat) catches up when combat ends.
-- Only for your own picks, never typed, quest or Find searches.
function pick.ClearPick()
    pick.adopted, pick.sameTarget = nil, nil
    if InCombatLockdown() then
        db.name = nil -- the same as Clear, minus what can't change in combat
        appliedKey, pendingName, lastFoundGUID = nil, nil, nil
        markedGUID, markedIndex = nil, nil
        questHunt = nil
        pick.guid = nil
        edit:SetText("")
        edit:ClearFocus()
        picker:Hide()
        pick.clearAfterCombat = true -- the button follows when combat ends
    else
        lastClear = 0
        ClearSearch()
    end
    SetStatus("Search cleared.\nClick your next mob and press Mark.", 1, 0.95, 0.2) -- bright yellow, 2 lines
end
function pick.CheckDead() -- still targeted and dead
    if not pick.adopted or not db.name or not UnitExists("target") then return end
    -- Is your target still that mob? By its ID; when the game hides IDs (it can in
    -- combat), by it still being the target you had when you pressed Mark.
    local tg = TargetGUID()
    local same = (tg and tg == pick.adopted) or ((not tg or pick.adopted == true) and pick.sameTarget)
    local okD, dead = pcall(UnitIsDead, "target")
    if same and okD and dead and not IsSecret(dead) then pick.ClearPick() end
end
-- The mob Find found (or you got another way, matching the search) died while targeted:
-- "Mob killed." instead of FOUND, and from the Quests panel with more to do, where to go next.
-- Deselecting it or clicking another mob never counts. Mark picks have their own message.
function pick.KilledStatus()
    local more = questHunt and QM.ObjectiveLeft(questHunt.text)
    local text = more and "Mob killed.\nPress Find to go to the next mob." or "Mob killed."
    SetStatus(text, 1, 0.95, 0.2)
    pick.killed = status:GetText()
end
function pick.CheckKilled()
    if not pick.found or not db.name or not UnitExists("target") then return end
    local tg = TargetGUID()
    local same = (tg and tg == pick.found) or ((not tg or pick.found == true) and pick.foundSame)
    local okD, dead = pcall(UnitIsDead, "target")
    if same and okD and dead and not IsSecret(dead) then
        pick.found, pick.foundSame = nil, nil
        pick.KilledStatus()
    end
end
C_Timer.NewTicker(1, function()
    if not db then return end
    pick.CheckDead()
    pick.CheckKilled()
    HideDeadPortraitMarker()
    if f:IsShown() then UpdateInfo() end -- the info line is only drawn in the window
    Refresh()
end)

----------------------------------------------------------------------
-- Slash commands
----------------------------------------------------------------------
local function PrintHelp()
    Print("v" .. VERSION .. " by " .. AUTHOR)
    print("  |cffffd100/tfind|r  show or hide the window")
    print("  |cffffd100/tfind <name>|r  search (a few letters work)")
    print("  |cffffd100/tfind exact|r  exact name match: switch, or |cffffd100/tfind exact on|r / |cffffd100off|r")
    print("  |cffffd100/tfind lock|r  lock or unlock the window")
    print("  |cffffd100/tfind minimap|r  show or hide the Koot's minimap button")
    print("  |cffffd100/tfind reset|r  window back to center, default size")
    print("  |cffffd100/tfind settings|r  open settings (also the gear icon): cast spell")
    print("  |cffffd100/tfind quests|r  show or hide your quest mobs (also the ! icon): click one to search")
    print("  Find: targets the closest match and places your marker. With a cast spell set,")
    print("    the next press casts it (the button shows \"Cast <spell>\").")
    print("  Clear: removes the marker, clears the target and resets everything.")
    print("  Marker icon (right of Clear): choose the marker. Skull is the default.")
    print("  Arrow in the search box: your last 5 searches. Speaker: found sound on or off (pick the sound in Settings). Exact: exact match.")
    print("  Under your target in the list: level, rank, type, melee/caster, skinning.")
    print("  Drag the bottom-right corner to resize. The list needs nameplates on.")
end

local COMMANDS = { [""] = true, help = true, exact = true, lock = true, minimap = true, reset = true, settings = true, quests = true, debug = true }

-- /tfind debug: the quest hunt, and the quest lines the game puts on your target's tooltip
function QM.PrintDebug()
    if questHunt then
        Print("Quest hunt: '" .. questHunt.text .. "' -> " .. (questHunt.resolved
            and ("'" .. questHunt.resolved .. "' (by " .. (questHunt.how == "quest" and "tooltip" or "name words") .. ")")
            or "no mob in view yet"))
    else
        Print("No quest hunt (search not started from the Quests panel).")
    end
    Print("In combat: " .. (InCombatLockdown() and "yes" or "no") .. ". Mark pick: "
        .. (pick.adopted and (pick.sameTarget and "watching (still targeted)" or "watching") or "none") .. ".")
    if not UnitExists("target") then Print("No target: target a mob to see its tooltip lines.") return end
    local g = UnitGUID("target")
    Print("Target ID: " .. (g == nil and "none" or IsSecret(g) and "hidden from addons" or "readable") .. ".")
    if not C_TooltipInfo or not C_TooltipInfo.GetUnit then Print("Tooltip data: not available on this client.") return end
    local ok, data = pcall(C_TooltipInfo.GetUnit, "target")
    if not ok or type(data) ~= "table" or type(data.lines) ~= "table" then Print("Tooltip data: none.") return end
    Print("Target tooltip, " .. #data.lines .. " lines:")
    for i, line in ipairs(data.lines) do
        local t = line.leftText
        if IsSecret(t) then t = "(hidden from addons)" end
        print(("  %d. type %s: %s"):format(i, tostring(line.type), tostring(t)))
    end
end

SLASH_KOOTSTARGETFINDER1 = "/tfind"
SLASH_KOOTSTARGETFINDER2 = "/ktf"
SlashCmdList.KOOTSTARGETFINDER = function(msg)
    msg = Trim(msg)
    local cmd, arg = msg:match("^(%S*)%s*(.-)$")
    cmd, arg = cmd:lower(), arg:lower()
    if not COMMANDS[cmd] then -- anything that isn't a command is a search
        SetSearch(msg)
        if not InCombatLockdown() then ShowWindow(true) end
    elseif cmd == "" then
        ShowWindow(not f:IsShown())
    elseif cmd == "help" then
        PrintHelp()
    elseif cmd == "debug" then
        QM.PrintDebug()
    elseif cmd == "exact" then
        if arg == "on" then ToggleExact(true)
        elseif arg == "off" then ToggleExact(false)
        elseif arg == "" then ToggleExact()
        else Print("Use /tfind exact, /tfind exact on or /tfind exact off.") end
    elseif cmd == "settings" then
        if not f:IsShown() then ShowWindow(true) end
        ToggleSettings()
    elseif cmd == "quests" then
        if not f:IsShown() then ShowWindow(true) end
        ToggleQuests()
    elseif cmd == "lock" then
        lockBtn:Click()
    elseif cmd == "minimap" then
        local show = KootsHub:Global("mmHide") -- hidden now: show it
        KootsHub:SetMinimapShown(show)
        Print("Koot's minimap button: " .. (show and "shown" or "hidden"))
    elseif cmd == "reset" then
        if InCombatLockdown() then Print("Can't move during combat.") return end
        db.pos, db.size, db.questSize = nil, nil, nil
        AlignQuests()
        ClampQuests()
        f:ClearAllPoints()
        f:SetPoint("CENTER", UIParent, "CENTER", 0, 200)
        f:SetSize(DEFAULT_W, DEFAULT_H)
    end
end

----------------------------------------------------------------------
-- Koot's Addons: the shared minimap button, its menu and the Options pages
----------------------------------------------------------------------
local function OpenSettingsWindow()
    if InCombatLockdown() then Print("Can't open settings during combat.") return end
    if not f:IsShown() then ShowWindow(true) end
    if not settings:IsShown() then ToggleSettings() end
end

KootsHub:Register({
    id = ADDON,
    title = "Koot's Target Finder",
    version = VERSION,
    logo = LOGO,
    icon = LOGO,
    notes = "Find a mob by name, target it and mark it.",
    details = { -- shown on this addon's page under Koot's Addons
        { "Find", {
            "Type all or part of a mob's name, then click Find.",
            "Each click targets the closest match and puts your marker on it.",
            "Keep clicking to move to the next closest one." } },
        { "Mark", {
            "Click a mob yourself and the Find button turns into Mark.",
            "Mark puts your marker on it, pings it (if Ping is on) and makes its name the search, so the window shows what you found.",
            "With a cast spell set, the button then reads \"Cast <spell>\" or \"Pet: Attack + <ability>\", and the next press casts it.",
            "The marker button at the end of the row picks your marker (Skull by default). The arrow in the search box lists your last 5 searches.",
            "When your marked mob dies, the search clears, ready for your next pick." } },
        { "Clear", {
            "Removes your marker, clears your target and resets the search. Your marker choice stays." } },
        { "Quests (the ! icon)", {
            "Click an objective to search for its mob. This zone shows only this zone's quests and your class quests.",
            "Type in the search box to find a quest by name, in any zone.",
            "With the chat box open, click a quest's name to link it in chat.",
            "After a kill: \"Mob killed.\" From a quest with more to do: \"Press Find to go to the next mob.\"" } },
        { "Settings (the gear icon)", {
            "Cast my spell on Find: pick one of your offensive spells or your pet's ability. The spell icon next to Clear turns casting on or off; right-click it to change the spell.",
            "Found sound, Ping the mob when Find targets it (the Attack ping), and background opacity." } },
        { "Good to know", {
            "Works best with nameplates on. Without them, only the start of a name works.",
            "The game locks the button's action during combat. It catches up when combat ends.",
            "Never changes your game settings or keybindings." } },
    },
    slash = { "/tfind  show or hide the window", "/tfind <name>  search", "/tfind settings  open settings", "/tfind help  every command" },
    onClick = function() ShowWindow(not f:IsShown()) end,
    onSettings = OpenSettingsWindow,
    getDB = function() return db end,
    seedGlobal = function() -- the first time: keep this addon's minimap button place as the shared one
        if not db then return nil end
        return { mmAngle = db.minimapAngle, mmHide = db.hideMinimap }
    end,
})

-- The game's addon menu beside the minimap (set in the .toc)
function KootsTargetFinder_OnCompartmentClick(_, button)
    if button == "RightButton" then OpenSettingsWindow() else ShowWindow(not f:IsShown()) end
end
function KootsTargetFinder_OnCompartmentEnter(_, frame)
    GameTooltip:SetOwner(frame, "ANCHOR_LEFT")
    GameTooltip:AddLine("Koot's Target Finder")
    GameTooltip:AddLine("Left-click: show/hide window", 0.8, 0.8, 0.8)
    GameTooltip:AddLine("Right-click: settings", 0.8, 0.8, 0.8)
    GameTooltip:Show()
end
function KootsTargetFinder_OnCompartmentLeave() GameTooltip:Hide() end
