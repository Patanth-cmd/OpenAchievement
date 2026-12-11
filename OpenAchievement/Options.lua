local _, OA = ...

-------------------------------------------------------------------------------
-- Options panel in the game's AddOns options (Esc > Options > AddOns), and /oa options.
-- Every option is also a slash command; this is the same settings with checkboxes.
-------------------------------------------------------------------------------
local OPTIONS = {
    { key = "announce",    label = "Offer to share my achievements in guild chat (one click)" },
    { key = "toast",       label = "Show a pop-up when I earn an achievement" },
    { key = "screenshot",  label = "Take a screenshot when I earn an achievement" },
    { key = "unitTooltip", label = "Show guildmates' points and titles in their tooltips", default = true },
    { key = "minimapHide", label = "Show the minimap button", inverted = true,
      after = function() if OA.UpdateMinimapButton then OA.UpdateMinimapButton() end end },
}

local panel, category, boxes

local function Get(o)
    local s = OA.db and OA.db.settings or {}
    local v = s[o.key]
    if v == nil then v = o.default or false end
    if o.inverted then return not v end
    return v and true or false
end

local function Set(o, on)
    if not (OA.db and OA.db.settings) then return end
    local v = on
    if o.inverted then v = not on end
    OA.db.settings[o.key] = v
    if o.after then o.after() end
end

local function Refresh()
    if not boxes then return end
    for _, cb in ipairs(boxes) do cb:SetChecked(Get(cb.option)) end
    if panel.scale and OA.GetUIScale then
        local v = OA.GetUIScale()
        panel.scale.setting = true
        panel.scale:SetValue(v)
        panel.scale.setting = false
        panel.scale.label:SetText(("Window scale: %d%%"):format(math.floor(v * 100 + 0.5)))
    end
    if panel.info then
        local total, online = 0, 0
        if OA.AddonUserCount then total, online = OA.AddonUserCount() end
        panel.info:SetText(("Version %s.  %d guildmate%s ha%s OpenAchievement (%d online now)."):format(
            OA.VERSION or "?", total, total == 1 and "" or "s", total == 1 and "s" or "ve", online))
    end
end

local function Build()
    OA.RefreshOptions = function() if panel and panel:IsShown() then Refresh() end end
    panel = CreateFrame("Frame")
    panel.name = "OpenAchievement"
    panel:Hide()

    local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText(OA.COLOR .. "OpenAchievement|r")

    local sub = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)
    sub:SetText("Guild achievements, shared with your guildmates.")

    boxes = {}
    local anchor = sub
    for i, o in ipairs(OPTIONS) do
        local cb = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
        cb:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", i == 1 and -2 or 0, i == 1 and -16 or -4)
        cb.option = o
        local label = cb:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        label:SetPoint("LEFT", cb, "RIGHT", 4, 1)
        label:SetText(o.label)
        cb:SetScript("OnClick", function(self) Set(self.option, self:GetChecked() and true or false) end)
        boxes[#boxes + 1] = cb
        anchor = cb
    end

    local open = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    open:SetSize(200, 24)
    open:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 4, -16)
    open:SetText("Open OpenAchievement")
    open:SetScript("OnClick", function()
        if OA.OpenTo then OA.OpenTo("summary") end
    end)

    -- Window scale (the corner of the window resizes it; Shift+drag there scales it too).
    local below = open
    local ok, slider = pcall(CreateFrame, "Slider", nil, panel, "OptionsSliderTemplate")
    if ok and slider then
        slider:SetPoint("TOPLEFT", open, "BOTTOMLEFT", 4, -30)
        slider:SetWidth(200)
        slider:SetMinMaxValues(0.7, 1.4)
        slider:SetValueStep(0.05)
        if slider.SetObeyStepOnDrag then slider:SetObeyStepOnDrag(true) end
        local low, high, text = slider.Low or slider.low, slider.High or slider.high, slider.Text or slider.text
        if low then low:SetText("70%") end
        if high then high:SetText("140%") end
        slider.label = text or slider:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        if not text then slider.label:SetPoint("BOTTOM", slider, "TOP", 0, 4) end
        slider:SetScript("OnValueChanged", function(self, v)
            v = math.floor(v * 20 + 0.5) / 20
            self.label:SetText(("Window scale: %d%%"):format(math.floor(v * 100 + 0.5)))
            if not self.setting and OA.SetUIScale then OA.SetUIScale(v) end
        end)
        panel.scale = slider

        local reset = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
        reset:SetSize(160, 22)
        reset:SetPoint("LEFT", slider, "RIGHT", 24, 0)
        reset:SetText("Reset window size")
        reset:SetScript("OnClick", function()
            if OA.ResetUI then OA.ResetUI() end
            Refresh()
        end)
        below = slider
    end

    panel.info = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    panel.info:SetPoint("TOPLEFT", below, "BOTTOMLEFT", 0, below == open and -14 or -24)
    panel.info:SetJustifyH("LEFT")

    local help = panel:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    help:SetPoint("TOPLEFT", panel.info, "BOTTOMLEFT", 0, -10)
    help:SetText("Type /oa for the window, /oa help for every command. Drag the window's corner to resize it.")

    panel:SetScript("OnShow", Refresh)

    -- The newer Settings API where the client has it, else the older Interface Options.
    local S = rawget(_G, "Settings")
    if type(S) == "table" and S.RegisterCanvasLayoutCategory and S.RegisterAddOnCategory then
        local ok, cat = pcall(S.RegisterCanvasLayoutCategory, panel, "OpenAchievement")
        if ok and cat then
            pcall(S.RegisterAddOnCategory, cat)
            category = cat
            return
        end
    end
    local add = rawget(_G, "InterfaceOptions_AddCategory")
    if add then pcall(add, panel) end
end

function OA.OpenOptions()
    if not panel then pcall(Build) end
    if not panel then return end
    local S = rawget(_G, "Settings")
    if category and type(S) == "table" and S.OpenToCategory then
        local id = category.GetID and category:GetID() or category.ID
        if pcall(S.OpenToCategory, id) then return end
    end
    local open = rawget(_G, "InterfaceOptionsFrame_OpenToCategory")
    if open then
        -- Called twice: the old panel often opens on the wrong page the first time.
        pcall(open, panel)
        pcall(open, panel)
    end
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", function() pcall(Build) end)
