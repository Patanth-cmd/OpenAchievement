local _, OA = ...

-------------------------------------------------------------------------------
-- Recruitment log (the in-game version of the Recruitment Tracker spreadsheet).
--
-- A recruit is logged automatically when someone you invited joins the guild within
-- OA.CONFIG.recruitWindowMinutes, or by hand with /oa recruit <name>[, recruiter].
-- Members can log their own recruits; officers can log or remove anyone's.
--
-- Saved as OpenAchievementDB.guilds[guild].recruits[recruitFullName] =
--   { by = recruiter, t = recruitedAt, class, level, u = updatedAt, x = removedAt }
-- Shared as  C;recruit,by,t,class,level,u,x;...   newest u wins.
-------------------------------------------------------------------------------
local function Recruits()
    local gd = OA.GuildData()
    if not gd then return nil end
    gd.recruits = gd.recruits or {}
    return gd.recruits
end

local function IsActive(e)
    return e and e.t and not (e.x and e.x >= e.t)
end

function OA.MergeRecruit(name, e)
    local R = Recruits()
    if not R or not name or not e.u then return false end
    local cur = R[name]
    if cur and (cur.u or 0) >= e.u then return false end
    R[name] = e
    OA.FireUpdate()
    return true
end

local function Encode(name, e)
    return table.concat({ name, e.by or "", e.t or "", e.class or "", e.level or "", e.u or "", e.x or "" }, ",")
end

local function Decode(s)
    local f = {}
    for p in (s .. ","):gmatch("([^,]*),") do f[#f + 1] = p end
    if #f < 7 or f[1] == "" then return nil end
    return f[1], {
        by = f[2] ~= "" and f[2] or nil, t = tonumber(f[3]), class = f[4] ~= "" and f[4] or nil,
        level = tonumber(f[5]), u = tonumber(f[6]), x = tonumber(f[7]),
    }
end

local function SendEntries(list)
    local buf = "C"
    for _, it in ipairs(list) do
        local s = Encode(it[1], it[2])
        if #buf + 1 + #s > 250 then
            OA.Send(buf)
            buf = "C"
        end
        buf = buf .. ";" .. s
    end
    if buf ~= "C" then OA.Send(buf) end
end

-- On sync: everyone shares the recruits they made. Officers also share the whole log, but
-- only when they log in themselves (full), not every time someone else does.
function OA.SendRecruits(full)
    local R = Recruits()
    if not R then return end
    local me = OA.Me()
    local all = full and OA.IAmOfficer()
    local list = {}
    for name, e in pairs(R) do
        if all or e.by == me then list[#list + 1] = { name, e } end
    end
    SendEntries(list)
end

function OA.ReceiveRecruits(sender, parts, retried)
    -- Who's an officer comes from the roster; right after login it may not be in yet.
    if not OA.rosterLoaded and not retried then
        C_Timer.After(5, function() OA.ReceiveRecruits(sender, parts, true) end)
        return
    end
    local officer = OA.IsOfficer(sender)
    local changed = false
    for i = 2, #parts do
        local name, e = Decode(parts[i])
        -- Members may only speak for their own recruits.
        if name and e.t and e.u and (officer or e.by == sender) then
            if OA.MergeRecruit(name, e) then changed = true end
        end
    end
    if changed and OA.QueueCheck then OA.QueueCheck() end
end

-------------------------------------------------------------------------------
-- Reading the log
-------------------------------------------------------------------------------
-- Active recruits, newest first: { name, by, t, class, level }.
function OA.RecruitList()
    local list = {}
    for name, e in pairs(Recruits() or {}) do
        if IsActive(e) then
            list[#list + 1] = { name = name, by = e.by, t = e.t, class = e.class, level = e.level }
        end
    end
    table.sort(list, function(a, b)
        if a.t ~= b.t then return a.t > b.t end
        return a.name < b.name
    end)
    return list
end

function OA.RecruitCount(by)
    local n = 0
    for _, e in pairs(Recruits() or {}) do
        if IsActive(e) and e.by == by then n = n + 1 end
    end
    return n
end

-------------------------------------------------------------------------------
-- Logging and removing
-------------------------------------------------------------------------------
function OA.LogRecruit(recruit, recruiter)
    local R = Recruits()
    if not R then OA.Print("You need to be in a guild.") return end
    local now = GetServerTime()
    local info = OA.roster[recruit]
    local e = { by = recruiter, t = now, class = info and info.class, level = info and info.level, u = now }
    OA.MergeRecruit(recruit, e)
    SendEntries({ { recruit, e } })
    OA.Print(("Logged %s as recruited by %s."):format(OA.ShortName(recruit), OA.ShortName(recruiter)))
    if OA.QueueCheck then OA.QueueCheck() end
end

-- "Bob Smith"  or  "Bob Smith, Alice Jones" (recruit, recruiter). Names can have surnames,
-- so the recruiter comes after a comma; "Bob Alice" still works when Bob Alice isn't a member.
local function ParseNames(text)
    text = (text or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if text == "" then return nil end
    local a, b = text:match("^(.-)%s*,%s*(.+)$")
    if a then return a, b end
    if OA.ResolveMember(text) then return text, "" end
    return text:match("^(%S+)%s*(.*)$")
end

function OA.LogRecruitFromText(text)
    local a, b = ParseNames(text)
    if not a then OA.Print("Usage: /oa recruit <name>[, recruiter]") return end
    local me = OA.Me()
    local recruit = OA.ResolveMember(a) or OA.FullName(a)
    local recruiter = (b ~= "" and (OA.ResolveMember(b) or OA.FullName(b))) or me
    local officer = OA.IAmOfficer()
    if recruiter ~= me and not officer then
        OA.Print("Only officers can log recruits for someone else.")
        return
    end
    local cur = (Recruits() or {})[recruit]
    if IsActive(cur) and cur.by ~= recruiter and not officer then
        OA.Print(("%s is already logged as recruited by %s. Ask an officer to change it."):format(
            OA.ShortName(recruit), OA.ShortName(cur.by or "?")))
        return
    end
    OA.LogRecruit(recruit, recruiter)
end

function OA.RemoveRecruit(text)
    if not OA.IAmOfficer() then OA.Print("Only officers can remove recruits.") return end
    local a = (text or ""):match("^%s*(.-)%s*$")
    if a == "" then a = nil end
    local R = Recruits()
    if not (a and R) then OA.Print("Usage: /oa unrecruit <name>") return end
    local name = OA.ResolveMember(a) or OA.FullName(a)
    local e = R[name]
    if not IsActive(e) then OA.Print(OA.ShortName(name) .. " isn't in the recruitment log.") return end
    local now = math.max(GetServerTime(), e.t + 1)
    local n = { by = e.by, t = e.t, class = e.class, level = e.level, u = now, x = now }
    OA.MergeRecruit(name, n)
    SendEntries({ { name, n } })
    OA.Print(("Removed %s from the recruitment log."):format(OA.ShortName(name)))
end

-- Fill in class and level once the roster knows the recruit.
function OA.OnRosterUpdated()
    local R = Recruits()
    if not R then return end
    for name, e in pairs(R) do
        if not e.class then
            local info = OA.roster[name]
            if info then e.class, e.level = info.class, e.level or info.level end
        end
    end
end

-------------------------------------------------------------------------------
-- Automatic logging: "You have invited X to join your guild." then "X has joined the guild."
-------------------------------------------------------------------------------
local function ToPattern(fmt)
    if type(fmt) ~= "string" then return nil end
    local p = fmt:gsub("([%(%)%.%%%+%-%*%?%[%]%^%$])", "%%%1")
    p = p:gsub("%%%%s", "(.+)")
    return "^" .. p .. "$"
end

local INVITE = ToPattern(ERR_GUILD_INVITE_S or "You have invited %s to join your guild.")
local JOIN = ToPattern(ERR_GUILD_JOIN_S or "%s has joined the guild.")

local function CleanName(s)
    -- Strip a player link if there is one: |Hplayer:Name-Realm|h[Name]|h
    return (s:gsub("|Hplayer:[^|]*|h%[?([^%]|]+)%]?|h", "%1"))
end

local invited = {}   -- first name (lower case) -> GetTime() of my invite

-- The invite and join messages may not spell the name the same way; match on first name.
local function InviteKey(who)
    local key = OA.NameKey(CleanName(who)) or ""
    return (key:match("^[^%s%-]+") or key):lower()
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("CHAT_MSG_SYSTEM")
ev:SetScript("OnEvent", function(_, _, msg)
    if type(msg) ~= "string" or not IsInGuild() then return end
    local who = INVITE and msg:match(INVITE)
    if who then
        invited[InviteKey(who)] = GetTime()
        return
    end
    who = JOIN and msg:match(JOIN)
    if who then
        local key = InviteKey(who)
        local at = invited[key]
        if at and GetTime() - at <= (OA.CONFIG.recruitWindowMinutes or 30) * 60 then
            invited[key] = nil
            local full = OA.NameKey(CleanName(who))
            OA.RequestRoster()
            -- Give the roster a moment so the class and level are known.
            C_Timer.After(3, function() OA.LogRecruit(OA.ResolveMember(full) or full, OA.Me()) end)
        end
    end
end)
