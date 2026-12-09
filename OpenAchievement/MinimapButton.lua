-- OpenAchievement: a round button on the minimap's edge (no libraries needed), plus the
-- entry in the minimap's AddOns tray where the client has one.
--   Left-click   open or close the achievements window
--   Right-click  show or hide the #openachievement chat window
--   Drag         move it around the minimap
-- /oa minimap hides or shows it.
local _, OA = ...

local ICON = "Interface\\AddOns\\OpenAchievement\\Media\\Icon" -- same as the toc's IconTexture
local RADIUS_PAD = 10

local button

local function Settings()
    return OA.db and OA.db.settings or {}
end

-- Square minimaps (some UI replacements) put the button on the square's edge instead.
local function IsSquare()
    return GetMinimapShape and GetMinimapShape() == "SQUARE"
end

local function Place()
    if not button then return end
    local angle = math.rad(Settings().minimapAngle or 215)
    local x, y = math.cos(angle), math.sin(angle)
    local w = (Minimap:GetWidth() / 2) + RADIUS_PAD
    local h = (Minimap:GetHeight() / 2) + RADIUS_PAD
    if IsSquare() then
        local m = math.max(math.abs(x), math.abs(y))
        x, y = x / m, y / m
    end
    button:ClearAllPoints()
    button:SetPoint("CENTER", Minimap, "CENTER", x * w, y * h)
end

local function OnDragUpdate()
    local mx, my = Minimap:GetCenter()
    local scale = Minimap:GetEffectiveScale()
    local cx, cy = GetCursorPosition()
    cx, cy = cx / scale, cy / scale
    Settings().minimapAngle = math.deg(math.atan2(cy - my, cx - mx)) % 360
    Place()
end

local function ShowTooltip(owner)
    GameTooltip:SetOwner(owner, "ANCHOR_LEFT")
    GameTooltip:SetText("OpenAchievement", 1, 0.78, 0.22)
    local me = OA.Me and OA.Me()
    if me and OA.MemberStats then
        local points, count = OA.MemberStats(me)
        GameTooltip:AddLine(("%d achievements, %d points"):format(count or 0, points or 0), 1, 1, 1)
    end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine("|cffffd100Left-click|r  achievements", 0.8, 0.8, 0.8)
    GameTooltip:AddLine("|cffffd100Right-click|r  guild feed window", 0.8, 0.8, 0.8)
    GameTooltip:AddLine("|cffffd100Drag|r  move this button", 0.8, 0.8, 0.8)
    GameTooltip:Show()
end

local function OnClick(_, mouse)
    if mouse == "RightButton" then
        if OA.ToggleFeed then OA.ToggleFeed() end
    elseif OA.ToggleUI then
        OA.ToggleUI()
    end
end

local function Create()
    if button or not Minimap then return end
    local b = CreateFrame("Button", "OpenAchievementMinimapButton", Minimap)
    b:SetSize(31, 31)
    b:SetFrameStrata("MEDIUM")
    b:SetFrameLevel(8)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:RegisterForDrag("LeftButton")
    b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

    local bg = b:CreateTexture(nil, "BACKGROUND")
    bg:SetSize(20, 20)
    bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    bg:SetPoint("TOPLEFT", 7, -5)

    local icon = b:CreateTexture(nil, "ARTWORK")
    icon:SetSize(20, 20)
    icon:SetPoint("TOPLEFT", 6, -5)
    icon:SetTexture(ICON)   -- already round

    local border = b:CreateTexture(nil, "OVERLAY")
    border:SetSize(53, 53)
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetPoint("TOPLEFT")

    b:SetScript("OnClick", OnClick)
    b:SetScript("OnEnter", ShowTooltip)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b:SetScript("OnDragStart", function(self)
        self:LockHighlight()
        self:SetScript("OnUpdate", OnDragUpdate)
        GameTooltip:Hide()
    end)
    b:SetScript("OnDragStop", function(self)
        self:UnlockHighlight()
        self:SetScript("OnUpdate", nil)
    end)
    b:SetScript("OnMouseDown", function() icon:SetPoint("TOPLEFT", 7, -6) end)
    b:SetScript("OnMouseUp", function() icon:SetPoint("TOPLEFT", 6, -5) end) -- back where it started

    button = b
    Place()
end

function OA.UpdateMinimapButton()
    if Settings().minimapHide then
        if button then button:Hide() end
        return
    end
    Create()
    if button then
        Place()
        button:Show()
    end
end

function OA.ToggleMinimapButton()
    local s = Settings()
    s.minimapHide = not s.minimapHide
    OA.UpdateMinimapButton()
    OA.Print("Minimap button " .. (s.minimapHide and "hidden. /oa minimap to bring it back." or "shown."))
end

-- The AddOns tray (the toc's AddonCompartmentFunc entries); harmless where it doesn't exist.
function OpenAchievement_OnCompartmentClick(_, mouse)
    if mouse == "RightButton" then
        if OA.ToggleFeed then OA.ToggleFeed() end
    elseif OA.ToggleUI then
        OA.ToggleUI()
    end
end

function OpenAchievement_OnCompartmentEnter(_, frame)
    ShowTooltip(frame or Minimap)
end

function OpenAchievement_OnCompartmentLeave()
    GameTooltip:Hide()
end

-- A launcher for data-broker displays (Titan Panel, ChocolateBar, Bazooka...), if another
-- addon has loaded LibDataBroker. We don't ship the library ourselves.
local function RegisterBroker()
    local stub = rawget(_G, "LibStub")
    if type(stub) ~= "table" or not stub.GetLibrary then return end
    local ok, ldb = pcall(stub.GetLibrary, stub, "LibDataBroker-1.1", true)
    if not ok or type(ldb) ~= "table" or not ldb.NewDataObject or ldb:GetDataObjectByName("OpenAchievement") then return end
    local obj = ldb:NewDataObject("OpenAchievement", {
        type = "launcher",
        label = "OpenAchievement",
        icon = ICON,
        OnClick = OnClick,
        OnTooltipShow = function(tt)
            tt:AddLine("OpenAchievement", 1, 0.78, 0.22)
            local me = OA.Me and OA.Me()
            if me and OA.MemberStats then
                local points, count = OA.MemberStats(me)
                tt:AddLine(("%d achievements, %d points"):format(count or 0, points or 0), 1, 1, 1)
            end
            tt:AddLine("|cffffd100Left-click|r  achievements", 0.8, 0.8, 0.8)
            tt:AddLine("|cffffd100Right-click|r  guild feed window", 0.8, 0.8, 0.8)
        end,
    })
    OA.broker = obj
end

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:SetScript("OnEvent", function()
    C_Timer.After(1, OA.UpdateMinimapButton)
    C_Timer.After(2, function() pcall(RegisterBroker) end)
end)
