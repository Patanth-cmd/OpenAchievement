local _, OA = ...

-------------------------------------------------------------------------------
-- Achievement links in chat.
--
-- The server strips custom hyperlinks from chat, so a link travels as plain text:
--   [OA: Dragonslayer]
-- Everyone sees that text. Guildmates with the addon see it turned into a clickable
-- gold link that opens the achievement's tooltip.
-------------------------------------------------------------------------------
local TOKEN = "%[OA: ([^%]]+)%]"

function OA.LinkText(def)
    return "[OA: " .. def.name .. "]"
end

-- Shift-click: put the link in the open chat box, or open guild chat with it.
function OA.ShareAchievement(def)
    local text = OA.LinkText(def)
    if ChatEdit_GetActiveWindow and ChatEdit_GetActiveWindow() then
        if ChatEdit_InsertLink then ChatEdit_InsertLink(text) end
        return
    end
    local eb = (ChatEdit_ChooseBoxForSend and ChatEdit_ChooseBoxForSend())
        or (DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.editBox)
    if not eb then return end
    if ChatEdit_ActivateChat then ChatEdit_ActivateChat(eb) else eb:Show(); eb:SetFocus() end
    if IsInGuild() then
        eb:SetAttribute("chatType", "GUILD")
        if ChatEdit_UpdateHeader then ChatEdit_UpdateHeader(eb) end
    end
    eb:Insert(text)
end

-- Turn incoming [OA: Name] text into a clickable link.
local function Linkify(name)
    local def = OA.byName[name]
    if not def then return nil end -- unknown: leave the text as it is
    return OA.COLOR .. "|Haddon:oaach:" .. def.id .. "|h[" .. def.name .. "]|h|r"
end

local function Filter(_, _, msg, ...)
    if type(msg) ~= "string" or not msg:find("[OA: ", 1, true) then return false end
    return false, (msg:gsub(TOKEN, Linkify)), ...
end

for _, event in ipairs({
    "CHAT_MSG_GUILD", "CHAT_MSG_OFFICER", "CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER",
    "CHAT_MSG_RAID", "CHAT_MSG_RAID_LEADER", "CHAT_MSG_INSTANCE_CHAT", "CHAT_MSG_INSTANCE_CHAT_LEADER",
    "CHAT_MSG_SAY", "CHAT_MSG_YELL", "CHAT_MSG_WHISPER", "CHAT_MSG_WHISPER_INFORM", "CHAT_MSG_CHANNEL",
}) do
    ChatFrame_AddMessageEventFilter(event, Filter)
end

-- Clicking a link in a chat window.
local function OnLinkClick(link)
    local id = type(link) == "string" and link:match("oaach:([%w_]+)")
    local def = id and OA.byId[id]
    if not def then return end
    if IsShiftKeyDown() then
        OA.ShareAchievement(def)
        return
    end
    if not OA.AchTooltip then return end
    local tt = ItemRefTooltip or GameTooltip
    if tt:IsShown() and tt.oaShown == id then
        tt:Hide()
        return
    end
    tt.oaShown = id
    local gd = OA.GuildData()
    local mine = gd and gd.members[OA.Me()]
    OA.AchTooltip(UIParent, def, mine and mine[id], "ANCHOR_PRESERVE", tt)
    if tt == ItemRefTooltip then
        tt:AddLine("Click the link again to close.", 0.45, 0.45, 0.5)
        tt:Show()
    end
end

if EventRegistry and EventRegistry.RegisterCallback then
    -- Modern clients hand "addon:" links to EventRegistry.
    EventRegistry:RegisterCallback("SetItemRef", function(_, link) OnLinkClick(link) end, OA)
else
    hooksecurefunc("SetItemRef", function(link) OnLinkClick(link) end)
end
