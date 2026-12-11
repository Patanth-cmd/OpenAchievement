local _, OA = ...

-------------------------------------------------------------------------------
-- Theme: SKTools' "clean dark" look, accented with the OpenAchievement logo's gold
-- (Media\Banner.tga, Media\Icon.tga). Legacy stays blue (LB below), like the logo's blue.
-- For SKTools' exact cyan, change A to { r = 0, g = 0.898, b = 0.933 }.
-------------------------------------------------------------------------------
local A = { r = 1.00, g = 0.78, b = 0.22 }
local MEDIA = "Interface\\AddOns\\OpenAchievement\\Media\\"
local OA_ICON = MEDIA .. "Icon"
local C = {
    bgNav       = { 0.07, 0.07, 0.09, 0.97 },
    bgFrame     = { 0.09, 0.09, 0.12, 0.97 },
    bgContent   = { 0.11, 0.11, 0.14, 0.97 },
    bgCard      = { 0.16, 0.16, 0.19, 1.00 },
    bgControl   = { 0.08, 0.08, 0.10, 1.00 },
    border      = { 0.20, 0.20, 0.24, 0.30 },
    textHeader  = { 0.95, 0.95, 0.95 },
    textLabel   = { 0.85, 0.85, 0.87 },
    textDesc    = { 0.50, 0.50, 0.55 },
    textMuted   = { 0.38, 0.38, 0.42 },
    textNav     = { 0.50, 0.50, 0.53 },
    divider     = { 0.18, 0.18, 0.22, 0.40 },
}
local WHITE = "Interface\\Buttons\\WHITE8X8"
local ROUND_MASK = "Interface\\CHARACTERFRAME\\TempPortraitAlphaMask"
local BACKDROP = {
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = WHITE, edgeSize = 1,
    insets = { left = 1, right = 1, top = 1, bottom = 1 },
}
local function Hex(r, g, b)
    return ("|cff%02x%02x%02x"):format(math.floor(r * 255 + 0.5), math.floor(g * 255 + 0.5), math.floor(b * 255 + 0.5))
end
local ACCENT_HEX = Hex(A.r, A.g, A.b)
local MUTED_HEX = "|cff5f5f6b"

local FRAME_W, FRAME_H = 760, 690
local NAV_W, NAV_ITEM_H = 170, 24
-- Legacy (the game's own account-wide challenges) is shown in blue, our achievements in gold.
local LB = { r = 0.38, g = 0.66, b = 1.00 }
local LEGACY_ICON = "Interface\\Icons\\INV_Misc_Rune_01"
local MAX_TRACKED = 5
local GOLD_HEX = "|cffffd100"
local BASE_CW = 548   -- width of the scrolling content at the normal window size
local CW = BASE_CW    -- ...and now: it follows the window's width when the window is resized
local navW = NAV_W    -- the side list's width now (icons only when the window is narrow)
local CARD_H = 56

local function Color(fs, t) fs:SetTextColor(t[1], t[2], t[3]) end

local function Panel(frame, bg, borderAlpha)
    frame:SetBackdrop(BACKDROP)
    frame:SetBackdropColor(bg[1], bg[2], bg[3], bg[4])
    frame:SetBackdropBorderColor(C.border[1], C.border[2], C.border[3], borderAlpha or C.border[4])
end

local function Tex(parent, layer, r, g, b, a)
    local t = parent:CreateTexture(nil, layer or "ARTWORK")
    t:SetColorTexture(r, g, b, a)
    return t
end

local function AccentLine(frame)
    local l = Tex(frame, "OVERLAY", A.r, A.g, A.b, 0.8)
    l:SetHeight(2)
    l:SetPoint("TOPLEFT", 1, -1)
    l:SetPoint("TOPRIGHT", -1, -1)
end

local function DropShadow(frame, size)
    for i = 1, 3 do
        local alpha = 0.25 * (1 - (i - 1) / 3)
        local o = math.floor(size * i / 3)
        local t = Tex(frame, "BACKGROUND", 0, 0, 0, alpha)
        t:SetPoint("BOTTOMLEFT", frame, "TOPLEFT", -o, 0)
        t:SetPoint("BOTTOMRIGHT", frame, "TOPRIGHT", o, 0)
        t:SetHeight(o)
        local b = Tex(frame, "BACKGROUND", 0, 0, 0, alpha)
        b:SetPoint("TOPLEFT", frame, "BOTTOMLEFT", -o, 0)
        b:SetPoint("TOPRIGHT", frame, "BOTTOMRIGHT", o, 0)
        b:SetHeight(o)
        local l = Tex(frame, "BACKGROUND", 0, 0, 0, alpha)
        l:SetPoint("TOPRIGHT", frame, "TOPLEFT", 0, 0)
        l:SetPoint("BOTTOMRIGHT", frame, "BOTTOMLEFT", 0, 0)
        l:SetWidth(o)
        local r = Tex(frame, "BACKGROUND", 0, 0, 0, alpha)
        r:SetPoint("TOPLEFT", frame, "TOPRIGHT", 0, 0)
        r:SetPoint("BOTTOMLEFT", frame, "BOTTOMRIGHT", 0, 0)
        r:SetWidth(o)
    end
end

local BTN_STYLES = {
    primary = {
        n = { bg = { A.r * 0.18, A.g * 0.18, A.b * 0.18, 1 }, bd = { A.r, A.g, A.b, 0.35 }, tx = { A.r, A.g, A.b } },
        h = { bg = { A.r * 0.26, A.g * 0.26, A.b * 0.26, 1 }, bd = { A.r, A.g, A.b, 0.60 }, tx = { 1, 1, 1 } },
    },
    danger = {
        n = { bg = { 0.18, 0.06, 0.06, 1 }, bd = { 0.50, 0.15, 0.15, 0.40 }, tx = { 0.90, 0.40, 0.40 } },
        h = { bg = { 0.25, 0.08, 0.08, 1 }, bd = { 0.70, 0.20, 0.20, 0.60 }, tx = { 1, 0.5, 0.5 } },
    },
    secondary = {
        n = { bg = { 0.14, 0.14, 0.17, 1 }, bd = { 0.24, 0.24, 0.28, 0.40 }, tx = { 0.85, 0.85, 0.87 } },
        h = { bg = { 0.18, 0.18, 0.21, 1 }, bd = { 0.30, 0.30, 0.35, 0.60 }, tx = { A.r, A.g, A.b } },
    },
}

local function PaintButton(b, state)
    local s = b.styleDef[state]
    b:SetBackdropColor(unpack(s.bg))
    b:SetBackdropBorderColor(unpack(s.bd))
    b.label:SetTextColor(unpack(s.tx))
end

local function Button(parent, text, w, h, style)
    local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
    b:SetSize(w, h)
    b:SetBackdrop(BACKDROP)
    b.label = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.label:SetPoint("CENTER")
    b.label:SetText(text)
    b.SetText = function(self, t) self.label:SetText(t) end
    b.SetStyle = function(self, st)
        self.styleDef = BTN_STYLES[st] or BTN_STYLES.secondary
        PaintButton(self, self:IsMouseOver() and "h" or "n")
    end
    b:SetScript("OnEnter", function(self) PaintButton(self, "h") end)
    b:SetScript("OnLeave", function(self) PaintButton(self, "n") end)
    b:SetStyle(style)
    return b
end

local function StyleScrollBar(sf)
    local bar = sf.ScrollBar
    if not bar then return end
    bar:SetWidth(12)
    if bar.Background then bar.Background:SetAlpha(0) end
    if bar.NineSlice then bar.NineSlice:SetAlpha(0) end
    local thumb = bar.ThumbTexture or bar.thumbTexture or (bar.GetThumbTexture and bar:GetThumbTexture())
    if thumb then
        thumb:SetColorTexture(A.r, A.g, A.b, 0.30)
        thumb:SetWidth(8)
    end
    if bar.ScrollUpButton then bar.ScrollUpButton:SetAlpha(0); bar.ScrollUpButton:SetHeight(1) end
    if bar.ScrollDownButton then bar.ScrollDownButton:SetAlpha(0); bar.ScrollDownButton:SetHeight(1) end
end

local function ProgressBar(parent, w, h)
    local b = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    b:SetSize(w, h)
    b.w = w
    Panel(b, { 0.06, 0.06, 0.08, 1 }, 0.6)
    b.fill = Tex(b, "ARTWORK", A.r, A.g, A.b, 0.75)
    b.fill:SetPoint("TOPLEFT", 1, -1)
    b.fill:SetPoint("BOTTOMLEFT", 1, 1)
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.text:SetPoint("CENTER", 0, 0)
    b.SetProgress = function(self, cur, goal, label)
        local pct = (goal and goal > 0) and math.min(cur / goal, 1) or 0
        if pct <= 0 then
            self.fill:Hide()
        else
            self.fill:SetWidth(math.max(1, (self.w - 2) * pct))
            self.fill:Show()
        end
        self.text:SetText(label or (cur .. " / " .. goal))
    end
    return b
end

-------------------------------------------------------------------------------
-- Data helpers
-------------------------------------------------------------------------------
-- Categories, in order. Those filled from the Legacy pane (OA.CONFIG.legacyCategories) are
-- listed last: their achievements are made at runtime from the game's Legacy data
-- (Legacy.lua), so they may be empty for a while after login.
local LEGACY_CATS, isLegacyCat = {}, {}
for _, c in ipairs(OA.CONFIG.legacyCategories or {}) do
    if not isLegacyCat[c.category] then
        isLegacyCat[c.category] = true
        LEGACY_CATS[#LEGACY_CATS + 1] = c.category
    end
end
local CATS, CAT_DEFS, MAX_POINTS, builtFor = {}, {}, 0, nil
local CAT_ORDER = { "Leveling", "Loyalty", "Wealth", "Quests", "Adventure", "Raids", "PvP", "Reputation",
    "Collections", "Exploration", "Feats", "Holidays" }
local function BuildCats()
    if builtFor == OA.achVersion and #CATS > 0 then return end
    builtFor = OA.achVersion
    wipe(CATS); wipe(CAT_DEFS)
    MAX_POINTS = 0
    for _, def in ipairs(OA.ACHIEVEMENTS) do
        if not CAT_DEFS[def.category] then
            CAT_DEFS[def.category] = {}
            if not isLegacyCat[def.category] then CATS[#CATS + 1] = def.category end
        end
        table.insert(CAT_DEFS[def.category], def)
        MAX_POINTS = MAX_POINTS + def.points
    end
    -- Known categories in a fixed order; any others keep the order they first appear in.
    local rank = {}
    for i, c in ipairs(CAT_ORDER) do rank[c] = i end
    local seen = {}
    for i, c in ipairs(CATS) do seen[c] = i end
    table.sort(CATS, function(a, b)
        local x, y = rank[a] or (100 + seen[a]), rank[b] or (100 + seen[b])
        return x < y
    end)
    for _, cat in ipairs(LEGACY_CATS) do
        CATS[#CATS + 1] = cat
        CAT_DEFS[cat] = CAT_DEFS[cat] or {}
    end
end
BuildCats()

local CAT_ICONS = {
    ["Raids"] = "INV_Misc_Head_Dragon_01",
    ["Collections"] = "Ability_Mount_WhiteTiger",
    ["Quests"] = "INV_Misc_Book_07",
    ["Wealth"] = "INV_Misc_Coin_01",
    ["PvP"] = "INV_BannerPVP_01",
    ["Reputation"] = "INV_Scroll_03",
    ["Exploration"] = "INV_Misc_Spyglass_03",
    ["Professions"] = "Trade_Tailoring",
    ["Feats"] = "INV_Misc_Gem_Diamond_02",
    ["Holidays"] = "INV_Holiday_Christmas_Present_01",
}
local function CatIcon(cat)
    if CAT_ICONS[cat] then return "Interface\\Icons\\" .. CAT_ICONS[cat] end
    local first = CAT_DEFS[cat] and CAT_DEFS[cat][1]
    return first and first.iconPath or "Interface\\Icons\\INV_Misc_QuestionMark"
end

-- An alt of mine being looked at whose records are in another guild's data (or I'm not in
-- a guild right now): { name, gkey }. nil for anyone in the current guild's data.
local altView

-- The guild data key a name's records come from (nil = the current guild).
local function ViewGkey(name)
    return altView and altView.name == name and altView.gkey or nil
end

local function MemberRecords(name)
    if ViewGkey(name) then return OA.RecordsIn(altView.gkey, name) or {} end
    local gd = OA.GuildData()
    return (gd and gd.members[name]) or {}
end

-- Search and filter (the header's search box and All / Earned / Not earned button).
local searchText = ""
local filterMode = "all"
local FILTER_NEXT = { all = "earned", earned = "todo", todo = "all" }
local FILTER_LABEL = { all = "All", earned = "Earned", todo = "Not earned" }

-- Each achievement's searchable text, lowercased once (until the achievement list changes).
local searchKeys, searchKeysFor = {}, nil
local function SearchKey(def)
    if searchKeysFor ~= OA.achVersion then
        wipe(searchKeys)
        searchKeysFor = OA.achVersion
    end
    local k = searchKeys[def]
    if not k then
        k = (def.name .. "\n" .. (def.desc or "") .. "\n" .. (def.group or "")):lower()
        searchKeys[def] = k
    end
    return k
end

local function PassesFilter(def, rec)
    -- Zones with no quests for this character aren't shown.
    if OA.Unavailable and not OA.IsEarnedRec(rec) and OA.Unavailable(def) then return false end
    if filterMode == "all" then return true end
    return (filterMode == "earned") == OA.IsEarnedRec(rec)
end

local function CatProgress(cat, name)
    local m = MemberRecords(name)
    local n = 0
    local defs = CAT_DEFS[cat] or {}
    local total = 0
    for _, def in ipairs(defs) do
        if OA.IsEarnedRec(m[def.id]) then
            n, total = n + 1, total + 1
        elseif not (OA.Unavailable and OA.Unavailable(def)) then
            total = total + 1
        end
    end
    return n, total
end

local function ClassHex(name)
    local info = OA.roster[name]
    local c = info and info.class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[info.class]
    if c then return Hex(c.r, c.g, c.b) end
    return "|cffd9d9de"
end

-- A secret achievement stays hidden until the person looking has earned it (or is looking
-- at someone who has).
local function Hidden(def, rec)
    if not def.secret or OA.IsEarnedRec(rec) then return false end
    return not OA.IsEarnedRec(OA.GetRecord(OA.Me(), def.id))
end
OA.IsHidden = Hidden

-- tt defaults to GameTooltip; chat links use ItemRefTooltip (ChatLinks.lua).
-- otherGuild: a card of my alt from another guild's data, where the current guild's
-- "earned by" and "still needs" lists say nothing about it.
local function AchTooltip(owner, def, rec, anchor, tt, canTrack, otherGuild)
    tt = tt or GameTooltip
    tt:SetOwner(owner, anchor or "ANCHOR_RIGHT")
    if Hidden(def, rec) then
        tt:AddLine("Secret Achievement", A.r, A.g, A.b)
        tt:AddLine("Nobody's telling. Keep your eyes open.", 1, 1, 1, true)
        local n = #OA.EarnedBy(def.id)
        if n > 0 then tt:AddLine(("%d guild member%s found it."):format(n, n == 1 and " has" or "s have"), 0.6, 0.6, 0.65) end
        tt:Show()
        return
    end
    tt:AddLine(def.name, A.r, A.g, A.b)
    tt:AddLine(def.desc, 1, 1, 1, true)
    tt:AddLine(def.category .. "  -  " .. def.points .. " points" .. (def.secret and "  -  secret" or ""), 0.6, 0.6, 0.65)
    if OA.IsEarnedRec(rec) then
        tt:AddLine("Earned " .. date("%d %b %Y", rec.t), 0.3, 1, 0.3)
    elseif OA.ZoneProblem and OA.ZoneProblem(def) then
        tt:AddLine(OA.ZoneProblem(def), 1, 0.5, 0.3, true)
    end
    local who = otherGuild and {} or OA.EarnedBy(def.id)
    if #who > 0 then
        tt:AddLine(" ")
        tt:AddLine(("Earned by %d guild member%s:"):format(#who, #who == 1 and "" or "s"), 0.85, 0.85, 0.87)
        for i = 1, math.min(#who, 10) do
            tt:AddLine("  " .. ClassHex(who[i].name) .. OA.ShortName(who[i].name) .. "|r  " ..
                MUTED_HEX .. date("%d %b", who[i].t) .. "|r")
        end
        if #who > 10 then tt:AddLine(("  ...and %d more"):format(#who - 10), 0.5, 0.5, 0.55) end
    end
    -- Raids and attunements: guildmates with the addon who still need it, online first.
    if not otherGuild and OA.WantsWhoNeeds and OA.WantsWhoNeeds(def) then
        local need = OA.StillNeeds(def.id)
        if #need > 0 then
            tt:AddLine(" ")
            tt:AddLine(("Still needed by %d:"):format(#need), 0.85, 0.85, 0.87)
            local parts = {}
            for i = 1, math.min(#need, 8) do
                local e = need[i]
                parts[#parts + 1] = ClassHex(e.name) .. OA.ShortName(e.name) .. "|r" ..
                    (e.online and "" or MUTED_HEX .. " (off)|r")
            end
            tt:AddLine("  " .. table.concat(parts, ", ") .. (#need > 8 and ("  ...and %d more"):format(#need - 8) or ""), 1, 1, 1, true)
        end
    end
    -- Looking at someone else's: whether I have it (not known when I'm not in a guild).
    if OA.GuildData() and rec ~= OA.GetRecord(OA.Me(), def.id) then
        local mine = OA.GetRecord(OA.Me(), def.id)
        if OA.IsEarnedRec(mine) then
            tt:AddLine("You earned it " .. date("%d %b %Y", mine.t), 0.3, 1, 0.3)
        else
            tt:AddLine("You haven't earned it yet.", 0.6, 0.6, 0.65)
        end
    end
    if tt == GameTooltip then
        tt:AddLine("Shift-click to link it in chat.", 0.45, 0.45, 0.5)
        if canTrack and OA.CanTrack(def) then
            tt:AddLine(OA.IsTracked(def.id) and "Right-click to stop tracking." or "Right-click to track it on screen.", 0.45, 0.45, 0.5)
        end
    end
    tt:Show()
end
OA.AchTooltip = AchTooltip

-------------------------------------------------------------------------------
-- Tracking: up to MAX_TRACKED of my unearned achievements shown on screen with progress
-- (OA.CharData().tracked, per character). Earned ones drop off by themselves.
-------------------------------------------------------------------------------
local function Tracked()
    local c = OA.db and OA.Me() and OA.CharData()
    if not c then return {} end
    c.tracked = c.tracked or {}
    return c.tracked
end

function OA.IsTracked(id)
    for _, t in ipairs(Tracked()) do if t == id then return true end end
    return false
end

-- Only my own automatic achievements with something to count are worth tracking.
function OA.CanTrack(def)
    if not def or def.kind == "chat" or def.secret then return false end
    if OA.IsEarnedRec(OA.GetRecord(OA.Me(), def.id)) then return false end
    local cur, goal = OA.Progress(def)
    return cur ~= nil and goal ~= nil
end

function OA.ToggleTrack(def)
    local list = Tracked()
    for i, t in ipairs(list) do
        if t == def.id then
            table.remove(list, i)
            OA.RefreshTracker()
            return
        end
    end
    if not OA.CanTrack(def) then return end
    if #list >= MAX_TRACKED then
        OA.Print(("You can track up to %d achievements. Right-click one to stop tracking it."):format(MAX_TRACKED))
        return
    end
    list[#list + 1] = def.id
    OA.RefreshTracker()
end

-------------------------------------------------------------------------------
-- Guild feed (IRC-style lines)
-------------------------------------------------------------------------------
-- A secret one I haven't found myself stays a secret (no name, no link).
local function FeedHidden(def)
    return def.secret and not OA.IsEarnedRec(OA.GetRecord(OA.Me(), def.id))
end

local function FeedLine(e, today)
    local ts = date(date("%Y%m%d", e.t) == today and "%H:%M" or "%b %d", e.t)
    local def = OA.byId[e.id]
    if FeedHidden(def) then
        return ("%s[%s]|r %s%s|r found %sa secret achievement|r %s(%d)|r"):format(
            MUTED_HEX, ts, ClassHex(e.name), OA.ShortName(e.name), ACCENT_HEX, MUTED_HEX, def.points)
    end
    local s = ("%s[%s]|r %s%s|r earned %s|Haddon:oaach:%s|h[%s]|h|r %s(%d)|r"):format(
        MUTED_HEX, ts, ClassHex(e.name), OA.ShortName(e.name), ACCENT_HEX, e.id, def.name, MUTED_HEX, def.points)
    return s
end

-- What a drawn line shows: a line whose key is unchanged needn't be drawn again.
local function FeedKey(e)
    return e.name .. "\1" .. e.id .. "\1" .. e.t .. (FeedHidden(OA.byId[e.id]) and "\1s" or "")
end

local function MarkFeedSeen()
    local newest = OA.FeedNewest()
    if newest and OA.db then OA.db.settings.feedSeen = newest.t end
end

local function FeedUnread()
    local newest = OA.FeedNewest()
    return newest ~= nil and OA.db ~= nil and newest.name ~= OA.Me()
        and newest.t > (OA.db.settings.feedSeen or 0)
end

-- How many of the new keys (oldest first) are already drawn at the bottom of the box, so
-- only the rest need adding; nil when the drawn lines don't line up (redraw them all).
local function FeedDrawn(old, keys)
    local m = old and #old or 0
    if m == 0 then return nil end
    local j
    for i = #keys, 1, -1 do
        if keys[i] == old[m] then j = i break end
    end
    if not j then return nil end
    for i = 1, math.min(m, j) - 1 do
        if keys[j - i] ~= old[m - i] then return nil end
    end
    return j
end

local function FillFeed(smf, limit)
    -- Look again whenever a record, the roster or the achievement list changed (or the day
    -- did: times show as "Dec 08" once they're not today).
    local today = date("%Y%m%d")
    local sig = table.concat({ OA.recVersion or 0, OA.rosterVersion or 0, OA.achVersion or 0,
        limit or 0, OA.GuildKey() and 1 or 0, today }, ":")
    if smf.sig == sig then return end
    smf.sig = sig
    if not OA.GuildKey() then
        smf:Clear()
        smf.keys = nil
        smf:AddMessage(MUTED_HEX .. "-- join a guild to see its feed --|r")
        return
    end
    local list = OA.GetFeed(limit)
    local keys = {}
    for i = #list, 1, -1 do keys[#keys + 1] = FeedKey(list[i]) end
    -- Usually something new arrived at the bottom: add just that, and leave the rest (and
    -- the reader's scroll position) alone. A new day or a roster change (names and class
    -- colours) redraws everything.
    local drawn = smf.day == today and smf.roster == OA.rosterVersion and FeedDrawn(smf.keys, keys)
    if drawn then
        for i = drawn + 1, #keys do smf:AddMessage(FeedLine(list[#list - i + 1], today)) end
        smf.keys = keys
        return
    end
    smf:Clear()
    smf.keys, smf.day, smf.roster = keys, today, OA.rosterVersion
    smf:AddMessage(MUTED_HEX .. "-- now talking in " .. ACCENT_HEX .. "#openachievement|r" .. MUTED_HEX .. " --|r")
    if #list == 0 then
        smf:AddMessage(MUTED_HEX .. "-- no achievements yet. be the first! --|r")
    end
    for i = #list, 1, -1 do smf:AddMessage(FeedLine(list[i], today)) end
    smf:ScrollToBottom()
end

local function MakeFeedBox(parent)
    local smf = CreateFrame("ScrollingMessageFrame", nil, parent)
    smf:SetFontObject(GameFontHighlightSmall)
    smf:SetJustifyH("LEFT")
    smf:SetFading(false)
    smf:SetMaxLines(250)
    smf:SetSpacing(2)
    if smf.SetIndentedWordWrap then smf:SetIndentedWordWrap(true) end
    smf:SetHyperlinksEnabled(true)
    smf:EnableMouseWheel(true)
    smf:SetScript("OnMouseWheel", function(self, delta)
        if IsShiftKeyDown() then
            if delta > 0 then self:ScrollToTop() else self:ScrollToBottom() end
        elseif delta > 0 then
            self:ScrollUp(); self:ScrollUp()
        else
            self:ScrollDown(); self:ScrollDown()
        end
    end)
    smf:SetScript("OnHyperlinkEnter", function(self, link)
        local id = link:match("oaach:([%w_]+)")
        local def = id and OA.byId[id]
        if def then AchTooltip(self, def, nil, "ANCHOR_CURSOR") end
    end)
    smf:SetScript("OnHyperlinkLeave", GameTooltip_Hide)
    smf:SetScript("OnHyperlinkClick", function(_, link)
        local id = link:match("oaach:([%w_]+)")
        local def = id and OA.byId[id]
        if not def then return end
        if IsShiftKeyDown() then OA.ShareAchievement(def) else OA.OpenMine("cat:" .. def.category) end
    end)
    return smf
end

-------------------------------------------------------------------------------
-- Main window state
-------------------------------------------------------------------------------
local f, content, scroll, feedPage, feedBox
local navItems = {}
local navLabels = {}
local view = "summary"  -- "summary", "chars", "cat:<category>", "feed" or "board"
local viewing           -- member being looked at (nil = me)

-- Simple widget pools, refilled on every refresh.
local pools = {}
local function Pool(make)
    local p = { items = {}, used = 0 }
    pools[#pools + 1] = p
    return function()
        p.used = p.used + 1
        local it = p.items[p.used]
        if not it then
            it = make()
            p.items[p.used] = it
        end
        it:ClearAllPoints()
        if it.fullWidth then
            it:SetWidth(CW)
            -- Rows rearrange themselves for a narrow window (once per width change).
            if it.Fit and it.fitW ~= CW then
                it.fitW = CW
                it:Fit(CW)
            end
        end
        it:Show()
        return it
    end, p
end

local function Release(p)
    for _, it in ipairs(p.items) do it:Hide() end
    p.used = 0
end

local function ReleaseAll()
    for _, p in ipairs(pools) do Release(p) end
end

local AcquireHeader = Pool(function()
    local h = content:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    h:SetJustifyH("LEFT")
    Color(h, C.textHeader)
    return h
end)

local AcquireNote = Pool(function()
    local h = content:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    h:SetJustifyH("LEFT")
    return h
end)

local function SectionHeader(text, y)
    local h = AcquireHeader()
    h:SetPoint("TOPLEFT", content, "TOPLEFT", 4, -y)
    h:SetText(text)
    return y + 28
end

local function Note(text, x, y, color, rightAlign)
    local n = AcquireNote()
    if rightAlign then
        n:SetPoint("TOPRIGHT", content, "TOPLEFT", x, -y)
    else
        n:SetPoint("TOPLEFT", content, "TOPLEFT", x, -y)
    end
    n:SetText(text)
    Color(n, color or C.textDesc)
    return n
end

-------------------------------------------------------------------------------
-- Achievement cards
-------------------------------------------------------------------------------
local AcquireCard = Pool(function()
    local r = CreateFrame("Frame", nil, content, "BackdropTemplate")
    r:SetSize(CW, CARD_H)
    r.fullWidth = true
    r:SetBackdrop(BACKDROP)

    r.edge = Tex(r, "ARTWORK", A.r, A.g, A.b, 0.9)
    r.edge:SetWidth(3)
    r.edge:SetPoint("TOPLEFT", 1, -1)
    r.edge:SetPoint("BOTTOMLEFT", 1, 1)

    r.icon = r:CreateTexture(nil, "ARTWORK")
    r.icon:SetSize(38, 38)
    r.icon:SetPoint("LEFT", 12, 0)
    r.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)

    r.name = r:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    r.name:SetPoint("TOPLEFT", r.icon, "TOPRIGHT", 10, -1)
    r.name:SetJustifyH("LEFT")

    r.desc = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    r.desc:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -3)
    r.desc:SetPoint("RIGHT", r, "RIGHT", -150, 0)
    r.desc:SetJustifyH("LEFT")
    r.desc:SetWordWrap(false)

    r.pbox = CreateFrame("Frame", nil, r, "BackdropTemplate")
    r.pbox:SetSize(40, 40)
    r.pbox:SetPoint("RIGHT", -8, 0)
    r.pbox:SetBackdrop(BACKDROP)
    r.pts = r.pbox:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    r.pts:SetPoint("CENTER", 0, 0)

    r.date = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    r.date:SetPoint("TOPRIGHT", r.pbox, "TOPLEFT", -10, -2)

    -- Bottom of the card, under the text column (icon: 12 + 38 wide, then a 10 gap).
    r.prog = ProgressBar(r, 200, 12)
    r.prog:SetPoint("BOTTOMLEFT", r, "BOTTOMLEFT", 60, 7)


    r.track = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    r.track:SetPoint("BOTTOMRIGHT", r.pbox, "BOTTOMLEFT", -10, 2)
    r.track:SetText("Tracking")
    r.track:SetTextColor(A.r, A.g, A.b)

    -- Narrow: the date and "Tracking" make way for the description (they're in the tooltip).
    function r:Fit(w)
        local narrow = w < 420
        self.desc:SetPoint("RIGHT", self, "RIGHT", narrow and -56 or -150, 0)
        self.date:SetAlpha(narrow and 0 or 1)
        self.track:SetAlpha(narrow and 0 or 1)
        local bw = math.max(40, math.min(200, w - 120))
        self.prog:SetWidth(bw)
        self.prog.w = bw
    end

    r:EnableMouse(true)
    r:SetScript("OnEnter", function(self)
        if self.legacy then
            -- The game's own achievement tooltip, with every criterion.
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            local link = GetAchievementLink and GetAchievementLink(self.legacy.id)
            if link then
                GameTooltip:SetHyperlink(link)
            else
                GameTooltip:AddLine(self.legacy.name, LB.r, LB.g, LB.b)
                GameTooltip:AddLine(self.legacy.desc, 1, 1, 1, true)
            end
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine(("Legacy Challenge  -  %d Legacy Points (account-wide)"):format(self.legacy.points), LB.r, LB.g, LB.b)
            if link then GameTooltip:AddLine("Shift-click to link it in chat.", 0.45, 0.45, 0.5) end
            GameTooltip:Show()
            return
        end
        AchTooltip(self, self.def, self.rec, nil, nil, self.mine, altView ~= nil and viewing == altView.name)
    end)
    r:SetScript("OnMouseUp", function(self, mouse)
        if self.legacy then
            local link = IsShiftKeyDown() and GetAchievementLink and GetAchievementLink(self.legacy.id)
            if link then
                if not ChatEdit_InsertLink(link) then ChatFrame_OpenChat(link) end
            end
            return
        end
        if not self.def or Hidden(self.def, self.rec) then return end
        if mouse == "RightButton" then
            if self.mine then
                OA.ToggleTrack(self.def)
                OA.UI_Refresh()
            end
        elseif IsShiftKeyDown() then
            OA.ShareAchievement(self.def)
        end
    end)
    r:SetScript("OnLeave", GameTooltip_Hide)
    return r
end)

-- With a progress bar the name and description move up to make room for it at the
-- bottom; without one they sit level with the icon.
local function CardBar(r, show)
    r.name:ClearAllPoints()
    if show then
        r.name:SetPoint("TOPLEFT", r, "TOPLEFT", 60, -6)
        r.prog:Show()
    else
        r.name:SetPoint("TOPLEFT", r.icon, "TOPRIGHT", 10, -1)
        r.prog:Hide()
    end
end

local function FillCard(r, def, rec, isMe)
    local earned = OA.IsEarnedRec(rec)
    r.def, r.rec, r.legacy, r.mine = def, rec, nil, isMe
    r.edge:SetColorTexture(A.r, A.g, A.b, 0.9)
    r.prog.fill:SetColorTexture(A.r, A.g, A.b, 0.75)
    r.track:SetShown(isMe and not earned and OA.IsTracked(def.id))
    local hidden = Hidden(def, rec)
    r.icon:SetTexture(hidden and "Interface\\Icons\\INV_Misc_QuestionMark" or def.iconPath)
    r.icon:SetDesaturated(not earned)
    r.icon:SetAlpha(earned and 1 or 0.55)
    r.name:SetText(hidden and "Secret Achievement" or def.name)
    r.desc:SetText(hidden and "Keep your eyes open..." or def.desc)
    r.pts:SetText(hidden and "?" or def.points)

    if earned then
        r:SetBackdropColor(0.15, 0.12, 0.20, 1)
        r:SetBackdropBorderColor(A.r, A.g, A.b, 0.35)
        r.edge:Show()
        Color(r.name, C.textHeader)
        Color(r.desc, C.textLabel)
        r.pbox:SetBackdropColor(A.r * 0.18, A.g * 0.18, A.b * 0.18, 1)
        r.pbox:SetBackdropBorderColor(A.r, A.g, A.b, 0.6)
        r.pts:SetTextColor(A.r, A.g, A.b)
        r.date:SetText(date("%b %d, %Y", rec.t))
        Color(r.date, C.textDesc)
    else
        r:SetBackdropColor(0.12, 0.12, 0.15, 1)
        r:SetBackdropBorderColor(C.border[1], C.border[2], C.border[3], C.border[4])
        r.edge:Hide()
        Color(r.name, C.textDesc)
        Color(r.desc, C.textMuted)
        r.pbox:SetBackdropColor(unpack(C.bgControl))
        r.pbox:SetBackdropBorderColor(C.border[1], C.border[2], C.border[3], 0.6)
        Color(r.pts, C.textMuted)
        r.date:SetText("")
    end

    local cur, goal
    if isMe and not earned then cur, goal = OA.Progress(def) end
    if cur and goal and goal > 1 then
        r.prog:SetProgress(math.min(cur, goal), goal)
        CardBar(r, true)
    else
        CardBar(r, false)
    end
end

-- A Legacy Challenge from the game (OA.LegacyOverview entry), drawn in blue.
local function FillLegacyCard(r, e)
    r.def, r.rec, r.legacy, r.mine = nil, nil, e, false
    local done = e.completed
    r.icon:SetTexture(e.icon or LEGACY_ICON)
    r.icon:SetDesaturated(not done)
    r.icon:SetAlpha(done and 1 or 0.55)
    r.name:SetText(e.name)
    r.desc:SetText(e.desc)
    r.pts:SetText(e.points)
    r.track:Hide()
    r.edge:SetColorTexture(LB.r, LB.g, LB.b, 0.9)
    r.prog.fill:SetColorTexture(LB.r, LB.g, LB.b, 0.75)
    if done then
        r:SetBackdropColor(0.11, 0.14, 0.20, 1)
        r:SetBackdropBorderColor(LB.r, LB.g, LB.b, 0.35)
        r.edge:Show()
        Color(r.name, C.textHeader)
        Color(r.desc, C.textLabel)
        r.pbox:SetBackdropColor(LB.r * 0.18, LB.g * 0.18, LB.b * 0.18, 1)
        r.pbox:SetBackdropBorderColor(LB.r, LB.g, LB.b, 0.6)
        r.pts:SetTextColor(LB.r, LB.g, LB.b)
        if e.t then
            r.date:SetText(date("%b %d, %Y", e.t) .. (e.mine and "" or "  (alt)"))
        else
            r.date:SetText(e.mine and "Completed" or "Completed (alt)")
        end
        Color(r.date, C.textDesc)
        CardBar(r, false)
    else
        r:SetBackdropColor(0.12, 0.12, 0.15, 1)
        r:SetBackdropBorderColor(C.border[1], C.border[2], C.border[3], C.border[4])
        r.edge:Hide()
        Color(r.name, C.textDesc)
        Color(r.desc, C.textMuted)
        r.pbox:SetBackdropColor(unpack(C.bgControl))
        r.pbox:SetBackdropBorderColor(C.border[1], C.border[2], C.border[3], 0.6)
        Color(r.pts, C.textMuted)
        r.date:SetText("")
        if e.critTotal > 1 and e.critDone then
            r.prog:SetProgress(e.critDone, e.critTotal)
            CardBar(r, true)
        else
            CardBar(r, false)
        end
    end
end

-------------------------------------------------------------------------------
-- Summary tiles
-------------------------------------------------------------------------------
local AcquireTile = Pool(function()
    local t = CreateFrame("Button", nil, content, "BackdropTemplate")
    t:SetHeight(46)
    t:SetBackdrop(BACKDROP)
    t.label = t:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    t.label:SetPoint("TOPLEFT", 10, -8)
    t.count = t:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    t.count:SetPoint("TOPRIGHT", -10, -9)
    t.bar = ProgressBar(t, 100, 10)
    t.bar:SetPoint("BOTTOMLEFT", 10, 9)
    t:SetScript("OnEnter", function(self)
        if self.key then self:SetBackdropBorderColor(A.r, A.g, A.b, 0.6) end
    end)
    t:SetScript("OnLeave", function(self)
        self:SetBackdropBorderColor(C.border[1], C.border[2], C.border[3], 0.6)
    end)
    t:SetScript("OnClick", function(self)
        if self.key then OA.OpenTo(self.key) end
    end)
    return t
end)

local function FillTile(t, w, label, cur, goal, key)
    t:SetWidth(w)
    t.bar:SetSize(w - 20, 10)
    t.bar.w = w - 20
    t:SetBackdropColor(unpack(C.bgCard))
    t:SetBackdropBorderColor(C.border[1], C.border[2], C.border[3], 0.6)
    t.label:SetText(label)
    Color(t.label, (cur >= goal and goal > 0) and C.textHeader or C.textLabel)
    t.count:SetText(cur .. " / " .. goal)
    Color(t.count, C.textDesc)
    t.bar:SetProgress(cur, goal, "")
    t.bar.fill:SetColorTexture(A.r, A.g, A.b, 0.75)
    t.key = key
end

-------------------------------------------------------------------------------
-- Collapsible group headers (the Legacy page). Groups start collapsed; what's opened stays
-- open until the next login.
-------------------------------------------------------------------------------
local GROUP_H = 50
local openGroups = {} -- [group name] = true while expanded
-- Looks like the rest of the window: the group's icon (like a card), a large title, and a
-- progress bar (like a tile); the right side says where the points stand and what a click does.
local AcquireGroupHeader = Pool(function()
    local h = CreateFrame("Button", nil, content, "BackdropTemplate")
    h:SetSize(CW, GROUP_H)
    h.fullWidth = true
    Panel(h, C.bgCard, 0.6)
    h.edge = Tex(h, "ARTWORK", LB.r, LB.g, LB.b, 0.9)
    h.edge:SetWidth(3)
    h.edge:SetPoint("TOPLEFT", 1, -1)
    h.edge:SetPoint("BOTTOMLEFT", 1, 1)

    h.icon = h:CreateTexture(nil, "ARTWORK")
    h.icon:SetSize(34, 34)
    h.icon:SetPoint("LEFT", 12, 0)
    h.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)

    h.title = h:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    h.title:SetPoint("TOPLEFT", h.icon, "TOPRIGHT", 10, 0)
    h.title:SetJustifyH("LEFT")
    h.title:SetWordWrap(false)

    h.bar = ProgressBar(h, 200, 10)
    h.bar:SetPoint("BOTTOMLEFT", h.icon, "BOTTOMRIGHT", 10, 1)
    h.bar.fill:SetColorTexture(LB.r, LB.g, LB.b, 0.75)
    h.count = h:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    h.count:SetPoint("LEFT", h.bar, "RIGHT", 8, 0)

    h.points = h:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    h.points:SetPoint("TOPRIGHT", -12, -9)
    h.points:SetJustifyH("RIGHT")
    h.points:SetTextColor(LB.r, LB.g, LB.b)
    h.sign = h:CreateTexture(nil, "OVERLAY")
    h.sign:SetSize(12, 12)
    h.sign:SetPoint("BOTTOMRIGHT", -12, 9)
    h.hint = h:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    h.hint:SetPoint("RIGHT", h.sign, "LEFT", -5, 0)
    h.hint:SetJustifyH("RIGHT")

    local hl = Tex(h, "HIGHLIGHT", LB.r, LB.g, LB.b, 0.08)
    hl:SetAllPoints()
    h:SetScript("OnEnter", function(self) self:SetBackdropBorderColor(LB.r, LB.g, LB.b, 0.6) end)
    h:SetScript("OnLeave", function(self) self:SetBackdropBorderColor(C.border[1], C.border[2], C.border[3], 0.6) end)
    -- Narrow window: the bar gets shorter, then the hint text goes (the +/- stays).
    function h:Fit(w)
        local barW = math.max(40, math.min(260, w - 56 - 200))
        self.bar:SetWidth(barW)
        self.bar.w = barW
        self.hint:SetShown(w >= 420)
        self.title:SetWidth(math.max(60, w - 56 - 170))
    end
    h:SetScript("OnClick", function(self)
        openGroups[self.group] = not openGroups[self.group] or nil
        OA.UI_Refresh()
    end)
    return h
end)

-- Draws one group's header at y; returns the new y and whether the group is open.
local function GroupHeader(name, icon, done, count, earned, total, y)
    local h = AcquireGroupHeader()
    h:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -y)
    h.group = name
    local open = openGroups[name] == true
    local finished = count > 0 and done >= count
    h.icon:SetTexture(icon or LEGACY_ICON)
    h.icon:SetDesaturated(done == 0)
    h.icon:SetAlpha(done == 0 and 0.6 or 1)
    h.title:SetText(name)
    Color(h.title, finished and C.textHeader or C.textLabel)
    h.fitW = nil
    h:Fit(CW)
    h.bar:SetProgress(done, count, "")
    h.count:SetText(done .. " / " .. count)
    Color(h.count, C.textDesc)
    h.points:SetText(("%d / %d Legacy Points"):format(earned, total))
    h.sign:SetTexture(open and "Interface\\Buttons\\UI-MinusButton-Up" or "Interface\\Buttons\\UI-PlusButton-Up")
    h.hint:SetText(open and "Click to collapse" or "Click to expand")
    Color(h.hint, C.textMuted)
    if finished then
        h:SetBackdropColor(0.11, 0.14, 0.20, 1) -- like a completed Legacy card
    else
        h:SetBackdropColor(unpack(C.bgCard))
    end
    h:SetBackdropBorderColor(C.border[1], C.border[2], C.border[3], 0.6)
    return y + GROUP_H + 6, open
end
local AcquireExpandAll = Pool(function()
    local b = Button(content, "Expand all", 96, 20, "secondary")
    b:SetScript("OnClick", function(self)
        if self.allOpen then
            wipe(openGroups)
        else
            for _, name in ipairs(self.names or {}) do openGroups[name] = true end
        end
        OA.UI_Refresh()
    end)
    return b
end)

-------------------------------------------------------------------------------
-- Leaderboard rows
-------------------------------------------------------------------------------
local BOARD_ROW_H, BOARD_TOP = 28, 20
local AcquireRow, rowPool = Pool(function()
    local r = CreateFrame("Button", nil, content)
    r:SetSize(CW, BOARD_ROW_H)
    r.fullWidth = true
    r.bg = Tex(r, "BACKGROUND", 1, 1, 1, 0.02)
    r.bg:SetAllPoints()
    local hl = Tex(r, "HIGHLIGHT", A.r, A.g, A.b, 0.10)
    hl:SetAllPoints()

    r.rank = r:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    r.rank:SetPoint("LEFT", 4, 0)
    r.rank:SetWidth(28)
    r.rank:SetJustifyH("RIGHT")

    r.name = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    r.name:SetPoint("LEFT", 44, 0)
    r.name:SetJustifyH("LEFT")

    r.bar = ProgressBar(r, 140, 8)
    r.bar:SetPoint("LEFT", 290, 0)

    r.count = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    r.count:SetPoint("LEFT", r.bar, "RIGHT", 8, 0)

    r.points = r:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    r.points:SetPoint("RIGHT", -10, 0)

    r.name:SetWordWrap(false)
    -- Narrow: the bar slides left, and goes when there's no room.
    function r:Fit(w)
        local barX = math.min(290, w - 258)
        local bar = barX >= 170
        self.bar:ClearAllPoints()
        self.bar:SetPoint("LEFT", math.max(barX, 0), 0)
        self.bar:SetAlpha(bar and 1 or 0)
        self.count:SetAlpha(bar and 1 or 0)
        self.name:SetWidth(math.max(40, (bar and barX or w - 60) - 50))
    end

    r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    r:SetScript("OnClick", function(self, button)
        if button == "RightButton" then
            if self.isChar and self.member ~= OA.Me() then
                GameTooltip:Hide()
                OA.HideCharacter(self.member)
                OA.UI_Refresh()
            end
            return
        end
        viewing = (self.member ~= OA.Me()) and self.member or nil
        local g = self.isChar and self.gkey or nil
        if g == OA.DataKey() then g = nil end
        altView = (viewing and g) and { name = viewing, gkey = g } or nil
        view = "summary"
        OA.UI_Refresh()
    end)
    -- Character rows: when they were last played, and what the clicks do.
    r:SetScript("OnEnter", function(self)
        if not self.isChar then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(OA.ShortName(self.member), A.r, A.g, A.b)
        if self.seen then GameTooltip:AddLine("Last played " .. date("%d %b %Y", self.seen), 0.85, 0.85, 0.87) end
        GameTooltip:AddLine("Click to see their achievements.", 0.45, 0.45, 0.5)
        if self.member ~= OA.Me() then
            GameTooltip:AddLine("Right-click to hide (it comes back when it logs in).", 0.45, 0.45, 0.5)
        end
        GameTooltip:Show()
    end)
    r:SetScript("OnLeave", GameTooltip_Hide)
    return r
end)
-- Rows are shared by the leaderboard, Characters and Recruitment: a reused row must not keep
-- a character row's click and tooltip behaviour.
do
    local acquire = AcquireRow
    AcquireRow = function()
        local r = acquire()
        r.isChar, r.gkey, r.seen = nil, nil, nil
        return r
    end
end

-------------------------------------------------------------------------------
-- Pages
-------------------------------------------------------------------------------
-- First run: a short welcome at the top of my summary until dismissed.
local WELCOME_H = 112
local AcquireWelcome = Pool(function()
    local w = CreateFrame("Frame", nil, content, "BackdropTemplate")
    w:SetSize(CW, WELCOME_H)
    w.fullWidth = true
    w:SetBackdrop(BACKDROP)
    w:SetBackdropColor(unpack(C.bgCard))
    w:SetBackdropBorderColor(A.r, A.g, A.b, 0.7)
    local icon = w:CreateTexture(nil, "ARTWORK")
    icon:SetSize(48, 48)
    icon:SetPoint("TOPLEFT", 12, -12)
    icon:SetTexture(OA_ICON)
    w.title = w:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    w.title:SetPoint("TOPLEFT", 72, -12)
    w.title:SetTextColor(A.r, A.g, A.b)
    w.title:SetText("Welcome to OpenAchievement")
    w.body = w:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    w.body:SetPoint("TOPLEFT", 72, -34)
    w.body:SetPoint("RIGHT", -12, 0)
    w.body:SetJustifyH("LEFT")
    w.body:SetSpacing(2)
    local ok = Button(w, "Got it", 90, 22)
    ok:SetPoint("BOTTOMRIGHT", -10, 8)
    ok:SetScript("OnClick", function()
        OA.db.settings.welcomed = true
        OA.UI_Refresh()
    end)
    local opts = Button(w, "Options", 90, 22)
    opts:SetPoint("RIGHT", ok, "LEFT", -6, 0)
    opts:SetScript("OnClick", function() if OA.OpenOptions then OA.OpenOptions() end end)
    return w
end)

local function DrawWelcome(y)
    local w = AcquireWelcome()
    w:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -y)
    local total = OA.AddonUserCount and OA.AddonUserCount() or 0
    local who = total > 0
        and ("%d guildmate%s already ha%s it, so their achievements show up here as they sync."):format(
            total, total == 1 and "" or "s", total == 1 and "s" or "ve")
        or "Nobody else in your guild has been seen with it yet: tell your guildmates!"
    w.body:SetText("Achievements you've already done are being picked up from the game, quietly. " ..
        "New ones pop up and go to guild chat (you can turn that off in Options). " .. who)
    return y + WELCOME_H + 10
end

local function DrawSummary(name, isMe)
    local y = 4
    if isMe and OA.db and OA.db.settings and not OA.db.settings.welcomed then
        y = DrawWelcome(y)
    end
    y = SectionHeader("Recent Achievements", y)
    local recent = OA.RecentFor(name, 4, ViewGkey(name))
    if #recent == 0 then
        Note(isMe and "Nothing earned yet. Get out there!" or "Nothing earned yet.", 6, y, C.textMuted)
        y = y + 24
    else
        local m = MemberRecords(name)
        for _, e in ipairs(recent) do
            local r = AcquireCard()
            r:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -y)
            FillCard(r, OA.byId[e.id], m[e.id], isMe)
            y = y + CARD_H + 6
        end
    end

    -- Mine: the closest unearned achievements.
    if isMe and OA.AlmostThere then
        local close = OA.AlmostThere(3)
        if #close > 0 then
            y = y + 12
            y = SectionHeader("Almost There", y)
            local m = MemberRecords(name)
            for _, e in ipairs(close) do
                local r = AcquireCard()
                r:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -y)
                FillCard(r, e.def, m[e.def.id], isMe)
                y = y + CARD_H + 6
            end
        end
    end

    local half = (CW - 8) / 2
    -- The guild's goal for the week (on everyone's summary, but not an alt's from another guild).
    if OA.WeeklyGoal and OA.GuildKey() and not ViewGkey(name) then
        y = y + 12
        y = SectionHeader("This Week in the Guild", y)
        local cur, goal, top, topN, ends = OA.WeeklyGoal()
        local t = AcquireTile()
        FillTile(t, CW, "Achievements earned by the guild this week", cur, goal)
        t:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -y)
        y = y + 54
        local days = math.max(0, math.ceil((ends - GetServerTime()) / 86400))
        local line = (cur >= goal and "Goal reached! " or "") ..
            ("%d day%s left."):format(days, days == 1 and "" or "s")
        if top then
            line = line .. ("  Most this week: %s%s|r (%d)."):format(ClassHex(top), OA.ShortName(top), topN)
        end
        Note(line, 6, y - 4, C.textDesc)
        y = y + 18
    end

    y = y + 12
    y = SectionHeader("Progress Overview", y)
    local pts, n = OA.StatsIn(ViewGkey(name), name)
    -- Someone else: what we have in common.
    if not isMe and OA.Compare and OA.GuildData() then
        local both, theirs, mineOnly = OA.Compare(name, OA.Me(), ViewGkey(name))
        Note(("You both have %d. They have %d you don't; you have %d they don't."):format(both, theirs, mineOnly),
            6, y - 4, C.textDesc)
        y = y + 18
    end
    local t1 = AcquireTile()
    FillTile(t1, half, "Achievements Earned", n, #OA.ACHIEVEMENTS)
    t1:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -y)
    local t2 = AcquireTile()
    local title, nextAt = OA.TitleFor(pts)
    FillTile(t2, half, "Points  -  " .. title, pts, MAX_POINTS)
    if nextAt then t2.count:SetText(pts .. " / " .. MAX_POINTS .. MUTED_HEX .. "  (next title at " .. nextAt .. ")|r") end
    t2:SetPoint("TOPLEFT", content, "TOPLEFT", half + 8, -y)
    y = y + 54

    -- The game's account-wide Legacy progress (mine only: it isn't shared with the guild).
    local ov = isMe and OA.LegacyOverview and OA.LegacyOverview()
    if ov then
        local t3 = AcquireTile()
        FillTile(t3, half, "Legacy Points (account)", ov.earned, ov.total, "legacy")
        t3.bar.fill:SetColorTexture(LB.r, LB.g, LB.b, 0.75)
        t3:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -y)
        local t4 = AcquireTile()
        FillTile(t4, half, "Legacy Challenges", ov.done, ov.count, "legacy")
        t4.bar.fill:SetColorTexture(LB.r, LB.g, LB.b, 0.75)
        t4:SetPoint("TOPLEFT", content, "TOPLEFT", half + 8, -y)
        y = y + 54
    end

    local tiles = {}
    for _, cat in ipairs(CATS) do
        local cur, goal = CatProgress(cat, name)
        tiles[#tiles + 1] = { cat, cur, goal, "cat:" .. cat }
    end
    for i, d in ipairs(tiles) do
        local t = AcquireTile()
        FillTile(t, half, d[1], d[2], d[3], d[4])
        local col = (i - 1) % 2
        t:SetPoint("TOPLEFT", content, "TOPLEFT", col * (half + 8), -y)
        if col == 1 or i == #tiles then y = y + 54 end
    end
    return y
end

local function DrawCategory(cat, name, isMe)
    local y = 0
    local m = MemberRecords(name)
    local defs = CAT_DEFS[cat] or {}
    if #defs == 0 and isLegacyCat[cat] then
        Note("These achievements appear once the game has loaded its Legacy data (a few seconds after login).",
            6, y, C.textMuted)
        return 24
    end
    local lastGroup, shown = nil, 0
    for _, def in ipairs(defs) do
        if PassesFilter(def, m[def.id]) then
            -- Achievements are grouped under their group's heading.
            if def.group and def.group ~= lastGroup then
                lastGroup = def.group
                y = SectionHeader(def.group, y + (y > 0 and 8 or 2))
            end
            local r = AcquireCard()
            r:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -y)
            FillCard(r, def, m[def.id], isMe)
            y = y + CARD_H + 6
            shown = shown + 1
        end
    end
    if shown == 0 and filterMode ~= "all" then
        Note(filterMode == "earned" and "Nothing earned here yet." or "Everything here is earned!", 6, y + 4, C.textMuted)
        y = y + 28
    end
    return y
end

-- Search across every category (secret ones stay hidden until earned).
local function DrawSearch(text, name, isMe)
    local y = 0
    local m = MemberRecords(name)
    local needle = text:lower()
    local shown = 0
    for _, cat in ipairs(CATS) do
        local first = true
        for _, def in ipairs(CAT_DEFS[cat] or {}) do
            local rec = m[def.id]
            if SearchKey(def):find(needle, 1, true) and not Hidden(def, rec) and PassesFilter(def, rec) then
                if first then
                    y = SectionHeader(cat, y + (y > 0 and 8 or 2))
                    first = false
                end
                local r = AcquireCard()
                r:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -y)
                FillCard(r, def, rec, isMe)
                y = y + CARD_H + 6
                shown = shown + 1
            end
        end
    end
    -- Legacy Challenges match too, except the groups that are already achievements above
    -- (Tradeskills): those would show up twice.
    local ov = OA.LegacyOverview and OA.LegacyOverview(true)
    if ov then
        local first = true
        for _, gname in ipairs(ov.order) do
            for _, e in ipairs(ov.groups[gname].category and {} or ov.groups[gname].list) do
                local passes = filterMode == "all" or (filterMode == "earned") == e.completed
                if passes and not e.category
                    and (e.name:lower():find(needle, 1, true) or e.desc:lower():find(needle, 1, true)) then
                    if first then
                        y = SectionHeader("Legacy Challenges", y + (y > 0 and 8 or 2))
                        first = false
                    end
                    local r = AcquireCard()
                    r:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -y)
                    FillLegacyCard(r, e)
                    y = y + CARD_H + 6
                    shown = shown + 1
                end
            end
        end
    end
    if shown == 0 then
        Note("Nothing matches \"" .. text .. "\".", 6, y + 4, C.textMuted)
        y = y + 28
    end
    return y, shown
end

-- Every Legacy Challenge in the game, by group, with account-wide Legacy Points.
local function DrawLegacy()
    local ov = OA.LegacyOverview and OA.LegacyOverview(true)
    if not ov then
        Note("The game's Legacy data isn't loaded yet (a few seconds after login), or this client has no Legacy system.",
            6, 4, C.textMuted)
        return 28
    end
    local y = 4
    local half = (CW - 8) / 2
    local t1 = AcquireTile()
    FillTile(t1, half, "Legacy Points", ov.earned, ov.total)
    t1.bar.fill:SetColorTexture(LB.r, LB.g, LB.b, 0.75)
    t1:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -y)
    local t2 = AcquireTile()
    FillTile(t2, half, "Challenges Completed", ov.done, ov.count)
    t2.bar.fill:SetColorTexture(LB.r, LB.g, LB.b, 0.75)
    t2:SetPoint("TOPLEFT", content, "TOPLEFT", half + 8, -y)
    y = y + 54

    -- Each group is a header that opens and closes (all closed at first, so the page is one
    -- screen of headings rather than a long scroll).
    local names, allOpen = {}, true
    for _, gname in ipairs(ov.order) do
        names[#names + 1] = gname
        if not openGroups[gname] then allOpen = false end
    end
    local toggle = AcquireExpandAll()
    toggle:SetPoint("TOPRIGHT", content, "TOPLEFT", CW, -y)
    toggle:SetText(allOpen and "Collapse all" or "Expand all")
    toggle.names, toggle.allOpen = names, allOpen
    Note("Click a heading to see its challenges.", 4, y + 4, C.textMuted)
    y = y + 28

    for _, gname in ipairs(ov.order) do
        local g = ov.groups[gname]
        local done, shownHere, icon = 0, 0, nil
        for _, e in ipairs(g.list) do
            if e.completed then
                done = done + 1
                icon = icon or e.icon
            end
            if g.category or filterMode == "all" or (filterMode == "earned") == e.completed then
                shownHere = shownHere + 1
            end
        end
        -- With a filter on, a group with nothing to show is left out.
        local open = false
        if shownHere > 0 then
            y, open = GroupHeader(gname, icon or (g.list[1] and g.list[1].icon), done, #g.list, g.earned, g.total, y)
        end
        if open and g.category then
            -- Already achievements of ours (Professions): one line pointing there
            -- instead of the same challenges a second time.
            local t = AcquireTile()
            FillTile(t, CW, "Shown as achievements in " .. g.category .. "  (click to open)", done, #g.list, "cat:" .. g.category)
            t.bar.fill:SetColorTexture(LB.r, LB.g, LB.b, 0.75)
            t:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -y)
            y = y + 54
        end
        for _, e in ipairs((open and not g.category) and g.list or {}) do
            if filterMode == "all" or (filterMode == "earned") == e.completed then
                if e.category then
                    -- Covered by a category of ours: a link to it instead of the same thing twice.
                    local t = AcquireTile()
                    FillTile(t, CW, e.name .. ": shown as achievements in " .. e.category .. "  (click to open)",
                        e.completed and e.critTotal or (e.critDone or 0), math.max(e.critTotal, 1), "cat:" .. e.category)
                    t.bar.fill:SetColorTexture(LB.r, LB.g, LB.b, 0.75)
                    t:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -y)
                    y = y + 54
                else
                    local r = AcquireCard()
                    r:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -y)
                    FillLegacyCard(r, e)
                    y = y + CARD_H + 6
                end
            end
        end
        if open then y = y + 8 end -- a little space before the next heading
    end
    return y
end

-------------------------------------------------------------------------------
-- Statistics: the game's own numbers for this character (WoW: Forever keeps these).
-------------------------------------------------------------------------------

local STAT_GROUPS = {
    { "Adventure", {
        { "Quests completed", 98 },
        { "Creatures killed", 107 },
        { "Killing blows", 1487 },
        { "Deaths", 60 },
        { "Deaths from falling", 114 },
        { "Deaths from Hogger", 594 },
        { "Talent respecs", 1149 },
    } },
    { "Dungeons & Raids", {
        { "Dungeons entered", 932 },
        { "Bosses killed", OA.BOSS_STATS },
        { "Raids entered", { 933, 934, 64184 } },
        { "Onyxia kills", 1098 },
        { "The Wild King kills (Hyjal Summit)", 63580 },
        { "Sonya Darkhallow kills (Barrow Deeps)", 63581 },
        { "Dungeon & raid deaths", 321 },
    } },
    { "Player vs. Player", {
        { "Honorable kills", "hk" },
        { "Battlegrounds won", 840 },
        { "Battlegrounds lost", 839 },
        { "Warsong Gulch flags captured", 395 },
        { "Deaths to players", 1501 },
        { "Duels won", 319 },
        { "Duels lost", 320 },
    } },
    { "Economy", {
        { "Gold acquired (lifetime)", "goldin" },
        { "Gold spent (lifetime)", "goldout" },
        { "Gold looted", 333, money = true },
        { "Gold from quests", 326, money = true },
        { "Most gold owned", 334, money = true },
        { "Auctions posted", 329 },
    } },
    { "Travel & Collections", {
        { "Flight paths taken", 349 },
        { "Hearthstone uses", 353 },
        { "Summons accepted", 2277 },
        { "Mounts owned", "mounts" },
        { "Pets owned", "pets" },
    } },
}

local AcquireStatRow = Pool(function()
    local r = CreateFrame("Button", nil, content)
    r:SetSize(CW, 22)
    r.fullWidth = true
    r.bg = Tex(r, "BACKGROUND", 1, 1, 1, 0.03)
    r.bg:SetAllPoints()
    r.hl = Tex(r, "HIGHLIGHT", A.r, A.g, A.b, 0.08)
    r.hl:SetAllPoints()
    r.label = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    r.label:SetPoint("LEFT", 10, 0)
    r.value = r:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    r.value:SetPoint("RIGHT", -10, 0)
    -- The next achievement this statistic leads to (click to open its page).
    r.next = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    r.next:SetPoint("LEFT", 270, 0)
    r.next:SetPoint("RIGHT", -110, 0)
    r.next:SetJustifyH("LEFT")
    r.next:SetWordWrap(false)
    function r:Fit(w) self.next:SetAlpha(w < 480 and 0 or 1) end
    r:SetScript("OnClick", function(self)
        if self.def then OA.OpenMine("cat:" .. self.def.category) end
    end)
    r:SetScript("OnEnter", function(self)
        if self.def then AchTooltip(self, self.def, OA.GetRecord(OA.Me(), self.def.id)) end
    end)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return r
end)

-- The smallest unearned, non-secret achievement that counts this statistic.
local STAT_KINDS = { mounts = "mounts", pets = "pets", hk = "hk", goldin = "goldin", goldout = "goldout" }
local function NextFor(src)
    local gd = OA.GuildData()
    local mine = gd and gd.members[OA.Me()] or {}
    local best
    for _, def in ipairs(OA.ACHIEVEMENTS) do
        local match = (STAT_KINDS[src] and def.kind == STAT_KINDS[src])
            or (type(src) == "number" and def.kind == "stat" and def.stat == src)
        if match and not def.secret and def.target and not OA.IsEarnedRec(mine[def.id])
            and (not best or def.target < best.target) then
            best = def
        end
    end
    return best
end

local function StatValue(s)
    local src = s[2]
    if src == "mounts" then return OA.MountCount() end
    if src == "pets" then return OA.PetCount() end
    if src == "hk" then return OA.HonorableKills() end
    if src == "goldin" then return OA.GoldAcquired() end
    if src == "goldout" then return OA.GoldSpent() end
    if s.money then return OA.MoneyStat(src) end
    return OA.Stat(src)
end

local function Commas(n)
    local s = tostring(math.floor(n))
    local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
    return (out:gsub("^,", ""))
end

local function DrawStats()
    local y = 0
    for _, g in ipairs(STAT_GROUPS) do
        y = SectionHeader(g[1], y + (y > 0 and 10 or 2))
        for i, s in ipairs(g[2]) do
            local r = AcquireStatRow()
            r:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -y)
            r.bg:SetAlpha(i % 2 == 0 and 0 or 1)
            r.label:SetText(s[1])
            Color(r.label, C.textLabel)
            r.value:SetText(Commas(StatValue(s)) .. (s.money and "g" or ""))
            r.value:SetTextColor(A.r, A.g, A.b)
            local nd = NextFor(s[2])
            r.def = nd
            r.next:SetText(nd and (MUTED_HEX .. "next:|r " .. nd.name .. MUTED_HEX .. " at " .. Commas(nd.target) .. "|r") or "")
            y = y + 22
        end
    end
    y = y + 8
    Note("These are the game's own statistics for this character. Some only count from when the game started recording them.",
        6, y, C.textMuted)
    return y + 24
end

local RANK_COLORS = { { 1, 0.82, 0 }, { 0.78, 0.8, 0.85 }, { 0.8, 0.5, 0.25 } }

-- Everyone in the guild, best first. Sorted again only when a record, the roster or the
-- achievement list changed (someone coming online only changes how a row is drawn).
local boardList, boardSig = {}, nil
local function BoardList()
    local gd = OA.GuildData()
    local sig = table.concat({ tostring(gd), OA.recVersion or 0, OA.rosterVersion or 0, OA.achVersion or 0 }, ":")
    if sig == boardSig then return boardList end
    boardSig = sig
    local seen = {}
    if gd then
        for name in pairs(gd.members) do
            if OA.IsMember(name) then seen[name] = true end
        end
    end
    for name in pairs(OA.roster) do seen[name] = true end
    boardList = {}
    for name in pairs(seen) do
        local pts, n = OA.MemberStats(name)
        boardList[#boardList + 1] = { name = name, pts = pts, n = n }
    end
    table.sort(boardList, function(a, b)
        if a.pts ~= b.pts then return a.pts > b.pts end
        return a.name < b.name
    end)
    return boardList
end

local function FillRow(r, i, e)
    r:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -(BOARD_TOP + (i - 1) * BOARD_ROW_H))
    r.member = e.name
    r.isChar, r.gkey, r.seen = nil, nil, nil
    r.bg:SetAlpha(i % 2 == 0 and 1 or 0)
    r.rank:SetText(i .. ".")
    local rc = RANK_COLORS[i]
    if rc then r.rank:SetTextColor(rc[1], rc[2], rc[3]) else Color(r.rank, C.textDesc) end
    local info = OA.roster[e.name]
    local shown = ClassHex(e.name) .. OA.ShortName(e.name) .. "|r"
    shown = shown .. MUTED_HEX .. "  " .. OA.TitleFor(e.pts) .. "|r"
    if e.name == OA.Me() then shown = shown .. MUTED_HEX .. " (you)|r" end
    if info and not info.online then shown = shown .. MUTED_HEX .. " - offline|r" end
    r.name:SetText(shown)
    local total = #OA.ACHIEVEMENTS
    r.bar:SetProgress(e.n, total, "")
    r.count:SetText(e.n .. " / " .. total)
    Color(r.count, C.textDesc)
    r.points:SetText(e.pts)
    r.points:SetTextColor(A.r, A.g, A.b)
end

-- Only the rows in view exist (a big guild has hundreds): drawn again as the page scrolls.
local function PlaceBoardRows()
    Release(rowPool)
    local list = boardList
    local top = scroll:GetVerticalScroll() or 0
    local h = scroll:GetHeight() or 0
    if h <= 0 then h = FRAME_H end
    local first = math.max(1, math.floor((top - BOARD_TOP) / BOARD_ROW_H) + 1)
    local last = math.min(#list, math.floor((top + h - BOARD_TOP) / BOARD_ROW_H) + 1)
    for i = first, last do FillRow(AcquireRow(), i, list[i]) end
end

local function DrawBoard()
    local list = BoardList()
    Note("MEMBER", 44, 2, C.textMuted)
    local barX = math.min(290, CW - 258) -- where the rows put their bar (see the rows' Fit)
    if barX >= 170 then Note("ACHIEVEMENTS", barX, 2, C.textMuted) end
    Note("POINTS", CW - 10, 2, C.textMuted, true)
    PlaceBoardRows()
    local y = BOARD_TOP + #list * BOARD_ROW_H
    if #list == 0 then
        Note("No guild members found yet.", 6, y, C.textMuted)
        y = y + 24
    end
    return y
end

-- My characters on this account (from this client's own saved data).
local function DrawChars()
    local list = OA.MyCharacters()
    Note("LEVEL", 32, 2, C.textMuted, true)
    Note("CHARACTER", 44, 2, C.textMuted)
    local barX = math.min(290, CW - 258) -- where the rows put their bar (see the rows' Fit)
    if barX >= 170 then Note("ACHIEVEMENTS", barX, 2, C.textMuted) end
    Note("POINTS", CW - 10, 2, C.textMuted, true)
    local total = #OA.ACHIEVEMENTS
    for i, e in ipairs(list) do
        local r = AcquireRow()
        r:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -(BOARD_TOP + (i - 1) * BOARD_ROW_H))
        r.member, r.isChar, r.gkey, r.seen = e.name, true, e.guild, e.seen
        r.bg:SetAlpha(i % 2 == 0 and 1 or 0)
        r.rank:SetText(e.level and tostring(e.level) or "")
        Color(r.rank, C.textDesc)
        local cc = e.class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[e.class]
        local shown = (cc and Hex(cc.r, cc.g, cc.b) or "|cffd9d9de") .. OA.ShortName(e.name) .. "|r"
        if e.me then shown = shown .. MUTED_HEX .. " (you)|r" end
        local g = OA.GuildLabel(e.guild)
        if e.me and g and not OA.GuildKey() then g = g .. ", left" end
        shown = shown .. MUTED_HEX .. "  " .. (g or "no guild") .. "|r"
        r.name:SetText(shown)
        r.bar:SetProgress(e.n, total, "")
        r.count:SetText(e.n .. " / " .. total)
        Color(r.count, C.textDesc)
        r.points:SetText(e.pts)
        r.points:SetTextColor(A.r, A.g, A.b)
    end
    local y = BOARD_TOP + #list * BOARD_ROW_H + 12
    Note("Log in on a character once (in a guild) and its achievements show here.", 6, y, C.textMuted)
    Note("Right-click one to hide it; it comes back the next time it logs in.", 6, y + 16, C.textMuted)
    return y + 40
end

local function ClassName(class)
    return (LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[class]) or class
end
-------------------------------------------------------------------------------
-- Recruitment page
-------------------------------------------------------------------------------
local AcquireStat = Pool(function()
    local s = CreateFrame("Frame", nil, content, "BackdropTemplate")
    s:SetSize((CW - 24) / 4, 54)
    Panel(s, C.bgCard, 0.6)
    s.value = s:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    s.value:SetPoint("TOPLEFT", 10, -9)
    s.value:SetTextColor(A.r, A.g, A.b)
    s.label = s:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    s.label:SetPoint("BOTTOMLEFT", 10, 9)
    Color(s.label, C.textDesc)
    return s
end)

local AcquireRecruit = Pool(function()
    local r = CreateFrame("Frame", nil, content)
    r:SetSize(CW, 24)
    r.fullWidth = true
    r.bg = Tex(r, "BACKGROUND", 1, 1, 1, 0.025)
    r.bg:SetAllPoints()
    r.date = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    r.date:SetPoint("LEFT", 8, 0)
    r.name = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    r.name:SetPoint("LEFT", 90, 0)
    r.level = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    r.level:SetPoint("LEFT", 250, 0)
    r.by = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    r.by:SetPoint("LEFT", 320, 0)
    r.btn = Button(r, "Remove", 54, 16, "danger")
    r.btn:SetPoint("RIGHT", -6, 0)
    function r:Fit(w)
        self.by:SetAlpha(w < 440 and 0 or 1)
        self.level:SetAlpha(w < 330 and 0 or 1)
    end
    return r
end)

local function DrawRecruitment()
    local list = OA.RecruitList()
    local now = GetServerTime()
    local month = date("%Y-%m")
    local total, levels, levelN, thisMonth = #list, 0, 0, 0
    local byRecruiter, byClass, monthBy = {}, {}, {}
    for _, e in ipairs(list) do
        if e.level then levels = levels + e.level; levelN = levelN + 1 end
        local inMonth = date("%Y-%m", e.t) == month
        if inMonth then thisMonth = thisMonth + 1 end
        if e.by then
            local b = byRecruiter[e.by] or { name = e.by, n = 0, recent = 0 }
            byRecruiter[e.by] = b
            b.n = b.n + 1
            if now - e.t <= 30 * 86400 then b.recent = b.recent + 1 end
            if inMonth then monthBy[e.by] = (monthBy[e.by] or 0) + 1 end
        end
        if e.class then byClass[e.class] = (byClass[e.class] or 0) + 1 end
    end
    local active = 0
    for _, b in pairs(byRecruiter) do if b.recent > 0 then active = active + 1 end end

    -- Totals
    local y = 0
    local stats = {
        { total, "Total recruits" },
        { levelN > 0 and math.floor(levels / levelN + 0.5) or "-", "Average level" },
        { thisMonth, "This month" },
        { active, "Active recruiters (30d)" },
    }
    local cols = CW < 420 and 2 or 4
    local sw = (CW - 8 * (cols - 1)) / cols
    for i, st in ipairs(stats) do
        local s = AcquireStat()
        s:SetWidth(sw)
        local col, row = (i - 1) % cols, math.floor((i - 1) / cols)
        s:SetPoint("TOPLEFT", content, "TOPLEFT", col * (sw + 8), -(y + row * 62))
        s.value:SetText(st[1])
        s.label:SetText(st[2])
    end
    y = y + 62 * math.ceil(#stats / cols)

    -- Monthly goal
    local goal = OA.CONFIG.recruitGoal or 25
    local t = AcquireTile()
    FillTile(t, CW, ("Monthly goal - %s"):format(date("%B")), thisMonth, goal)
    t:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -y)
    y = y + 52
    local best, bestN = nil, 0
    for name, n in pairs(monthBy) do
        if n > bestN or (n == bestN and best and name < best) then best, bestN = name, n end
    end
    local msg
    if thisMonth >= goal then
        msg = GOLD_HEX .. "Goal passed!|r Recruiter of the Month: " ..
            (best and (ClassHex(best) .. OA.ShortName(best) .. "|r (" .. bestN .. ")") or "-")
    else
        msg = ("%d more recruits this month to unlock Recruiter of the Month."):format(goal - thisMonth)
        if best then msg = msg .. "  Leading: " .. ClassHex(best) .. OA.ShortName(best) .. "|r (" .. bestN .. ")" end
    end
    Note(msg, 4, y, C.textLabel)
    y = y + 26

    -- Recruiter leaderboard
    y = SectionHeader("Recruiter Leaderboard", y)
    local board = {}
    for _, b in pairs(byRecruiter) do board[#board + 1] = b end
    table.sort(board, function(a, b)
        if a.n ~= b.n then return a.n > b.n end
        return a.name < b.name
    end)
    if #board == 0 then
        Note("Nobody has recruited yet. Invite someone - it's logged when they join.", 6, y, C.textMuted)
        y = y + 24
    else
        Note("RECRUITER", 44, y, C.textMuted)
        Note("RECRUITS", 290, y, C.textMuted)
        Note("LAST 30 DAYS", CW - 10, y, C.textMuted, true)
        y = y + 18
        local top = board[1].n
        for i, b in ipairs(board) do
            local r = AcquireRow()
            r:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -y)
            r.member = b.name
            r.bg:SetAlpha(i % 2 == 0 and 1 or 0)
            r.rank:SetText(i .. ".")
            local rc = RANK_COLORS[i]
            if rc then r.rank:SetTextColor(rc[1], rc[2], rc[3]) else Color(r.rank, C.textDesc) end
            r.name:SetText(ClassHex(b.name) .. OA.ShortName(b.name) .. "|r")
            r.bar:SetProgress(b.n, top, "")
            r.count:SetText(b.n)
            Color(r.count, C.textDesc)
            r.points:SetText("+" .. b.recent)
            r.points:SetTextColor(A.r, A.g, A.b)
            y = y + 28
        end
    end

    -- Class breakdown
    y = SectionHeader("Recruits by Class", y + 10)
    local half = (CW - 8) / 2
    local i = 0
    for _, class in ipairs(OA.CLASSES) do
        local n = byClass[class] or 0
        i = i + 1
        local tile = AcquireTile()
        local c = RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
        FillTile(tile, half, (c and Hex(c.r, c.g, c.b) or "") .. ClassName(class) .. "|r", n, math.max(total, 1))
        tile.count:SetText(total > 0 and ("%d  (%d%%)"):format(n, math.floor(n / total * 100 + 0.5)) or "0")
        local col = (i - 1) % 2
        tile:SetPoint("TOPLEFT", content, "TOPLEFT", col * (half + 8), -y)
        if col == 1 or i == #OA.CLASSES then y = y + 52 end
    end

    -- Recent recruits
    y = SectionHeader("Recruitment Log", y + 10)
    if #list == 0 then
        Note("No recruits logged yet.", 6, y, C.textMuted)
        return y + 24
    end
    local officer = OA.IAmOfficer()
    for k, e in ipairs(list) do
        if k > 100 then break end
        local r = AcquireRecruit()
        r:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -y)
        r.bg:SetAlpha(k % 2 == 0 and 1 or 0)
        r.date:SetText(MUTED_HEX .. date("%b %d, %Y", e.t) .. "|r")
        local c = e.class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[e.class]
        r.name:SetText((c and Hex(c.r, c.g, c.b) or "|cffd9d9de") .. OA.ShortName(e.name) .. "|r")
        r.level:SetText(e.level and (MUTED_HEX .. "level " .. e.level .. "|r") or "")
        r.by:SetText(MUTED_HEX .. "by|r " .. (e.by and (ClassHex(e.by) .. OA.ShortName(e.by) .. "|r") or "?"))
        if officer then
            r.btn:SetScript("OnClick", function() OA.RemoveRecruit(e.name) end)
            r.btn:Show()
        else
            r.btn:Hide()
        end
        y = y + 24
    end
    return y
end

StaticPopupDialogs["OPENACHIEVEMENT_LOG_RECRUIT"] = {
    text = "Log a recruit\n\nType their name. If someone else recruited them, add a comma and the recruiter's name\n(officers only), e.g.  Bob Smith  or  Bob Smith, Alice Jones",
    button1 = ACCEPT or "Accept",
    button2 = CANCEL or "Cancel",
    hasEditBox = true,
    maxLetters = 60,
    OnAccept = function(self)
        local eb = self.editBox or self.EditBox
        if eb then OA.LogRecruitFromText(eb:GetText()) end
    end,
    EditBoxOnEnterPressed = function(self)
        OA.LogRecruitFromText(self:GetText())
        self:GetParent():Hide()
    end,
    EditBoxOnEscapePressed = function(self) self:GetParent():Hide() end,
    timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
}

-------------------------------------------------------------------------------
-- Main window
-------------------------------------------------------------------------------
local function PaintNav(name)
    local unread = FeedUnread()
    for _, item in ipairs(navItems) do
        local active = item.key == view
        item.isActive = active
        if active then
            item.bg:SetColorTexture(A.r * 0.08, A.g * 0.08, A.b * 0.08, 0.9)
            item.text:SetTextColor(A.r, A.g, A.b)
            item.icon:SetVertexColor(1, 1, 1)
            item.icon:SetDesaturated(false)
            item.activeBar:Show()
        else
            item.bg:SetColorTexture(0, 0, 0, 0)
            Color(item.text, C.textNav)
            item.icon:SetVertexColor(0.45, 0.45, 0.48)
            item.icon:SetDesaturated(true)
            item.activeBar:Hide()
        end
        local lit = false
        if item.cat then
            local cur, goal = CatProgress(item.cat, name)
            lit = goal > 0 and cur >= goal
        elseif item.key == "feed" then
            lit = unread
        end
        if lit then
            item.dot:SetColorTexture(A.r, A.g, A.b, 0.9)
        else
            item.dot:SetColorTexture(0.4, 0.4, 0.4, 0.25)
        end
    end
end

local function NavLabel(nav, text, anchor, gap)
    local l = nav:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    l:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 14, -gap)
    l:SetText(text)
    Color(l, C.textMuted)
    local holder = CreateFrame("Frame", nil, nav)
    holder:SetSize(NAV_W, 18)
    holder:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -gap)
    holder.label = l
    navLabels[#navLabels + 1] = holder
    return holder
end

local function NavItem(nav, key, label, icon, anchor, cat)
    local item = CreateFrame("Button", nil, nav)
    item:SetSize(NAV_W, NAV_ITEM_H)
    item:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, 0)
    item.key, item.cat = key, cat

    item.bg = Tex(item, "BACKGROUND", 0, 0, 0, 0)
    item.bg:SetPoint("TOPLEFT", 4, -1)
    item.bg:SetPoint("BOTTOMRIGHT", 0, 1)

    item.activeBar = Tex(item, "ARTWORK", A.r, A.g, A.b, 1)
    item.activeBar:SetWidth(3)
    item.activeBar:SetPoint("TOPLEFT", 0, 0)
    item.activeBar:SetPoint("BOTTOMLEFT", 0, 0)
    item.activeBar:Hide()

    item.icon = item:CreateTexture(nil, "OVERLAY")
    item.icon:SetSize(22, 22)
    item.icon:SetPoint("LEFT", 12, 0)
    item.icon:SetTexture(icon)
    local mask = item:CreateMaskTexture()
    mask:SetSize(20, 20)
    mask:SetPoint("CENTER", item.icon, "CENTER")
    mask:SetTexture(ROUND_MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    item.icon:AddMaskTexture(mask)

    item.text = item:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    item.dot = item:CreateTexture(nil, "OVERLAY")
    item.dot:SetSize(6, 6)
    item.dot:SetPoint("RIGHT", -12, 0)

    -- Stops short of the dot; a label that's too long is cut off, never drawn over it.
    item.text:SetPoint("LEFT", item.icon, "RIGHT", 8, 0)
    item.text:SetPoint("RIGHT", item.dot, "LEFT", -6, 0)
    item.text:SetJustifyH("LEFT")
    item.text:SetWordWrap(false)
    item.text:SetText(label)
    item.label = label
    local dmask = item:CreateMaskTexture()
    dmask:SetAllPoints(item.dot)
    dmask:SetTexture(ROUND_MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    item.dot:AddMaskTexture(dmask)

    item:SetScript("OnEnter", function(self)
        if not self.isActive then
            self.bg:SetColorTexture(0.11, 0.11, 0.14, 0.6)
            Color(self.text, C.textLabel)
            self.icon:SetVertexColor(0.75, 0.75, 0.78)
            self.icon:SetDesaturated(false)
        end
        if self.compact then -- icons only: the name in a tooltip
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:AddLine(self.label, 1, 1, 1)
            GameTooltip:Show()
        end
    end)
    item:SetScript("OnLeave", function()
        PaintNav(viewing or OA.Me())
        GameTooltip:Hide()
    end)
    item:SetScript("OnClick", function(self)
        view = self.key
        -- Picking a page ends a search, or the page would still show the search results.
        if searchText ~= "" or (f.search and (f.search:GetText() or "") ~= "") then
            searchText = ""
            if f.search then
                f.search:SetText("")
                f.search:ClearFocus()
            end
        end
        scroll:SetVerticalScroll(0)
        OA.UI_Refresh()
    end)
    navItems[#navItems + 1] = item
    return item
end

local function Build()
    f = CreateFrame("Frame", "OpenAchievementFrame", UIParent, "BackdropTemplate")
    f:SetSize(FRAME_W, FRAME_H)
    f:SetPoint("CENTER")
    f:SetFrameStrata("HIGH")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    Panel(f, C.bgFrame, 0.8)
    DropShadow(f, 8)
    AccentLine(f)
    tinsert(UISpecialFrames, "OpenAchievementFrame")
    f:Hide()

    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -2, -2)
    close:SetFrameLevel(f:GetFrameLevel() + 30)

    -- Size, scale and place, all remembered (OA.db.settings.ui = { w, h, scale, x, y }):
    --   drag the window        move it
    --   drag the corner        resize it, to any size; the pages rearrange to fit (narrow: the
    --                          side list shows icons only; short: the side list scrolls too)
    --   Shift+drag the corner  scale everything (text included), 70% to 140%
    --   double-click corner    back to the normal size and scale
    -- The scale is also a slider in the options (OA.SetUIScale).
    local MIN_SCALE, MAX_SCALE = 0.7, 1.4
    -- Just enough to keep the corner and a few rows usable; no real upper limit (the window
    -- stays on screen).
    local MIN_W, MIN_H, MAX_W, MAX_H = 340, 240, 4000, 4000
    local COMPACT_W = 600 -- narrower than this: the side list shows icons only
    local ui = OA.db.settings.ui
    if type(ui) ~= "table" then
        ui = { scale = tonumber(OA.db.settings.uiScale) } -- 0.1.2 kept only the scale
        OA.db.settings.ui = ui
    end
    OA.db.settings.uiScale = nil
    local function Num(v, lo, hi, default)
        v = tonumber(v)
        if not v or v ~= v then return default end
        return math.min(hi, math.max(lo, v))
    end
    local function SavePlace()
        local left, top = f:GetLeft(), f:GetTop()
        if left and top then ui.x, ui.y = left, top end
    end
    local function PlaceAt(x, y)
        f:ClearAllPoints()
        f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, y)
    end
    f:SetScale(Num(ui.scale, MIN_SCALE, MAX_SCALE, 1))
    f:SetSize(Num(ui.w, MIN_W, MAX_W, FRAME_W), Num(ui.h, MIN_H, MAX_H, FRAME_H))
    if tonumber(ui.x) and tonumber(ui.y) then
        PlaceAt(ui.x, ui.y)
    end
    f:SetResizable(true)
    if f.SetResizeBounds then
        f:SetResizeBounds(MIN_W, MIN_H, MAX_W, MAX_H)
    else
        if f.SetMinResize then f:SetMinResize(MIN_W, MIN_H) end
        if f.SetMaxResize then f:SetMaxResize(MAX_W, MAX_H) end
    end
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        SavePlace()
    end)

    -- The pages are redrawn for the new size, at most every 0.05 s while dragging.
    local redrawQueued = false
    local Layout -- the side list's wide/compact layout (set up with the side list below)
    local function OnResized()
        local w = f:GetWidth()
        if not w or w <= 0 then return end
        if Layout then Layout(w < COMPACT_W) end
        -- The content is what's left of the window beside the side list (548 at normal size).
        CW = math.max(100, math.floor(w - navW - (FRAME_W - NAV_W - BASE_CW)))
        if content then content:SetWidth(CW) end
        if content and not redrawQueued then
            redrawQueued = true
            C_Timer.After(0.05, function()
                redrawQueued = false
                OA.UI_Refresh()
            end)
        end
    end
    f:SetScript("OnSizeChanged", OnResized)

    local function SetScaleKeepingCorner(s)
        s = Num(s, MIN_SCALE, MAX_SCALE, 1)
        local old = f:GetScale()
        if math.abs(s - old) < 0.001 then return end
        local left, top = f:GetLeft(), f:GetTop()
        f:SetScale(s)
        if left and top then PlaceAt(left * old / s, top * old / s) end
        ui.scale = s
        SavePlace()
    end
    f.SetScaleKeepingCorner = SetScaleKeepingCorner

    local grip = CreateFrame("Button", nil, f)
    grip:SetSize(16, 16)
    grip:SetPoint("BOTTOMRIGHT", -3, 3)
    grip:SetFrameLevel(f:GetFrameLevel() + 30)
    grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
    grip:SetScript("OnMouseDown", function(self)
        if IsShiftKeyDown() then
            self.scaling = true
            self.startX = GetCursorPosition() / UIParent:GetEffectiveScale()
            self.startScale = f:GetScale()
            self:SetScript("OnUpdate", function()
                local cx = GetCursorPosition() / UIParent:GetEffectiveScale()
                -- The window's on-screen width follows the cursor.
                SetScaleKeepingCorner(self.startScale + (cx - self.startX) / f:GetWidth())
            end)
        else
            self.scaling = false
            f:StartSizing("BOTTOMRIGHT")
        end
    end)
    grip:SetScript("OnMouseUp", function(self)
        self:SetScript("OnUpdate", nil)
        if not self.scaling then
            f:StopMovingOrSizing()
            ui.w, ui.h = f:GetWidth(), f:GetHeight()
            SavePlace()
        end
        if OA.RefreshOptions then OA.RefreshOptions() end
    end)
    f.ResetSize = function()
        f:SetSize(FRAME_W, FRAME_H)
        ui.w, ui.h = nil, nil
        SetScaleKeepingCorner(1)
        SavePlace()
        if OA.RefreshOptions then OA.RefreshOptions() end
    end
    grip:SetScript("OnDoubleClick", f.ResetSize)
    -- Closed mid-drag (Escape): the corner never sees its mouse-up, so end the drag here.
    f:HookScript("OnHide", function()
        if grip:GetScript("OnUpdate") then
            grip:SetScript("OnUpdate", nil)
            if OA.RefreshOptions then OA.RefreshOptions() end
        end
        if not grip.scaling then f:StopMovingOrSizing() end
    end)
    grip:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("Drag to resize the window.", 1, 1, 1)
        GameTooltip:AddLine("Shift+drag to scale it.", 1, 1, 1)
        GameTooltip:AddLine("Double-click for the normal size and scale.", 0.6, 0.6, 0.65)
        GameTooltip:Show()
    end)
    grip:SetScript("OnLeave", GameTooltip_Hide)

    -- Side nav. The list scrolls (mouse wheel) when the window is too short for it.
    local nav = CreateFrame("Frame", nil, f)
    nav:SetPoint("TOPLEFT", 4, -4)
    nav:SetPoint("BOTTOMLEFT", 4, 4)
    nav:SetWidth(NAV_W)
    local navBg = Tex(nav, "BACKGROUND", unpack(C.bgNav))
    navBg:SetAllPoints()
    local navDiv = Tex(nav, "ARTWORK", unpack(C.divider))
    navDiv:SetWidth(1)
    navDiv:SetPoint("TOPRIGHT")
    navDiv:SetPoint("BOTTOMRIGHT")

    local brand = CreateFrame("Frame", nil, nav)
    brand:SetHeight(40)
    brand:SetPoint("TOPLEFT")
    brand:SetPoint("TOPRIGHT")
    -- The logo's nameplate (512x128 texture, so 4:1); just the icon when the list is narrow.
    local brandLogo = brand:CreateTexture(nil, "OVERLAY")
    brandLogo:SetSize(NAV_W - 14, (NAV_W - 14) / 4)
    brandLogo:SetPoint("CENTER", 0, 0)
    brandLogo:SetTexture(MEDIA .. "Banner")
    local brandIcon = brand:CreateTexture(nil, "OVERLAY")
    brandIcon:SetSize(26, 26)
    brandIcon:SetPoint("CENTER", 0, 0)
    brandIcon:SetTexture(OA_ICON)
    brandIcon:Hide()
    local brandLine = Tex(brand, "ARTWORK", unpack(C.divider))
    brandLine:SetHeight(1)
    brandLine:SetPoint("BOTTOMLEFT", 8, 0)
    brandLine:SetPoint("BOTTOMRIGHT", -8, 0)

    local navScroll = CreateFrame("ScrollFrame", nil, nav)
    navScroll:SetPoint("TOPLEFT", brand, "BOTTOMLEFT")
    local navList = CreateFrame("Frame", nil, navScroll)
    navList:SetWidth(NAV_W)
    navScroll:SetScrollChild(navList)
    local top = CreateFrame("Frame", nil, navList)
    top:SetSize(1, 1)
    top:SetPoint("TOPLEFT", 0, 1)

    local listH = 0
    local function Label(text, anchor, gap)
        listH = listH + 18 + gap
        return NavLabel(navList, text, anchor, gap)
    end
    local function Item(...)
        listH = listH + NAV_ITEM_H
        return NavItem(navList, ...)
    end
    local anchor = Label("ACHIEVEMENTS", top, 8)
    anchor = Item("summary", "Summary", "Interface\\Icons\\INV_Scroll_03", anchor)
    anchor = Item("chars", "Characters", "Interface\\Icons\\INV_Misc_Head_Human_01", anchor)
    for _, cat in ipairs(CATS) do
        anchor = Item("cat:" .. cat, cat, CatIcon(cat), anchor, cat)
    end
    anchor = Label("LEGACY", anchor, 10)
    anchor = Item("legacy", "Legacy", LEGACY_ICON, anchor)   -- every Legacy challenge, dungeons included
    anchor = Item("stats", "Statistics", "Interface\\Icons\\INV_Misc_Book_09", anchor)
    anchor = Label("GUILD", anchor, 10)
    anchor = Item("feed", "Guild Feed", "Interface\\Icons\\INV_Misc_Note_01", anchor)
    anchor = Item("recruit", "Recruitment", "Interface\\Icons\\Ability_Warrior_BattleShout", anchor)
    Item("board", "Leaderboard", "Interface\\Icons\\INV_BannerPVP_01", anchor)
    listH = listH + 6
    navList:SetHeight(listH)

    local function ClampNavScroll(v)
        local maxV = math.max(0, listH - (navScroll:GetHeight() or 0))
        navScroll:SetVerticalScroll(math.min(maxV, math.max(0, v or navScroll:GetVerticalScroll() or 0)))
    end
    navScroll:EnableMouseWheel(true)
    navScroll:SetScript("OnMouseWheel", function(self, delta)
        ClampNavScroll((self:GetVerticalScroll() or 0) - delta * NAV_ITEM_H * 2)
    end)
    navScroll:SetScript("OnSizeChanged", function() ClampNavScroll() end)

    local pop = Button(nav, "Chat window", NAV_W - 24, 22, "secondary")
    pop:SetPoint("BOTTOM", 0, 10)
    pop:SetScript("OnClick", function() OA.ToggleFeed() end)

    -- Content area
    local cc = CreateFrame("Frame", nil, f)
    cc:SetPoint("BOTTOMRIGHT", -4, 4)

    -- Wide: names beside the icons. Compact (narrow window): icons only, names in tooltips,
    -- and the chat window button gives its room to the list (the Guild Feed page has one).
    local compactNow
    Layout = function(compact)
        if compact == compactNow then return end
        compactNow = compact
        navW = compact and 40 or NAV_W
        nav:SetWidth(navW)
        navList:SetWidth(navW)
        brandLogo:SetShown(not compact)
        brandIcon:SetShown(compact)
        pop:SetShown(not compact)
        navScroll:SetPoint("BOTTOMRIGHT", nav, "BOTTOMRIGHT", 0, compact and 4 or 40)
        for _, h in ipairs(navLabels) do
            h:SetWidth(navW)
            h.label:SetShown(not compact)
        end
        for _, item in ipairs(navItems) do
            item.compact = compact
            item:SetWidth(navW)
            item.text:SetShown(not compact)
            item.icon:ClearAllPoints()
            item.icon:SetPoint("LEFT", compact and 9 or 12, 0)
            item.dot:ClearAllPoints()
            if compact then
                item.dot:SetPoint("TOPRIGHT", -3, -3)
            else
                item.dot:SetPoint("RIGHT", -12, 0)
            end
        end
        cc:SetPoint("TOPLEFT", f, "TOPLEFT", navW + 6, -4)
        ClampNavScroll()
    end
    Layout((f:GetWidth() or FRAME_W) < COMPACT_W)

    local ccBg = Tex(cc, "BACKGROUND", unpack(C.bgContent))
    ccBg:SetAllPoints()

    f.title = cc:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    f.title:SetPoint("TOPLEFT", 16, -16)
    f.title:SetTextColor(A.r, A.g, A.b)
    f.title:SetJustifyH("LEFT")
    f.title:SetWordWrap(false)
    f.cc = cc

    f.sub = cc:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.sub:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -5)
    f.sub:SetJustifyH("LEFT")
    f.sub:SetWordWrap(false)
    Color(f.sub, C.textDesc)

    f.points = cc:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    f.points:SetPoint("TOPRIGHT", -44, -16)
    f.points:SetTextColor(A.r, A.g, A.b)
    local gem = cc:CreateTexture(nil, "OVERLAY")
    gem:SetSize(18, 18)
    gem:SetPoint("RIGHT", f.points, "LEFT", -5, 0)
    gem:SetTexture(OA_ICON)
    local gemTip = CreateFrame("Frame", nil, cc)
    gemTip:SetPoint("TOPLEFT", gem, "TOPLEFT")
    gemTip:SetPoint("BOTTOMRIGHT", f.points, "BOTTOMRIGHT")
    gemTip:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOMLEFT")
        GameTooltip:AddLine("Achievement Points", A.r, A.g, A.b)
        GameTooltip:AddLine("This character's achievements, shared with the guild.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    gemTip:SetScript("OnLeave", GameTooltip_Hide)

    -- Legacy Points: the game's own account-wide currency, kept apart from ours.
    f.lpoints = cc:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    f.lpoints:SetPoint("RIGHT", gem, "LEFT", -14, 0)
    f.lpoints:SetTextColor(LB.r, LB.g, LB.b)
    local rune = cc:CreateTexture(nil, "OVERLAY")
    rune:SetSize(18, 18)
    rune:SetPoint("RIGHT", f.lpoints, "LEFT", -5, 0)
    rune:SetTexture(LEGACY_ICON)
    rune:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    f.rune = rune
    local runeTip = CreateFrame("Button", nil, cc)
    runeTip:SetPoint("TOPLEFT", rune, "TOPLEFT")
    runeTip:SetPoint("BOTTOMRIGHT", f.lpoints, "BOTTOMRIGHT")
    runeTip:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOMLEFT")
        GameTooltip:AddLine("Legacy Points", LB.r, LB.g, LB.b)
        GameTooltip:AddLine("The game's account-wide Legacy Challenges. Spend them in the Legacy window.", 1, 1, 1, true)
        GameTooltip:AddLine("Click to see every challenge.", 0.45, 0.45, 0.5)
        GameTooltip:Show()
    end)
    runeTip:SetScript("OnLeave", GameTooltip_Hide)
    runeTip:SetScript("OnClick", function() OA.OpenTo("legacy") end)

    -- Search box and filter (achievement and Legacy pages).
    local search = CreateFrame("EditBox", nil, cc, "BackdropTemplate")
    search:SetSize(150, 20)
    search:SetPoint("TOPRIGHT", -152, -37)
    search:SetAutoFocus(false)
    search:SetFontObject("GameFontHighlightSmall")
    search:SetTextInsets(20, 6, 0, 0)
    Panel(search, C.bgControl, 0.6)
    local glass = search:CreateTexture(nil, "OVERLAY")
    glass:SetSize(12, 12)
    glass:SetPoint("LEFT", 5, 0)
    glass:SetTexture("Interface\\Common\\UI-Searchbox-Icon")
    glass:SetVertexColor(0.6, 0.6, 0.65)
    search.hint = search:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    search.hint:SetPoint("LEFT", 20, 0)
    search.hint:SetText("Search achievements")
    search:SetScript("OnEscapePressed", function(self)
        self:SetText("")
        self:ClearFocus()
    end)
    search:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    -- Searched once typing pauses (not on every key), or at once when cleared.
    local typed = 0
    local function ApplySearch(self)
        local t = (self:GetText() or ""):gsub("^%s+", ""):gsub("%s+$", "")
        if t ~= searchText then
            searchText = t
            scroll:SetVerticalScroll(0)
            OA.UI_Refresh()
        end
    end
    search:SetScript("OnTextChanged", function(self)
        self.hint:SetShown(self:GetText() == "")
        typed = typed + 1
        if (self:GetText() or "") == "" then
            ApplySearch(self)
            return
        end
        local mine = typed
        C_Timer.After(0.15, function()
            if mine == typed then ApplySearch(self) end
        end)
    end)
    f.search = search

    f.filter = Button(cc, FILTER_LABEL[filterMode], 76, 20, "secondary")
    f.filter:SetPoint("RIGHT", search, "LEFT", -6, 0)
    f.filter:SetScript("OnEnter", function(self)
        self.label:SetTextColor(A.r, A.g, A.b)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:AddLine("Show all, only earned, or only not-yet-earned achievements.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    f.filter:SetScript("OnLeave", function(self)
        self:SetStyle("secondary")
        GameTooltip:Hide()
    end)
    f.filter:SetScript("OnClick", function(self)
        filterMode = FILTER_NEXT[filterMode]
        self:SetText(FILTER_LABEL[filterMode])
        OA.UI_Refresh()
    end)

    f.legacyBtn = Button(cc, "Legacy window", 100, 18, "primary")
    f.legacyBtn:SetPoint("TOPRIGHT", -44, -38)
    f.legacyBtn:SetScript("OnClick", function() OA.OpenLegacyWindow() end)
    f.legacyBtn:Hide()

    f.back = Button(cc, "Back to mine", 100, 18, "primary")
    f.back:SetPoint("TOPRIGHT", -44, -38)
    f.back:SetScript("OnClick", function() viewing, altView = nil, nil; OA.UI_Refresh() end)

    f.logBtn = Button(cc, "Log a recruit", 100, 18, "primary")
    f.logBtn:SetPoint("TOPRIGHT", -44, -38)
    f.logBtn:SetScript("OnClick", function() StaticPopup_Show("OPENACHIEVEMENT_LOG_RECRUIT") end)
    f.logBtn:Hide()

    local headDiv = Tex(cc, "ARTWORK", unpack(C.divider))
    headDiv:SetHeight(1)
    headDiv:SetPoint("TOPLEFT", 8, -62)
    headDiv:SetPoint("TOPRIGHT", -8, -62)

    scroll = CreateFrame("ScrollFrame", "OpenAchievementScroll", cc, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 10, -70)
    scroll:SetPoint("BOTTOMRIGHT", -22, 8)
    StyleScrollBar(scroll)
    content = CreateFrame("Frame", nil, scroll)
    content:SetSize(CW, 1)
    scroll:SetScrollChild(content)
    scroll:HookScript("OnVerticalScroll", function()
        if view == "board" and f:IsShown() then PlaceBoardRows() end
    end)

    feedPage = CreateFrame("Frame", nil, cc)
    feedPage:SetPoint("TOPLEFT", 10, -70)
    feedPage:SetPoint("BOTTOMRIGHT", -10, 8)
    local fpBg = CreateFrame("Frame", nil, feedPage, "BackdropTemplate")
    fpBg:SetPoint("TOPLEFT")
    fpBg:SetPoint("BOTTOMRIGHT", 0, 30)
    Panel(fpBg, C.bgControl, 0.6)
    feedBox = MakeFeedBox(feedPage)
    feedBox:SetPoint("TOPLEFT", fpBg, "TOPLEFT", 8, -6)
    feedBox:SetPoint("BOTTOMRIGHT", fpBg, "BOTTOMRIGHT", -8, 6)
    local fpPop = Button(feedPage, "Pop out as chat window", 160, 20, "primary")
    fpPop:SetPoint("BOTTOMLEFT", 0, 2)
    fpPop:SetScript("OnClick", function() OA.SetFeedShown(true) end)
    local fpHint = feedPage:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    fpHint:SetPoint("LEFT", fpPop, "RIGHT", 12, 0)
    fpHint:SetText("Hover a name for details, click to open it. Shift+wheel jumps to top/bottom.")
    Color(fpHint, C.textMuted)
    fpHint:SetPoint("RIGHT", feedPage, "RIGHT", -4, 0)
    fpHint:SetJustifyH("LEFT")
    fpHint:SetWordWrap(false)
    feedPage:Hide()

    OnResized() -- the saved size: side list layout and content width, before the first draw
end

local function Refresh()
    BuildCats()
    ReleaseAll()
    f.title:SetTextColor(A.r, A.g, A.b)
    -- Legacy and Statistics are always this character's own (the game doesn't share them).
    if view == "legacy" or view == "stats" then viewing = nil end
    if not viewing then altView = nil end
    local me = OA.Me()
    local name = viewing or me
    local isMe = name == me
    local pts, n = OA.StatsIn(ViewGkey(name), name)
    local whose = isMe and "You have" or (OA.ShortName(name) .. " has")

    f.points:SetText(pts)
    local ov = OA.LegacyOverview and OA.LegacyOverview()
    f.lpoints:SetText(ov and ov.earned or "")
    f.rune:SetShown(ov ~= nil)

    local guildPage = view == "feed" or view == "board" or view == "recruit"
    local searchable = view == "summary" or view == "legacy" or view:sub(1, 4) == "cat:"
    local searching = searchable and searchText ~= ""
    f.search:SetShown(searchable)
    f.filter:SetShown(searchable and view ~= "summary" or searching)
    f.back:SetShown(not isMe and not guildPage and view ~= "legacy" and view ~= "stats" and view ~= "chars")
    f.logBtn:SetShown(view == "recruit" and OA.GuildKey() ~= nil)
    f.legacyBtn:SetShown(view == "legacy" and not searching and ToggleLegacySystemUI ~= nil)
    if f.legacyBtn:IsShown() then f.back:Hide() end
    scroll:SetShown(view ~= "feed")
    feedPage:SetShown(view == "feed")
    -- The search box sits where the header button would be when there isn't one, and the
    -- subtitle stops short of whatever is on its right.
    -- A narrow window gets a shorter search box, and the subtitle goes when there's no room.
    local ccW = f.cc:GetWidth() or (FRAME_W - NAV_W - 10)
    if ccW <= 0 then ccW = f:GetWidth() - navW - 10 end
    local sw = ccW < 460 and 96 or 150
    f.search:SetWidth(sw)
    local right = (f.back:IsShown() or f.legacyBtn:IsShown() or f.logBtn:IsShown()) and -152 or -44
    f.search:ClearAllPoints()
    f.search:SetPoint("TOPRIGHT", right, -37)
    if searchable then right = right - sw - (f.filter:IsShown() and 82 or 0) end
    f.sub:SetPoint("RIGHT", f.title:GetParent(), "RIGHT", right - 10, 0)
    f.sub:SetShown(ccW + right - 26 > 60)
    -- The title stops short of the points in the top right corner (about 190 wide).
    f.title:SetWidth(math.max(60, ccW - 16 - 190))

    local h = 0
    if view == "legacy" and not searching then
        f.title:SetText("Legacy")
        f.title:SetTextColor(LB.r, LB.g, LB.b)
        f.sub:SetText(ov and ("%d of %d Legacy Points, account-wide."):format(ov.earned, ov.total) or "Account-wide challenges from the game.")
        h = DrawLegacy()
    elseif view == "stats" then
        f.title:SetText("Statistics")
        f.sub:SetText("This character's numbers, from the game.")
        h = DrawStats()
    elseif searching then
        f.title:SetText("Search")
        local found
        h, found = DrawSearch(searchText, name, isMe)
        f.sub:SetText(("%d result%s for \"%s\"."):format(found, found == 1 and "" or "s", searchText))
    elseif view == "chars" then
        f.title:SetText("Characters")
        f.sub:SetText("Your characters on this account. Click one to see their achievements.")
        f.points:SetText((OA.StatsIn(nil, me)))
        h = DrawChars()
    elseif guildPage and not OA.GuildKey() then
        -- No guild: personal achievements are still earned, only the guild's pages are empty.
        f.title:SetText("OpenAchievement")
        f.sub:SetText("Join a guild to see its feed, leaderboard and recruits.")
    elseif not OA.GuildData() and not altView then
        f.title:SetText("OpenAchievement")
        f.sub:SetText("Loading your achievements...")
    elseif view == "feed" then
        f.title:SetText("Guild Feed")
        f.sub:SetText("Every achievement the guild has earned, newest at the bottom.")
        FillFeed(feedBox, 150)
        MarkFeedSeen()
    elseif view == "recruit" then
        f.title:SetText("Recruitment")
        f.sub:SetText("Invite someone and it's logged when they join. Or log one by hand.")
        f.points:SetText(OA.MemberStats(me))
        h = DrawRecruitment()
    elseif view == "board" then
        f.title:SetText("Leaderboard")
        f.sub:SetText("Click a name to see their achievements.")
        f.points:SetText(OA.MemberStats(me))
        h = DrawBoard()
    elseif view:sub(1, 4) == "cat:" then
        local cat = view:sub(5)
        local cur, goal = CatProgress(cat, name)
        f.title:SetText(cat)
        f.sub:SetText(("%s earned %d of %d in this category."):format(whose, cur, goal))
        h = DrawCategory(cat, name, isMe)
    else
        f.title:SetText(isMe and "Summary" or (OA.ShortName(name) .. "'s Achievements"))
        local where = ViewGkey(name) and ("  (%s)"):format(OA.GuildLabel(ViewGkey(name))
            and "in " .. OA.GuildLabel(ViewGkey(name)) or "no guild") or ""
        f.sub:SetText(("%s earned %d of %d achievements.%s"):format(whose, n, #OA.ACHIEVEMENTS, where))
        h = DrawSummary(name, isMe)
    end
    content:SetHeight(math.max(h, 1))
    PaintNav(view == "chars" and me or name)
end

-------------------------------------------------------------------------------
-- Pop-out chat window
-------------------------------------------------------------------------------
local mini

local function SaveMini()
    local s = OA.db.settings
    local point, _, rel, x, y = mini:GetPoint(1)
    s.feedPos = { point, rel, x, y }
    s.feedSize = { mini:GetWidth(), mini:GetHeight() }
end

local function BuildMini()
    mini = CreateFrame("Frame", "OpenAchievementFeed", UIParent, "BackdropTemplate")
    local s = OA.db.settings
    local size = s.feedSize or { 360, 150 }
    mini:SetSize(size[1], size[2])
    local pos = s.feedPos
    if pos then
        mini:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
    else
        mini:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 20, 260)
    end
    mini:SetFrameStrata("MEDIUM")
    mini:SetClampedToScreen(true)
    mini:SetMovable(true)
    mini:SetResizable(true)
    if mini.SetResizeBounds then
        mini:SetResizeBounds(160, 60, 4000, 4000)
    elseif mini.SetMinResize then
        mini:SetMinResize(160, 60)
    end
    mini:EnableMouse(true)
    mini:RegisterForDrag("LeftButton")
    mini:SetScript("OnDragStart", mini.StartMoving)
    mini:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); SaveMini() end)
    Panel(mini, { C.bgFrame[1], C.bgFrame[2], C.bgFrame[3], 0.85 }, 0.8)
    AccentLine(mini)

    local title = mini:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    title:SetPoint("TOPLEFT", 8, -7)
    title:SetText(ACCENT_HEX .. "#openachievement|r" .. MUTED_HEX .. "  achievements|r")

    local x = Button(mini, "x", 16, 16, "secondary")
    x:SetPoint("TOPRIGHT", -4, -4)
    x:SetScript("OnClick", function() OA.SetFeedShown(false) end)

    local open = Button(mini, "Open", 40, 16, "secondary")
    open:SetPoint("RIGHT", x, "LEFT", -4, 0)
    open:SetScript("OnClick", function() OA.OpenTo("feed") end)

    local div = Tex(mini, "ARTWORK", unpack(C.divider))
    div:SetHeight(1)
    div:SetPoint("TOPLEFT", 4, -23)
    div:SetPoint("TOPRIGHT", -4, -23)

    mini.box = MakeFeedBox(mini)
    mini.box:SetPoint("TOPLEFT", 8, -27)
    mini.box:SetPoint("BOTTOMRIGHT", -14, 6)

    local grip = CreateFrame("Button", nil, mini)
    grip:SetSize(12, 12)
    grip:SetPoint("BOTTOMRIGHT", -2, 2)
    grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
    grip:SetScript("OnMouseDown", function() mini:StartSizing("BOTTOMRIGHT") end)
    grip:SetScript("OnMouseUp", function() mini:StopMovingOrSizing(); SaveMini() end)
    mini:Hide()
end

local function RefreshMini()
    if not mini or not mini:IsShown() then return end
    FillFeed(mini.box, 60)
    MarkFeedSeen()
end

function OA.SetFeedShown(show)
    if not OA.db then return end
    if not mini then BuildMini() end
    OA.db.settings.feedShown = show and true or false
    if show then
        mini:Show()
        mini.box.sig = nil
        RefreshMini()
    else
        mini:Hide()
    end
    if f and f:IsShown() then PaintNav(viewing or OA.Me()) end
end

function OA.ToggleFeed()
    OA.SetFeedShown(not (mini and mini:IsShown()))
end

-------------------------------------------------------------------------------
-- Public
-------------------------------------------------------------------------------
-- The window's scale (the options slider). Kept for later if the window isn't built yet.
function OA.GetUIScale()
    if f then return f:GetScale() end
    local ui = OA.db and OA.db.settings.ui
    return (type(ui) == "table" and tonumber(ui.scale)) or tonumber(OA.db and OA.db.settings.uiScale) or 1
end

function OA.SetUIScale(s)
    s = tonumber(s)
    if not s or not OA.db then return end
    if f then return f.SetScaleKeepingCorner(s) end
    local st = OA.db.settings
    if type(st.ui) ~= "table" then st.ui = {} end
    st.ui.scale = math.min(1.4, math.max(0.7, s))
end

-- Normal size and scale, back in the middle of the screen.
function OA.ResetUI()
    if not OA.db then return end
    if f then
        f.ResetSize()
        f:ClearAllPoints()
        f:SetPoint("CENTER")
    end
    -- Emptied in place: the window keeps saving into this same table.
    if type(OA.db.settings.ui) == "table" then wipe(OA.db.settings.ui) else OA.db.settings.ui = {} end
    OA.db.settings.uiScale = nil
end

function OA.UI_Refresh()
    RefreshMini()
    if f and f:IsShown() then Refresh() end
end

function OA.OpenTo(key)
    if not f then Build() end
    view = key
    if not f:IsShown() then f:Show() end
    scroll:SetVerticalScroll(0)
    if key == "feed" then feedBox.sig = nil end
    Refresh()
end

-- Open one of my own pages (from a link, the tracker or a statistic: always about me).
function OA.OpenMine(key)
    viewing, altView = nil, nil
    OA.OpenTo(key)
end

-- Open a guild member's summary (nil or my own name: mine).
function OA.ViewMember(name)
    viewing = (name and name ~= OA.Me()) and name or nil
    altView = nil
    OA.OpenTo("summary")
end

function OA.ToggleUI()
    if not f then Build() end
    if f:IsShown() then
        f:Hide()
    else
        f:Show()
        scroll:SetVerticalScroll(0)
        feedBox.sig = nil
        Refresh()
    end
end

-------------------------------------------------------------------------------
-- On-screen tracker: the achievements I right-clicked to track, with live progress.
-- Drag the title to move it; click a line to open its category; right-click a line to
-- stop tracking it.
-------------------------------------------------------------------------------
local tracker
local TRACK_W, TRACK_LINE_H = 230, 30

local function BuildTracker()
    tracker = CreateFrame("Frame", "OpenAchievementTracker", UIParent, "BackdropTemplate")
    tracker:SetWidth(TRACK_W)
    tracker:SetFrameStrata("MEDIUM")
    tracker:SetClampedToScreen(true)
    tracker:SetMovable(true)
    tracker:EnableMouse(true)
    tracker:RegisterForDrag("LeftButton")
    Panel(tracker, { C.bgFrame[1], C.bgFrame[2], C.bgFrame[3], 0.85 }, 0.6)
    AccentLine(tracker)
    tracker:SetScript("OnDragStart", tracker.StartMoving)
    tracker:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, rel, x, y = self:GetPoint(1)
        OA.db.settings.trackerPos = { point, rel, x, y }
    end)
    local pos = OA.db.settings.trackerPos
    if pos then
        tracker:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
    else
        tracker:SetPoint("RIGHT", UIParent, "RIGHT", -60, 120)
    end

    tracker.title = tracker:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    tracker.title:SetPoint("TOPLEFT", 10, -8)
    tracker.title:SetText(ACCENT_HEX .. "OpenAchievement|r  " .. MUTED_HEX .. "tracking|r")
    tracker.lines = {}
end

local function TrackerLine(i)
    local l = tracker.lines[i]
    if l then return l end
    l = CreateFrame("Button", nil, tracker)
    l:SetSize(TRACK_W - 16, TRACK_LINE_H)
    l:SetPoint("TOPLEFT", 8, -26 - (i - 1) * TRACK_LINE_H)
    l:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    local hl = Tex(l, "HIGHLIGHT", A.r, A.g, A.b, 0.08)
    hl:SetAllPoints()
    l.icon = l:CreateTexture(nil, "ARTWORK")
    l.icon:SetSize(16, 16)
    l.icon:SetPoint("TOPLEFT", 2, -2)
    l.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    l.name = l:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    l.name:SetPoint("LEFT", l.icon, "RIGHT", 6, 0)
    l.name:SetPoint("RIGHT", -2, 0)
    l.name:SetJustifyH("LEFT")
    l.name:SetWordWrap(false)
    l.bar = ProgressBar(l, TRACK_W - 40, 11)
    l.bar:SetPoint("BOTTOMLEFT", 24, 1)
    l:SetScript("OnClick", function(self, mouse)
        if not self.def then return end
        if mouse == "RightButton" then
            OA.ToggleTrack(self.def)
            if f and f:IsShown() then OA.UI_Refresh() end
        else
            OA.OpenMine("cat:" .. self.def.category)
        end
    end)
    l:SetScript("OnEnter", function(self)
        if self.def then AchTooltip(self, self.def, nil, "ANCHOR_LEFT", nil, true) end
    end)
    l:SetScript("OnLeave", GameTooltip_Hide)
    tracker.lines[i] = l
    return l
end

function OA.RefreshTracker()
    if not OA.db then return end
    local list = Tracked()
    -- Earned or no longer known achievements drop off. (Legacy ones are only known a few
    -- seconds after login: they're kept, just not shown, until then.)
    local shown = {}
    for i = #list, 1, -1 do
        local def = OA.byId[list[i]]
        if (not def and OA.legacyLoaded) or (def and OA.IsEarnedRec(OA.GetRecord(OA.Me(), def.id))) then
            table.remove(list, i)
        end
    end
    for _, id in ipairs(list) do
        if OA.byId[id] then shown[#shown + 1] = id end
    end
    list = shown
    if #list == 0 then
        if tracker then tracker:Hide() end
        return
    end
    if not tracker then BuildTracker() end
    for i, id in ipairs(list) do
        local def = OA.byId[id]
        local l = TrackerLine(i)
        l.def = def
        l.icon:SetTexture(def.iconPath)
        l.name:SetText(def.name)
        local cur, goal = OA.Progress(def)
        cur, goal = cur or 0, goal or 1
        l.bar:SetProgress(math.min(cur, goal), goal)
        l:Show()
    end
    for i = #list + 1, #tracker.lines do tracker.lines[i]:Hide() end
    tracker:SetHeight(32 + #list * TRACK_LINE_H)
    tracker:Show()
end

-------------------------------------------------------------------------------
-- "Achievement earned" pop-up
-------------------------------------------------------------------------------
local toast
local toastQueue = {}
local TOAST_Y, TOAST_IN = -150, 0.25

local function ShowNextToast()
    local item = table.remove(toastQueue, 1)
    if not item then
        -- The last pop-up has gone: the offer to share goes with it.
        if OA.ClearPendingShare then OA.ClearPendingShare() end
        return
    end
    local def = item.def
    -- Something to share in guild chat: a Share button (the game only lets an addon post
    -- there from a click).
    local share = OA.db.settings.announce and IsInGuild() and OA.HasPendingShare and OA.HasPendingShare()
    toast.share:SetShown(share and true or false)
    toast.share:SetText("Share")
    toast.share:EnableMouse(true)
    toast.share:SetAlpha(1)
    toast.name:SetPoint("RIGHT", toast, "RIGHT", share and -132 or -58, 0)
    if item.head then
        toast.head:SetText(GOLD_HEX .. item.head .. "|r")
        toast:SetBackdropBorderColor(1, 0.82, 0, 0.8)
    else
        toast.head:SetText(ACCENT_HEX .. "ACHIEVEMENT EARNED|r")
        toast:SetBackdropBorderColor(A.r, A.g, A.b, 0.5)
    end
    if item.more then
        toast.icon:SetTexture(OA_ICON)
        toast.name:SetText(("and %d more achievements"):format(item.more))
        toast.points:SetText(item.points)
    else
        toast.icon:SetTexture(def.iconPath)
        toast.name:SetText(def.name)
        toast.points:SetText(def.points)
    end
    toast.elapsed, toast.settled = 0, false
    toast:SetAlpha(0)
    toast:Show()
    if not item.more then pcall(PlaySound, 888) end -- level-up fanfare
end

-- head: optional gold headline instead of "ACHIEVEMENT EARNED".
function OA.ShowToast(def, head)
    if not toast then
        toast = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
        toast:SetSize(360, 64)
        toast:SetPoint("TOP", 0, TOAST_Y)
        toast:SetFrameStrata("DIALOG")
        Panel(toast, { 0.09, 0.09, 0.12, 0.97 }, 0.8)
        toast:SetBackdropBorderColor(A.r, A.g, A.b, 0.5)
        DropShadow(toast, 6)
        AccentLine(toast)
        toast:Hide()
        -- Clicking the pop-up (not its Share button) just closes it.
        toast:EnableMouse(true)
        toast:SetScript("OnMouseUp", function(self)
            self:Hide()
            ShowNextToast()
        end)

        toast.icon = toast:CreateTexture(nil, "ARTWORK")
        toast.icon:SetSize(42, 42)
        toast.icon:SetPoint("LEFT", 11, 0)
        toast.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)

        toast.head = toast:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        toast.head:SetPoint("TOPLEFT", toast.icon, "TOPRIGHT", 10, -3)
        toast.head:SetText(ACCENT_HEX .. "ACHIEVEMENT EARNED|r")

        toast.name = toast:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
        toast.name:SetPoint("TOPLEFT", toast.head, "BOTTOMLEFT", 0, -5)
        toast.name:SetPoint("RIGHT", toast, "RIGHT", -58, 0)
        toast.name:SetJustifyH("LEFT")
        Color(toast.name, C.textHeader)

        local pbox = CreateFrame("Frame", nil, toast, "BackdropTemplate")
        pbox:SetSize(38, 38)
        pbox:SetPoint("RIGHT", -12, 0)
        Panel(pbox, { A.r * 0.18, A.g * 0.18, A.b * 0.18, 1 }, 0.6)
        pbox:SetBackdropBorderColor(A.r, A.g, A.b, 0.6)
        toast.points = pbox:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        toast.points:SetPoint("CENTER")
        toast.points:SetTextColor(A.r, A.g, A.b)

        -- Posts the unlock (and any others shown in this run of pop-ups) to guild chat.
        toast.share = Button(toast, "Share", 64, 22, "primary")
        toast.share:SetPoint("RIGHT", pbox, "LEFT", -8, 0)
        toast.share:Hide()
        toast.share:SetScript("OnClick", function(self)
            if OA.SharePending and OA.SharePending() then
                self:SetText("Shared")
                self:EnableMouse(false)
                self:SetAlpha(0.6)
            end
        end)
        toast.share:HookScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
            GameTooltip:AddLine("Share in guild chat", 1, 1, 1)
            GameTooltip:AddLine("Only while this pop-up is showing.", 0.6, 0.6, 0.65)
            GameTooltip:Show()
        end)
        toast.share:HookScript("OnLeave", GameTooltip_Hide)

        toast:SetScript("OnUpdate", function(self, elapsed)
            self.elapsed = self.elapsed + elapsed
            -- Stays while the mouse is on it (reaching for Share), then fades as usual.
            if self.elapsed > 4 and self:IsMouseOver() then self.elapsed = 4 end
            if self.elapsed < TOAST_IN then
                -- Fades in while sliding down into place (eased, so it settles softly).
                local p = self.elapsed / TOAST_IN
                p = 1 - (1 - p) * (1 - p)
                self:SetAlpha(p)
                self:SetPoint("TOP", 0, TOAST_Y + 14 * (1 - p))
            elseif not self.settled then
                self.settled = true
                self:SetAlpha(1)
                self:SetPoint("TOP", 0, TOAST_Y)
            end
            if self.elapsed > 5 then
                local a = 1 - (self.elapsed - 5)
                if a <= 0 then
                    self:Hide()
                    ShowNextToast()
                else
                    self:SetAlpha(a)
                end
            end
        end)
    end
    local last = toastQueue[#toastQueue]
    if last and last.more then
        last.more, last.points = last.more + 1, last.points + def.points
    elseif #toastQueue >= 2 then
        toastQueue[#toastQueue + 1] = { more = 1, points = def.points }
    else
        toastQueue[#toastQueue + 1] = { def = def, head = head }
    end
    if not toast:IsShown() then ShowNextToast() end
end
