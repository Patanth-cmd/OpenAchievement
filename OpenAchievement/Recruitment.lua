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

-- Recruit achievements must be earned by actually recruiting, so what a member (not an
-- officer) may log is limited. Officers can log or remove anyone, including past members.
--   * the recruit must be in the guild right now (no made-up names);
--   * only for themselves, and never themselves as the recruit;
--   * not over someone else's entry, and not bringing back one an officer removed.
-- Returns nil when allowed, or why not.
local function MemberMayLog(name, by, cur)
    if not OA.roster[name] then return "isn't in the guild roster" end
    if name == by then return "can't be your own recruit" end
    if cur and cur.by ~= by then return "is already logged for someone else" end
    if cur and cur.x then return "was removed from the log by an officer" end
end

-- Times from guildmates must be real: from 2005 on, and not in the future (a far-future
-- "updated" time would make an entry impossible for officers to change or remove).
local MIN_TIME, SLACK = 1100000000, 300
local function SaneTime(v, now)
    return v == nil or (v >= MIN_TIME and v <= now + SLACK and v == math.floor(v))
end

-- Names travel inside ","- and ";"-separated messages.
local function SaneName(s)
    return type(s) == "string" and s ~= "" and #s <= 48 and not s:find("[,;|]")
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

-- The recruits someone logged, as I know them: "count.checksum" for the sync digest
-- (Core.lua's OA.Digest), the same on every client with the same entries.
function OA.RecruitDigest(by)
    local R = Recruits()
    local n, sum = 0, 0
    for name, e in pairs(R or {}) do
        if type(e) == "table" and e.by == by then
            n = n + 1
            sum = (sum + OA._StrHash(Encode(name, e))) % 4294967296
        end
    end
    return n .. "." .. sum
end

-- stage: nil on arrival, "wait" after waiting for the roster at login, "again" for entries
-- looked at once more because their recruit wasn't in my roster yet.
function OA.ReceiveRecruits(sender, parts, stage)
    -- Who's an officer comes from the roster; right after login it may not be in yet.
    if not OA.rosterLoaded and not stage then
        C_Timer.After(5, function() OA.ReceiveRecruits(sender, parts, "wait") end)
        return
    end
    local officer = OA.IsOfficer(sender)
    local now = GetServerTime()
    local R = Recruits() or {}
    local changed, later = false, nil
    for i = 2, #parts do
        local name, e = Decode(parts[i])
        if name and e.t and e.u and SaneName(name) and SaneName(e.by)
            and SaneTime(e.t, now) and SaneTime(e.u, now) and SaneTime(e.x, now) then
            local ok = officer
            if not ok and e.by == sender then
                local why = MemberMayLog(name, sender, R[name])
                -- Someone who has just joined may not be in my roster yet: look once more later.
                if why and not OA.roster[name] and stage ~= "again" then
                    later = later or { parts[1] }
                    later[#later + 1] = parts[i]
                end
                ok = not why
            end
            if ok and OA.MergeRecruit(name, e) then changed = true end
        end
    end
    if later then
        OA.RequestRoster()
        C_Timer.After(30, function() OA.ReceiveRecruits(sender, later, "again") end)
    end
    if changed and OA.QueueCheck then OA.QueueCheck(OA.CHECK.recruits) end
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
    if OA.QueueCheck then OA.QueueCheck(OA.CHECK.recruits) end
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
    local recruit = a ~= "" and (OA.ResolveMember(a) or OA.FullName(a)) or nil
    local recruiter = (b and b ~= "" and (OA.ResolveMember(b) or OA.FullName(b))) or me
    if not SaneName(recruit) or not SaneName(recruiter) then
        OA.Print("Usage: /oa recruit <name>[, recruiter]")
        return
    end
    local officer = OA.IAmOfficer()
    if recruiter ~= me and not officer then
        OA.Print("Only officers can log recruits for someone else.")
        return
    end
    if not officer then
        local why = MemberMayLog(recruit, recruiter, (Recruits() or {})[recruit])
        if why then
            OA.Print(("%s %s. Ask an officer if this is wrong."):format(OA.ShortName(recruit), why))
            return
        end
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
