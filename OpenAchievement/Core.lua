local ADDON, OA = ...
OpenAchievement = OA

OA.PREFIX = "OPENACH"
OA.COLOR = "|cffffc738"   -- the logo's gold (UI.lua's accent)

local floor, max, min = math.floor, math.max, math.min

function OA.Print(...)
    print(OA.COLOR .. "OpenAchievement:|r", ...)
end

-- This addon's version, from the .toc ("0.1.2"), and a way to compare two of them.
do
    local get = (C_AddOns and C_AddOns.GetAddOnMetadata) or rawget(_G, "GetAddOnMetadata")
    local ok, v = pcall(get or function() end, ADDON, "Version")
    OA.VERSION = (ok and type(v) == "string" and v:match("^%d+[%.%d]*")) or "0"
end

-- -1, 0 or 1 as version a is older than, the same as, or newer than b. Junk counts as 0.
function OA.CompareVersions(a, b)
    local function parts(v)
        local t = {}
        for n in tostring(v or ""):gmatch("%d+") do t[#t + 1] = tonumber(n) or 0 end
        return t
    end
    local x, y = parts(a), parts(b)
    for i = 1, math.max(#x, #y) do
        local p, q = x[i] or 0, y[i] or 0
        if p ~= q then return p < q and -1 or 1 end
    end
    return 0
end

-------------------------------------------------------------------------------
-- Achievement index
-------------------------------------------------------------------------------
OA.byId = {}
OA.byName = {}   -- for chat links, which carry the name (ChatLinks.lua)
local function IconPath(icon)
    if type(icon) == "number" then return icon end
    return "Interface\\Icons\\" .. (icon or "INV_Misc_QuestionMark")
end
for i, def in ipairs(OA.ACHIEVEMENTS) do
    def.order = i
    def.iconPath = IconPath(def.icon)
    if OA.byId[def.id] then
        OA.Print("Duplicate achievement id '" .. def.id .. "' in Achievements.lua")
    end
    OA.byId[def.id] = def
    OA.byName[def.name] = OA.byName[def.name] or def
end

-- Achievements made at runtime (the Legacy dungeons).
-- members table -> how many of its ids aren't known achievements (MergeRecord keeps it).
local unconfirmed = setmetatable({}, { __mode = "k" })

function OA.AddAchievements(defs)
    wipe(unconfirmed) -- some unknown ids are known now
    for _, def in ipairs(defs) do
        if not OA.byId[def.id] then
            OA.ACHIEVEMENTS[#OA.ACHIEVEMENTS + 1] = def
            def.order = #OA.ACHIEVEMENTS
            def.iconPath = IconPath(def.icon)
            OA.byId[def.id] = def
            OA.byName[def.name] = OA.byName[def.name] or def
        end
    end
    OA.achVersion = (OA.achVersion or 0) + 1
    OA.FireUpdate()
end

-- Legacy achievement ids (Legacy.lua: "dng"/"dngall"/"lgc" + a number) only exist once the
-- game's Legacy data has loaded, so until then records shaped like one are kept on trust.
-- Guildmates' messages can't be trusted to stay small: once Legacy has loaded only real ids
-- are kept, and before that at most MAX_UNCONFIRMED unknown ids per member.
local MAX_UNCONFIRMED = 200
-- "dng"/"dngall" ids only exist while some Legacy group is made per step (0.1.3 and older
-- made the dungeons that way, and their records are no longer kept: see CleanRecords).
local PER_STEP = false
for _, cfg in ipairs(OA.CONFIG and OA.CONFIG.legacyCategories or {}) do
    if cfg.perStep then PER_STEP = true end
end
local function StepId(id)
    return id:match("^dng%d+$") ~= nil or id:match("^dngall%d+$") ~= nil
end
local function LegacyShaped(id)
    return type(id) == "string" and #id <= 24
        and (id:match("^lgc%d+$") ~= nil or (PER_STEP and StepId(id)))
end

-------------------------------------------------------------------------------
-- Names
-------------------------------------------------------------------------------
-- WoW: Forever (a classic-era client) gives characters a first name AND a surname, and
-- names are unique across the region, so a character is "First Surname" with no realm.
-- The game hands names over in several shapes, all of which must become the same key:
--   "Patanth Mcdunderson"    guild roster, addon and chat senders
--   "Patanth-Mcdunderson"    Blizzard's hyphen form of a surname
--   UnitName("player")       "Patanth", "Mcdunderson" (the surname where a realm would be)
--   "Patanth-<server>"       an internal server name (has digits: CAMWOWUS1Realm5PvE)
-- and the client stopped giving addons the realm (GetRealmName() == ""), which left a stray
-- "-" on names saved by older versions ("Patanth-").
-- Everywhere else keys are the usual "Name-Realm".
local _, _, _, tocVersion = GetBuildInfo()
OA.IS_FOREVER = type(tocVersion) == "number" and tocVersion < 20000

local function Str(v)
    return (type(v) == "string" and v ~= "") and v or nil
end

-- Asked for every name read (roster, every addon message), so remembered: for good once
-- known, and for 10 s while the game has none (usual on Forever, and early in a login).
local realmCache, realmAt = nil, -1000
local nameKeys, nameKeyCount, nameKeyRealm = {}, 0, nil -- NameKey answers, for the realm they used
local function RealmName()
    if realmCache and (realmCache ~= "" or GetTime() - realmAt < 10) then return realmCache end
    local ok, norm = pcall(GetNormalizedRealmName)
    norm = ok and Str(norm)
    if not norm then
        local ok2, shown = pcall(GetRealmName)
        shown = ok2 and Str(shown)
        norm = shown and shown:gsub("[%s%-]", "") or ""
    end
    realmCache, realmAt = norm, GetTime()
    return norm
end

-- Not a surname: empty, our realm, or a server's internal name (surnames have no digits).
local function IsRealmPart(s)
    if not s or s == "" then return true end
    if s:find("%d") then return true end
    local realm = RealmName()
    return realm ~= "" and (s == realm or s:gsub("%s+", "") == realm)
end

-- The one key a character is stored and compared by.
local function NameKey(raw)
    raw = raw:gsub("|Hplayer:[^|]*|h%[?([^%]|]+)%]?|h", "%1"):gsub("^%s+", ""):gsub("[%s%-]+$", "")
    if raw == "" then return nil end
    if OA.IS_FOREVER then
        local first, rest = raw:match("^([^%s%-]+)[%s%-]+(.+)$")
        if not first then return raw end
        -- "First-Server" -> drop the server; "First Surname"/"First-Surname" -> "First Surname"
        local surname, tail = rest:match("^(.-)%-([^%-]+)$")
        if surname and IsRealmPart(tail) then rest = surname end
        if IsRealmPart(rest) then return first end
        return first .. " " .. rest:gsub("%-", " ")
    end
    if raw:find("-", 1, true) then return raw end
    local realm = RealmName()
    return realm ~= "" and (raw .. "-" .. realm) or raw
end

-- The same names come in over and over (every roster update, every message), so answers
-- are remembered, until the realm name changes (and at most a few thousand of them).
function OA.NameKey(raw)
    raw = Str(raw)
    if not raw then return nil end
    local realm = RealmName()
    if realm ~= nameKeyRealm or nameKeyCount > 4000 then
        wipe(nameKeys)
        nameKeyCount, nameKeyRealm = 0, realm
    end
    local key = nameKeys[raw]
    if key == nil then
        key = NameKey(raw) or false
        nameKeys[raw] = key
        nameKeyCount = nameKeyCount + 1
    end
    return key or nil
end
OA.FullName = OA.NameKey

-- How a name is shown: Forever shows "First Surname"; elsewhere the realm is dropped.
function OA.ShortName(name)
    if not name then return "?" end
    if OA.IS_FOREVER then return name end
    return name:match("^[^-]+") or name
end

-- This character's key. UnitFullName/UnitName give the surname as their second value;
-- it can be missing very early at login, so don't keep a surname-less answer for long.
local myName, myNameFinal
function OA.Me()
    if myNameFinal then return myName end
    local ok, name, second = pcall(UnitFullName, "player")
    if not ok then name, second = nil, nil end
    name, second = Str(name), Str(second)
    if not second then
        local okU, n, sn = pcall(UnitName, "player")
        if okU then name, second = name or Str(n), Str(sn) end
    end
    if not name then return myName end
    if OA.IS_FOREVER and second and not IsRealmPart(second) and not name:find("[%s%-]") then
        myName = OA.NameKey(name .. " " .. second)
        myNameFinal = true
    else
        myName = OA.NameKey(name)
        -- No surname yet: settle once the game has finished logging in.
        if not OA.IS_FOREVER or IsLoggedIn() then myNameFinal = true end
    end
    return myName
end

-- The guild roster's spelling of my name (matched by GUID) is the most reliable one.
function OA.SetMe(key)
    if not key or (myNameFinal and myName == key) then return end
    myName, myNameFinal = key, true
    if OA.MigrateNames and OA.db then OA.MigrateNames() end
end

-- Moves everything saved under old name keys (older versions) to the current keys.
-- Old keys for this character without a surname ("Patanth-") are folded into Me().
-- Runs at every login (cheap, and does nothing once the keys are right), so each alt's
-- own surname-less entries are folded in when that alt logs in.
-- Folds one character's saved data into another's (the same character under two names:
-- an old surname-less key, or the name before a rename). Day counts keep the larger,
-- counters add up, gold keeps the larger, tracked and bank pets are merged.
function OA.MergeCharData(dst, src)
    if type(dst) ~= "table" or type(src) ~= "table" then return end
    if dst.dayCount or src.dayCount then
        dst.dayCount = math.max(tonumber(dst.dayCount) or 0, tonumber(src.dayCount) or 0)
    end
    if type(src.days) == "table" then
        dst.days = type(dst.days) == "table" and dst.days or {}
        for key, sd in pairs(src.days) do
            local dd = dst.days[key]
            if type(sd) == "table" and (type(dd) ~= "table" or (sd.n or 0) > (dd.n or 0)) then dst.days[key] = sd end
        end
    end
    if type(src.counters) == "table" then
        dst.counters = type(dst.counters) == "table" and dst.counters or {}
        for k, v in pairs(src.counters) do
            if type(v) == "number" then dst.counters[k] = (tonumber(dst.counters[k]) or 0) + v end
        end
    end
    for _, k in ipairs({ "goldIn", "goldOut" }) do
        if type(src[k]) == "number" then dst[k] = math.max(tonumber(dst[k]) or 0, src[k]) end
    end
    if type(src.banked) == "number" then dst.banked = (tonumber(dst.banked) or 0) + src.banked end
    if type(src.tracked) == "table" then -- a list of ids
        dst.tracked = type(dst.tracked) == "table" and dst.tracked or {}
        local have = {}
        for _, id in ipairs(dst.tracked) do have[id] = true end
        for _, id in ipairs(src.tracked) do
            if not have[id] then
                have[id] = true
                dst.tracked[#dst.tracked + 1] = id
            end
        end
    end
    if type(src.bankPets) == "table" then -- a set of item ids
        dst.bankPets = type(dst.bankPets) == "table" and dst.bankPets or {}
        for id in pairs(src.bankPets) do dst.bankPets[id] = true end
    end
    for _, k in ipairs({ "class", "level", "guild", "seen", "profsCleaned" }) do
        if dst[k] == nil then dst[k] = src[k] end
    end
end

local function MigrateNames()
    local db = OA.db
    if not db then return end
    local me = OA.Me()
    if not me or not IsLoggedIn() then return end
    local myFirst = me:match("^(%S+)")

    local function Key(old)
        local k = OA.NameKey(old)
        if k and k == myFirst then return me end
        return k
    end

    -- The same achievement under two keys: keep the earlier one.
    local function MergeRecs(dst, src)
        for id, rec in pairs(src) do
            local d = dst[id]
            if not d or (rec.t and (not d.t or rec.t < d.t)) then dst[id] = rec end
        end
    end

    local function Rekey(tbl, merge)
        if type(tbl) ~= "table" then return end
        local moves = {}
        for k, v in pairs(tbl) do
            local nk = type(k) == "string" and Key(k)
            if nk and nk ~= k then moves[#moves + 1] = { k, nk, v } end
        end
        for _, m in ipairs(moves) do
            tbl[m[1]] = nil
            if tbl[m[2]] == nil then
                tbl[m[2]] = m[3]
            elseif merge then
                merge(tbl[m[2]], m[3])
            end
        end
    end

    for _, gd in pairs(db.guilds or {}) do
        Rekey(gd.members, MergeRecs)
        Rekey(gd.classes)
        Rekey(gd.recruits)
        for _, e in pairs(gd.recruits or {}) do
            if e.by then e.by = Key(e.by) end
        end
        gd.legacy = nil -- the old Legacy page's data; dungeons are achievements now
    end
    Rekey(db.chars, OA.MergeCharData)
    OA.recVersion = (OA.recVersion or 0) + 1
end
OA.MigrateNames = MigrateNames

-------------------------------------------------------------------------------
-- Saved data
--   OpenAchievementDB.guilds[guildName].members[name][achId] = { t = earnedAt, old, dated }
--     (a character in no guild: OpenAchievementDB.guilds["#noguild"], see OA.DataKey)
--   OpenAchievementDB.guilds[guildName].classes[name] = classFile
--   OpenAchievementDB.guilds[guildName].recruits[name] = { ... } (Recruitment.lua)
--   OpenAchievementDB.chars[name] = { days = { [guildKey] = { n, last } }, tracked, counters }
-------------------------------------------------------------------------------
local function InitDB()
    OpenAchievementDB = OpenAchievementDB or {}
    local db = OpenAchievementDB
    db.guilds = db.guilds or {}
    db.chars = db.chars or {}
    db.settings = db.settings or {}
    if db.settings.announce == nil then db.settings.announce = true end
    if db.settings.toast == nil then db.settings.toast = true end
    if db.settings.feedShown == nil then db.settings.feedShown = true end
    OA.db = db
end

-- Each guild's data is kept on its own, keyed by guild name AND faction, so two different
-- guilds with the same name never mix. (The guild addon channel itself only ever reaches
-- your own guild, so nothing is sent to or taken from anyone else.)
-- Data saved by older versions under the bare guild name moves to the new key.
-- Asked for every record merged and every page drawn: the game is asked once per frame.
-- A character in no guild keeps its records under SOLO_KEY (see OA.DataKey).
local SOLO_KEY = "#noguild"
OA.SOLO_KEY = SOLO_KEY
local guildKey, guildKeyFor
local guildNow, guildNowAt = nil, nil -- the guild's name, "" while it loads, false: no guild
function OA.GuildKey()
    local now = GetTime()
    if guildNowAt ~= now then
        guildNow = IsInGuild() and (GetGuildInfo("player") or "") or false
        guildNowAt = now
    end
    local g = guildNow
    if not g or g == "" then return nil end
    if guildKeyFor ~= g then
        local faction = UnitFactionGroup("player")
        if not faction then return nil end
        guildKeyFor, guildKey = g, g .. " - " .. faction
    end
    return guildKey
end

-- Where my records go: the guild's data, or with no guild the "no guild" data, so a
-- guildless character still earns everything that isn't about a guild. nil while the game
-- hasn't said yet which guild I'm in.
function OA.DataKey()
    local key = OA.GuildKey()
    if key then return key end
    if guildNow == false then return SOLO_KEY end
    return nil
end

-- The data my records are in (despite the name, the "no guild" data when I'm in none: use
-- OA.GuildKey() to ask whether I'm in a guild).
function OA.GuildData()
    if not OA.db then return nil end
    local key = OA.DataKey()
    if not key then return nil end
    local guilds = OA.db.guilds
    local gd = guilds[key]
    if not gd then
        if key == SOLO_KEY then
            gd = { members = {} }
        else
            gd = guilds[guildKeyFor] or { members = {} }
            guilds[guildKeyFor] = nil
        end
        guilds[key] = gd
    end
    return gd
end

-- Joining a guild: what I earned while in no guild comes along, quietly like any progress
-- from before (it wasn't earned in this guild, so it isn't news for its feed or chat).
-- The "no guild" copy stays, for if I leave again.
function OA.CarrySolo()
    local me, key = OA.Me(), OA.GuildKey()
    local solo = key and OA.db and OA.db.guilds[SOLO_KEY]
    local m = me and type(solo) == "table" and type(solo.members) == "table" and solo.members[me]
    if type(m) ~= "table" then return 0 end
    local n = 0
    for id, rec in pairs(m) do
        if type(rec) == "table" and OA.ValidTime(rec.t) and not OA.GetRecord(me, id) then
            local _, newly = OA.MergeRecord(me, id, rec.t, not rec.dated or nil, rec.dated or nil)
            if newly then
                n = n + 1
                OA.MarkUnsent(id) -- the new guild hears of it (quietly: it's a catch-up)
            end
        end
    end
    return n
end

local noChar = {} -- stands in until my name is known (never saved)
function OA.CharData()
    local me = OA.Me()
    if not me or not OA.db then return noChar end
    local c = OA.db.chars[me]
    if not c then
        c = {}
        OA.db.chars[me] = c
    end
    return c
end

function OA.GetRecord(name, id)
    local gd = OA.GuildData()
    local m = gd and gd.members[name]
    return m and m[id]
end

-- A record is { t = earnedAt, old = true?, dated = true? }. Achievements are only ever
-- earned by playing: nobody can grant or remove them.
function OA.IsEarnedRec(rec)
    return rec ~= nil and rec.t ~= nil
end

-- How much an earned time can be trusted:
--   3 dated  the game's own date for it (a Legacy challenge's completion date)
--   2 live   seen happening with the addon running
--   1 old    unlocked while catching up on progress from before the addon, with no date
--            from the game, so the time is just "when the addon noticed". Not shown in the feed.
local function Trust(dated, old)
    return dated and 3 or (old and 1 or 2)
end

-- Bumped whenever any record changes, so pages can cache what they build from records.
OA.recVersion = 0

-- Merges one record. Every client must end up with the same answer whatever order the
-- messages arrive in, so: a more trusted time replaces a less trusted one, and between two
-- equally trusted times the earliest wins (it's the same event). Returns changed, newlyEarned.
function OA.MergeRecord(name, id, t, old, dated)
    if not name or not t then return false end
    local known = OA.byId[id] ~= nil
    if not known and (OA.legacyLoaded or not LegacyShaped(id)) then return false end
    local gd = OA.GuildData()
    if not gd then return false end
    local m = gd.members[name]
    if not m then
        m = {}
        gd.members[name] = m
    end
    local rec = m[id]
    if not known and not rec then
        -- Counted once per member, then kept up to date (a login sync merges hundreds).
        local n = unconfirmed[m]
        if not n then
            n = 0
            for k in pairs(m) do
                if not OA.byId[k] then n = n + 1 end
            end
        end
        if n >= MAX_UNCONFIRMED then
            unconfirmed[m] = n
            return false
        end
        unconfirmed[m] = n + 1 -- a new record is always taken (below)
    end
    local was = rec ~= nil
    local take
    if not rec then
        take = true
    else
        local cur, inc = Trust(rec.dated, rec.old), Trust(dated, old)
        if inc ~= cur then
            take = inc > cur
        else
            take = t < rec.t
        end
    end
    if not take then return false end
    if rec and rec.t == t and rec.old == (old or nil) and rec.dated == (dated or nil) then return false end
    m[id] = { t = t, old = old or nil, dated = dated or nil }
    OA.recVersion = OA.recVersion + 1
    OA.FireUpdate()
    return true, not was
end

-- Older versions let officers grant and revoke achievements. Revoked ones are dropped;
-- granted ones are kept, marked as catch-up (they weren't seen being earned).
-- A real earned-at time: a whole number of seconds from 2005 to a day from now. Anything else
-- (from a broken or tampered client) would make date() fail and break tooltips and the feed.
function OA.ValidTime(t)
    return type(t) == "number" and t == t and t >= 1100000000 and t <= GetServerTime() + 86400
        and t == math.floor(t)
end

local function CleanRecords()
    for _, c in pairs(OA.db.chars or {}) do c.bossKills = nil end -- the game's statistics count these now
    for _, gd in pairs(OA.db.guilds or {}) do
        for _, m in pairs(gd.members or {}) do
            for id, rec in pairs(m) do
                if type(rec) ~= "table" or not OA.ValidTime(rec.t) or (rec.r and rec.r >= rec.t)
                    or (not PER_STEP and type(id) == "string" and StepId(id)) then -- 0.1.3 dungeon steps
                    m[id] = nil
                else
                    if rec.by then rec.old = true; rec.dated = nil end
                    rec.by, rec.r = nil, nil
                end
            end
        end
    end
    OA.recVersion = OA.recVersion + 1
end
OA._CleanRecords = CleanRecords -- for tests

-- Points and count for one member, cached until a record or the achievement list changes
-- (the leaderboard asks for every member on every redraw).
local statsCache, statsGd, statsRec, statsAch = {}, nil, -1, -1
function OA.MemberStats(name)
    local gd = OA.GuildData()
    if not gd or not name then return 0, 0 end
    if gd ~= statsGd or OA.recVersion ~= statsRec or (OA.achVersion or 0) ~= statsAch then
        statsGd, statsRec, statsAch = gd, OA.recVersion, OA.achVersion or 0
        wipe(statsCache)
    end
    local s = statsCache[name]
    if not s then
        local pts, n = 0, 0
        for id, rec in pairs(gd.members[name] or {}) do
            local def = OA.byId[id]
            if def and rec.t then
                pts = pts + def.points
                n = n + 1
            end
        end
        s = { pts, n }
        statsCache[name] = s
    end
    return s[1], s[2]
end

-------------------------------------------------------------------------------
-- My characters: every character on this account that has logged in with the addon.
-- The saved data is account-wide, so an alt's achievements are already here from its own
-- last session (in its own guild's data). Read only on this client: nothing is sent.
-------------------------------------------------------------------------------
-- Records of one member in a given guild's data (nil = the current guild).
function OA.RecordsIn(gkey, name)
    if not gkey then
        local gd = OA.GuildData()
        return gd and gd.members[name]
    end
    local gd = OA.db and OA.db.guilds[gkey]
    local m = type(gd) == "table" and type(gd.members) == "table" and gd.members[name]
    return type(m) == "table" and m or nil
end

-- Points and count from a given guild's data (nil = the current guild, cached).
function OA.StatsIn(gkey, name)
    if not gkey or gkey == OA.DataKey() then return OA.MemberStats(name) end
    local pts, n = 0, 0
    for id, rec in pairs(OA.RecordsIn(gkey, name) or {}) do
        local def = OA.byId[id]
        if def and type(rec) == "table" and rec.t then
            pts = pts + def.points
            n = n + 1
        end
    end
    return pts, n
end

-- Remembered at each login and level-up, for the Characters page.
function OA.NoteCharacter(level)
    local me = OA.Me()
    if not me or not OA.db then return end
    local c = OA.CharData()
    local _, class = UnitClass("player")
    if type(class) == "string" then c.class = class end
    level = tonumber(level) or UnitLevel("player")
    if type(level) == "number" and level > 0 then c.level = level end
    local key = OA.DataKey()
    if key then c.guild = key end -- where its records are now (the "no guild" data when in none)
    c.seen = time()
    c.hidden = nil -- logging in brings a hidden character back
end

-- The guild whose data holds a character's records: the one saved at login, or for a
-- character not seen since before this version, the guild data holding most of its records.
local function CharGuild(name, c)
    local guilds = OA.db.guilds
    if type(c.guild) == "string" and type(guilds[c.guild]) == "table" then return c.guild end
    local best, key = 0, nil
    for k, gd in pairs(guilds) do
        local m = type(gd) == "table" and type(gd.members) == "table" and gd.members[name]
        if type(m) == "table" then
            local n = 0
            for _ in pairs(m) do n = n + 1 end
            if n > best then best, key = n, k end
        end
    end
    return key
end

-- { name, guild (data key), class, level, seen, pts, n, me }, this character first, then
-- by points. Hidden characters are left out (except this one).
function OA.MyCharacters()
    local list = {}
    if not OA.db or type(OA.db.chars) ~= "table" then return list end
    local me = OA.Me()
    for name, c in pairs(OA.db.chars) do
        if type(name) == "string" and type(c) == "table" and (not c.hidden or name == me) then
            local gkey = CharGuild(name, c)
            local gd = gkey and OA.db.guilds[gkey]
            local class = c.class or (gd and type(gd.classes) == "table" and gd.classes[name]) or nil
            local pts, n = 0, 0
            if gkey then pts, n = OA.StatsIn(gkey, name) end
            list[#list + 1] = {
                name = name, guild = gkey, class = class, level = c.level, seen = c.seen,
                pts = pts, n = n, me = name == me, hidden = c.hidden,
            }
        end
    end
    table.sort(list, function(a, b)
        if a.me ~= b.me then return a.me end
        if a.pts ~= b.pts then return a.pts > b.pts end
        return a.name < b.name
    end)
    return list
end

-- Takes a character off the Characters page (a deleted one, say) until it logs in again.
function OA.HideCharacter(name)
    local c = OA.db and OA.db.chars[name]
    if type(c) == "table" and name ~= OA.Me() then c.hidden = true end
end

-- The guild name of a data key ("Guild - Faction" -> "Guild").
function OA.GuildLabel(gkey)
    if type(gkey) ~= "string" or gkey == SOLO_KEY then return nil end
    return gkey:match("^(.-) %- %a+$") or gkey
end

local function SortFeed(a, b)
    if a.t ~= b.t then return a.t > b.t end
    if a.name ~= b.name then return a.name < b.name end
    return a.order < b.order
end

-- What current guild members earned, newest first: { name, id, t, order }, at most FEED_MAX
-- (more is never shown). Catch-up records (progress from before someone installed the addon,
-- whether or not the game gave it a date) are left out: they aren't news, and would bury the
-- feed the day someone installs. The list is rebuilt only when a record, the achievement list
-- or the guild's membership changed, and keeps only the newest entries as it goes, so a big
-- guild's thousands of records aren't all copied and sorted on every change.
local FEED_MAX = 150
OA.FEED_MAX = FEED_MAX
local feedCache, feedGd, feedRec, feedAch, feedRoster = {}, nil, -1, -1, -1

-- Into the sorted list at its place; the oldest falls off past FEED_MAX.
local function FeedInsert(e)
    local lo, hi = 1, #feedCache + 1
    while lo < hi do
        local mid = math.floor((lo + hi) / 2)
        if SortFeed(feedCache[mid], e) then lo = mid + 1 else hi = mid end
    end
    table.insert(feedCache, lo, e)
    if #feedCache > FEED_MAX then feedCache[#feedCache] = nil end
end

function OA.GetFeed(limit)
    local gd = OA.GuildKey() and OA.GuildData() -- (no guild, no guild feed)
    if not gd then return {} end
    if gd ~= feedGd or OA.recVersion ~= feedRec or (OA.achVersion or 0) ~= feedAch or OA.rosterVersion ~= feedRoster then
        feedGd, feedRec, feedAch, feedRoster = gd, OA.recVersion, OA.achVersion or 0, OA.rosterVersion
        wipe(feedCache)
        for name, m in pairs(gd.members) do
            if OA.IsMember(name) then
                for id, rec in pairs(m) do
                    local def = OA.byId[id]
                    if def and rec.t and not rec.old and not rec.dated then
                        local last = feedCache[FEED_MAX]
                        -- Full, and older than the oldest kept: not shown, so not even made.
                        if not (last and rec.t < last.t) then
                            local e = { name = name, id = id, t = rec.t, order = def.order }
                            if not last or SortFeed(e, last) then FeedInsert(e) end
                        end
                    end
                end
            end
        end
    end
    local out = {}
    for i = 1, math.min(limit or 50, #feedCache) do out[i] = feedCache[i] end
    return out
end

-- The newest feed entry, or nil (without copying the list).
function OA.FeedNewest()
    if not OA.GuildKey() then return nil end
    OA.GetFeed(0)
    return feedCache[1]
end

-- One member's earned achievements, newest first.
function OA.RecentFor(name, limit, gkey)
    local list = {}
    local m = OA.RecordsIn(gkey, name)
    if not m then return list end
    for id, rec in pairs(m) do
        if OA.byId[id] and rec.t then
            list[#list + 1] = { name = name, id = id, t = rec.t, order = OA.byId[id].order }
        end
    end
    table.sort(list, SortFeed)
    for i = #list, (limit or 4) + 1, -1 do list[i] = nil end
    return list
end

-- Guild members who have an achievement, first to earn it first.
function OA.EarnedBy(id)
    local list = {}
    local gd = OA.GuildData()
    if not gd then return list end
    for name, m in pairs(gd.members) do
        local rec = m[id]
        if rec and rec.t and OA.IsMember(name) then list[#list + 1] = { name = name, t = rec.t } end
    end
    table.sort(list, function(a, b) return a.t < b.t end)
    return list
end

-------------------------------------------------------------------------------
-- Membership: only people in the guild right now show up anywhere (leaderboard, feed,
-- tooltips). Someone who leaves keeps their records in the saved data, so they come back if
-- they rejoin. Until the roster has loaded, everyone known counts.
-------------------------------------------------------------------------------
OA.CLASSES = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }
OA.rosterVersion = 0

function OA.IsMember(name)
    if name == OA.Me() then return true end
    return not OA.rosterLoaded or OA.roster[name] ~= nil
end

-- Redraw what's on screen, at most a few times a second however many records arrive
-- (a login sync can bring hundreds at once). Nothing is drawn while nothing is shown.
local updatePending = false
function OA.FireUpdate()
    if updatePending then return end
    updatePending = true
    C_Timer.After(0.4, function()
        updatePending = false
        if OA.UI_Refresh then OA.UI_Refresh() end
    end)
end

-------------------------------------------------------------------------------
-- Guild roster & officer checks
-------------------------------------------------------------------------------
local roster = {}  -- fullName -> { rank, class, online }
OA.roster = roster

local RosterRequest = (C_GuildInfo and C_GuildInfo.GuildRoster) or GuildRoster
function OA.RequestRoster()
    if IsInGuild() and RosterRequest then RosterRequest() end
end

-- A character renamed (the game keeps their GUID): move everything saved under the old name
-- to the new one, so their history isn't lost. Every client sees the same roster, so every
-- client makes the same move. The earlier time wins where both names have an achievement.
local function MoveMember(gd, from, to)
    local src = gd.members[from]
    if src then
        local dst = gd.members[to] or {}
        gd.members[to] = dst
        for id, rec in pairs(src) do
            local d = dst[id]
            if not d or (rec.t and (not d.t or rec.t < d.t)) then dst[id] = rec end
        end
        gd.members[from] = nil
    end
    if gd.classes and gd.classes[from] then
        gd.classes[to] = gd.classes[to] or gd.classes[from]
        gd.classes[from] = nil
    end
    if gd.users and gd.users[from] then
        gd.users[to] = gd.users[to] or gd.users[from]
        gd.users[from] = nil
    end
    if gd.recruits then
        if gd.recruits[from] and not gd.recruits[to] then
            gd.recruits[to] = gd.recruits[from]
            gd.recruits[from] = nil
        end
        for _, e in pairs(gd.recruits) do
            if type(e) == "table" and e.by == from then e.by = to end
        end
    end
    -- My own character data (days, tracked, counters) follows me too.
    local chars = OA.db and OA.db.chars
    -- (By now this login has usually made a fresh entry for the new name: merge into it.)
    if to == OA.Me() and chars and type(chars[from]) == "table" then
        if type(chars[to]) == "table" then
            OA.MergeCharData(chars[to], chars[from])
        else
            chars[to] = chars[from]
        end
        chars[from] = nil
    end
    OA.recVersion = OA.recVersion + 1
    OA.Print(("%s is now called %s: their achievements moved with them."):format(from, to))
end
OA._MoveMember = MoveMember -- for tests

-- The roster event fires often (every online/offline change, and periodically), so the
-- rebuild is coalesced, and the feed is only rebuilt when someone joined or left.
function OA.RefreshRoster()
    local n = GetNumGuildMembers()
    if not n or n == 0 then return end -- not loaded yet: keep what we have
    local gd = OA.GuildData()
    if gd then gd.classes = gd.classes or {} end
    local myGuid = UnitGUID("player")
    local seen, changed, dirty = {}, not OA.rosterLoaded, false
    local renames = {}
    for i = 1, n do
        local name, _, rankIndex, level, _, _, _, _, online, _, classFile, _, _, _, _, _, guid = GetGuildRosterInfo(i)
        if name then
            local full = OA.FullName(name)
            -- The roster spells my name the way everyone else's client will.
            if guid and myGuid and guid == myGuid then OA.SetMe(full) end
            local r = roster[full]
            if not r then
                r = {}
                roster[full] = r
                changed = true
            end
            if r.rank ~= rankIndex or r.class ~= classFile or r.level ~= level or r.online ~= online then
                dirty = true
            end
            r.rank, r.class, r.level, r.online = rankIndex, classFile, level, online
            seen[full] = true
            -- Remember classes, for recruits and members who are offline.
            if gd and classFile then gd.classes[full] = classFile end
            -- And who each GUID is, to notice renames. Only once the realm name is known:
            -- before that a "Name-Realm" could be read as a surname, which isn't a rename.
            if gd and type(guid) == "string" and guid ~= "" and RealmName() ~= "" then
                gd.guids = gd.guids or {}
                local was = gd.guids[guid]
                if was and was ~= full then renames[#renames + 1] = { was, full } end
                gd.guids[guid] = full
            end
        end
    end
    -- A rename is real only when the old name is gone from the roster (one character, one
    -- name) and was saved the way names are saved now.
    for _, r in ipairs(renames) do
        local was, now = r[1], r[2]
        if not seen[was] and OA.NameKey(was) == was then
            MoveMember(gd, was, now)
            changed = true
        end
    end
    for name in pairs(roster) do
        if not seen[name] then
            roster[name] = nil
            changed = true
        end
    end
    if changed then
        OA.rosterLoaded = true
        OA.rosterVersion = OA.rosterVersion + 1
    end
    if OA.OnRosterUpdated then OA.OnRosterUpdated() end
    -- Pages only need redrawing when someone joined, left, or changed (online, level, rank).
    if changed or dirty then OA.FireUpdate() end
end

local rosterPending = false
local function QueueRoster()
    if rosterPending then return end
    rosterPending = true
    C_Timer.After(1, function()
        rosterPending = false
        OA.RefreshRoster()
    end)
end

function OA.IsOfficer(name)
    local r = roster[name]
    return r ~= nil and r.rank <= OA.CONFIG.officerMaxRank
end

function OA.IAmOfficer()
    local _, _, rankIndex = GetGuildInfo("player")
    return rankIndex ~= nil and rankIndex <= OA.CONFIG.officerMaxRank
end

-- A typed name -> a roster key. "Patanth Mcdunderson" or "Patanth-Mcdunderson" match exactly;
-- a first name alone ("Patanth") matches when only one guild member has it.
function OA.ResolveMember(input)
    if not input or input == "" then return nil end
    local key = OA.NameKey(input)
    local low = key and key:lower() or input:lower()
    local byFirst
    for name in pairs(roster) do
        local l = name:lower()
        if l == low or OA.ShortName(name):lower() == low then return name end
        if l:match("^[^%s%-]+") == low then
            if byFirst then byFirst = false elseif byFirst == nil then byFirst = name end
        end
    end
    return byFirst or nil
end

-------------------------------------------------------------------------------
-- Messaging (guild addon channel; the game only delivers it to guild members)
--   H                      hello: I just logged in, please send me your records
--   H;new                  hello from someone whose saved data is empty (reinstall, new PC)
--   H;...;d=1              hello from 0.1.4+: answer with a digest, not all your records
--   G;recs;recruits        my digest (count.checksum of my records, and of my recruits)
--   S;recs;recruits        0.1.5+: my digest again, a moment after my own hello, so anyone
--                          whose copy of me is out of date asks for it
--   R;name;name...         those people's data differs from mine: please send it
--   M;rec;rec...           my own records
--   Y;target;rec;rec...    what I know about target, sent back to a "new" hello so its
--                          history comes back. Merged quietly.
--   C;entry;entry...       recruitment log entries (Recruitment.lua)
--   rec = id,earnedAt,,,old,dated   (old = "1" catch-up progress, dated = "1" the game's date;
--         the two empty fields were officer grants/revokes in older versions)
-------------------------------------------------------------------------------
-- Sending too much too fast gets a player disconnected, and the game may also drop addon
-- messages that come too quickly. So messages go out paced by size, the way ChatThrottleLib
-- does it - and through ChatThrottleLib itself when another addon (Questie, for one) has
-- loaded it, so every addon shares one budget. A message the game refuses as throttled is
-- tried again a few times; one it refuses for any other reason is dropped.
local CPS, BURST, OVERHEAD = 600, 1500, 40   -- bytes per second, bucket size, per-message cost
local MAX_QUEUE, MAX_TRIES = 300, 5
local queue, sending = {}, false
local tokens, tokensAt = BURST, nil -- the bucket refills while idle too

local THROTTLED = { [3] = true, [8] = true } -- Enum.SendAddonMessageResult throttle codes

local function Pump()
    local item = queue[1]
    if not item then sending = false return end
    local now = GetTime()
    tokens = math.min(BURST, tokens + (now - (tokensAt or now)) * CPS)
    tokensAt = now
    local cost = #item.m + OVERHEAD
    if tokens < cost then
        C_Timer.After((cost - tokens) / CPS + 0.05, Pump)
        return
    end
    local ok, result = pcall(C_ChatInfo.SendAddonMessage, OA.PREFIX, item.m, "GUILD")
    if ok and THROTTLED[result] and item.tries < MAX_TRIES then
        item.tries = item.tries + 1
        C_Timer.After(2 * item.tries, Pump) -- leave it at the front, wait, try again
        return
    end
    table.remove(queue, 1)
    tokens = tokens - cost
    C_Timer.After(0.1, Pump)
end

-- prio for ChatThrottleLib: "NORMAL" for small, time-sensitive messages, "BULK" for records.
function OA.Send(m, prio)
    if not IsInGuild() then return end
    local ctl = rawget(_G, "ChatThrottleLib")
    if type(ctl) == "table" and type(ctl.SendAddonMessage) == "function" then
        if pcall(ctl.SendAddonMessage, ctl, prio or "BULK", OA.PREFIX, m, "GUILD") then return end
    end
    if #queue >= MAX_QUEUE then return end -- something is badly wrong; the next sync resends
    queue[#queue + 1] = { m = m, tries = 0 }
    if not sending then
        sending = true
        Pump()
    end
end

local splitPatterns = {}
local function Split(s, sep)
    local pat = splitPatterns[sep]
    if not pat then
        pat = "(.-)" .. sep
        splitPatterns[sep] = pat
    end
    local t = {}
    for p in (s .. sep):gmatch(pat) do t[#t + 1] = p end
    return t
end

local function EncodeRec(id, rec)
    return table.concat({ id, rec.t or "", "", "", rec.old and "1" or "", rec.dated and "1" or "" }, ",")
end

-- id, earnedAt, old, dated. Records from older versions: a revoked one is skipped (no
-- time), a granted one counts as catch-up.
-- Anything malformed comes back with no time, which MergeRecord ignores.
local function DecodeRec(s)
    local f = Split(s, ",")
    local id = f[1]
    if type(id) ~= "string" or #id > 32 or not id:match("^[%w_]+$") then return nil end
    local t = tonumber(f[2])
    if not OA.ValidTime(t) then return id, nil end
    local r = tonumber(f[4])
    if r and r >= t then t = nil end
    local granted = f[3] ~= nil and f[3] ~= ""
    return id, t, f[5] == "1" or granted, f[6] == "1" and not granted
end

-- My records that changed and haven't been shared yet. New unlocks are collected for a
-- moment and go out packed together (a boss kill or a login catch-up can unlock many at
-- once), instead of one message each.
local unsent, flushPending = {}, false

local function SendRecordsFor(name, header)
    local gd = OA.GuildData()
    local m = gd and gd.members[name]
    if not m then return end
    if name == OA.Me() and header == "M" then wipe(unsent) end -- this sends them all anyway
    local buf = header
    for id, rec in pairs(m) do
        local e = EncodeRec(id, rec)
        if #buf + 1 + #e > 250 then
            OA.Send(buf)
            buf = header
        end
        buf = buf .. ";" .. e
    end
    if buf ~= header then OA.Send(buf) end
end

local function FlushRecords()
    flushPending = false
    local gd = OA.GuildData()
    local m = gd and OA.Me() and gd.members[OA.Me()]
    local buf = "M"
    for id in pairs(unsent) do
        local rec = m and m[id]
        if rec then
            local e = EncodeRec(id, rec)
            if #buf + 1 + #e > 250 then
                OA.Send(buf)
                buf = "M"
            end
            buf = buf .. ";" .. e
        end
    end
    wipe(unsent)
    if buf ~= "M" then OA.Send(buf) end
end
OA.FlushRecords = FlushRecords

local function MarkUnsent(id)
    unsent[id] = true
    if not flushPending then
        flushPending = true
        C_Timer.After(1, FlushRecords)
    end
end
OA.MarkUnsent = MarkUnsent

-- All my records and recruits, for a hello from a version older than 0.1.4 (no digests),
-- at most once a minute however many people log in.
local lastFullSend = -1000
local function SendMyRecords()
    if GetTime() - lastFullSend < 60 then return end
    lastFullSend = GetTime()
    SendRecordsFor(OA.Me(), "M")
    if OA.SendRecruits then OA.SendRecruits(false) end
end

-------------------------------------------------------------------------------
-- Digests. Answering every hello with all my records meant that one login in a big guild
-- set off hundreds of messages, nearly all repeating what the newcomer already had. Now a
-- 0.1.4+ hello is answered with one short digest per guildmate; the newcomer compares it
-- with its own copy and asks ("R") only for the people whose data differs. Two clients with
-- the same records get the same digest, whatever order they were stored in.
-------------------------------------------------------------------------------
local function StrHash(s)
    local h = 5381
    for i = 1, #s do h = (h * 33 + s:byte(i)) % 4294967296 end
    return h
end
OA._StrHash = StrHash

local digestCache = {} -- name -> { gd, recVersion, digest of their records }
local function RecordsDigest(gd, name)
    local c = digestCache[name]
    if c and c[1] == gd and c[2] == OA.recVersion then return c[3] end
    local n, sum = 0, 0
    for id, rec in pairs(gd.members[name] or {}) do
        if type(rec) == "table" then
            n = n + 1
            sum = (sum + StrHash(EncodeRec(id, rec))) % 4294967296
        end
    end
    local d = n .. "." .. sum
    digestCache[name] = { gd, OA.recVersion, d }
    return d
end

-- "records;recruits", as I know them for name.
function OA.Digest(name)
    local gd = OA.GuildData()
    if not gd or not name then return nil end
    local r = OA.RecruitDigest and OA.RecruitDigest(name) or "0.0"
    return RecordsDigest(gd, name) .. ";" .. r
end

local DIGEST_WINDOW = 90 -- digests are only looked at this long after my own hello
-- digestDue: when the digest I've scheduled goes out (a time, not a flag, so nothing can
-- stay stuck if a timer is ever lost).
local helloAt, digestDue = nil, -1000
local function SendDigest()
    digestDue = -1000
    local d = OA.Digest(OA.Me())
    if d then OA.Send("G;" .. d, "NORMAL") end
end

-- Asked for my data: sent once for everyone who asked in the same moment, and at most
-- every 10 s.
local dumpDue, lastAsked = -1000, -1000
local function ScheduleDump()
    if GetTime() <= dumpDue + 1 then return end
    local wait = math.max(1 + math.random() * 2, lastAsked + 10 - GetTime())
    dumpDue = GetTime() + wait
    C_Timer.After(wait, function()
        dumpDue = -1000
        lastAsked = GetTime()
        lastFullSend = GetTime()
        SendRecordsFor(OA.Me(), "M")
        if OA.SendRecruits then OA.SendRecruits(false) end
    end)
end

local wanted, wantDue = {}, -1000
local SendWants
-- Ask for someone's data, together with whoever else turns out to differ in the next moment.
-- The wait is a little random: everyone hears every request, so when several guildmates want
-- the same person's data, the first to ask speaks for the rest (see handlers.R).
local function Want(name)
    wanted[name] = true
    if GetTime() > wantDue + 1 then
        local wait = 1.5 + math.random() * 2
        wantDue = GetTime() + wait
        C_Timer.After(wait, SendWants)
    end
end

function SendWants()
    wantDue = -1000
    local buf = "R"
    for name in pairs(wanted) do
        if #buf + 1 + #name > 250 then
            OA.Send(buf, "NORMAL")
            buf = "R"
        end
        buf = buf .. ";" .. name
    end
    wipe(wanted)
    if buf ~= "R" then OA.Send(buf, "NORMAL") end
end

-------------------------------------------------------------------------------
-- Taking back a wrong record about myself. Older versions gave alts their main's Legacy
-- challenges (they're account-wide). Once the game proves this character never did one
-- (OA.LegacyNotMine), its caught-up record is removed here and the guild is told ("D;id;...").
-- Only caught-up records (old or dated) can go: one seen happening live never does, and
-- nobody can remove anyone else's. The list is kept for 60 days and sent at every login, for
-- guildmates who were offline the first time.
-------------------------------------------------------------------------------
local DROP_DAYS = 60

local function SendDrops(ids)
    local buf = "D"
    for _, id in ipairs(ids) do
        if #buf + 1 + #id > 250 then
            OA.Send(buf)
            buf = "D"
        end
        buf = buf .. ";" .. id
    end
    if buf ~= "D" then OA.Send(buf) end
end

-- Removes my wrong caught-up records; returns how many.
-- Profession ones are only looked at once per character and guild (c.profsCleaned), to clean up
-- after the old versions: later on, a missing skill means the profession was unlearned, and
-- what was earned with it stays.
function OA.DropWrongRecords()
    local me, gd = OA.Me(), OA.GuildData()
    local m = me and gd and gd.members[me]
    if not m or not OA.LegacyNotMine then return 0 end
    local c = OA.CharData()
    local key = OA.DataKey() or ""
    local cleaned = type(c.profsCleaned) == "table" and c.profsCleaned or {}
    local profsDone = cleaned[key]
    if not profsDone and OA.ProfessionsReadable and OA.ProfessionsReadable() then
        cleaned[key] = true
        c.profsCleaned = cleaned
    end
    local ids = {}
    for id, rec in pairs(m) do
        local def = OA.byId[id]
        if def and (rec.old or rec.dated) and not (def.skillLine and profsDone) and OA.LegacyNotMine(def) then ids[#ids + 1] = id end
    end
    if #ids == 0 then return 0 end
    c.dropped = c.dropped or {}
    local now = GetServerTime()
    for _, id in ipairs(ids) do
        m[id] = nil
        c.dropped[id] = now
    end
    OA.recVersion = OA.recVersion + 1
    SendDrops(ids)
    OA.Print(("Removed %d achievement%s this character got by mistake from another character on your account."):format(
        #ids, #ids == 1 and "" or "s"))
    if OA.FireUpdate then OA.FireUpdate() end
    return #ids
end

local function SendOldDrops()
    local c = OA.CharData()
    if not c.dropped then return end
    local cutoff, ids = GetServerTime() - DROP_DAYS * 86400, {}
    for id, t in pairs(c.dropped) do
        if type(t) ~= "number" or t < cutoff then c.dropped[id] = nil else ids[#ids + 1] = id end
    end
    if next(c.dropped) == nil then c.dropped = nil end
    SendDrops(ids)
end

-- My own digest ("S;recs;recruits"), so guildmates whose copy of me is out of date (they missed
-- a message) ask for it. Sent a moment after my hello: by then the catch-up unlocks of this
-- login have gone out, and the digest includes them.
local SELF_DIGEST_WAIT = 12
local function SendSelfDigest()
    local d = OA.Digest(OA.Me())
    if d then OA.Send("S;" .. d, "NORMAL") end
end

-- wasEmpty: my saved data had nothing for me at login, so ask the guild for my history.
-- My records aren't sent at login (0.1.4 sent them all, every login, to everyone): what I
-- earn goes out as it happens, guildmates who were offline catch up when they log in (their
-- hello), and anyone who missed something asks after my digest.
local wasEmpty, restoreAsked = false, nil
function OA.Sync()
    if wasEmpty then
        OA.Send("H;new;v=" .. OA.VERSION .. ";d=1", "NORMAL")
        restoreAsked = GetTime()
        wasEmpty = false
    else
        OA.Send("H;v=" .. OA.VERSION .. ";d=1", "NORMAL")
    end
    helloAt = GetTime()
    SendOldDrops()
    if OA.SendRecruits then OA.SendRecruits(true) end -- officers: the whole recruitment log
    C_Timer.After(SELF_DIGEST_WAIT, SendSelfDigest)
end

-------------------------------------------------------------------------------
-- Who has the addon, and with which version. Learned from every message they send; the
-- version comes with their hello ("H;v=0.1.2"), or with a "V;0.1.2" reply when someone
-- with an older version logs in. Only one newer client replies (whoever's random wait ends
-- first; the rest hear it and stay quiet), so a login doesn't set off a wave of messages.
-- If anyone has a newer version than mine, I'm told once.
-------------------------------------------------------------------------------
-- Kept per guild in the saved data: gd.users[name] = { v = version or nil, t = last heard }.
local USER_DAYS = 30        -- not heard from in this long: probably uninstalled, not counted
local newerSeen, versionReply = nil, nil

local function Users()
    local gd = OA.GuildData()
    if not gd then return nil end
    gd.users = gd.users or {}
    return gd.users
end

local function SawUser(name, v)
    local users = Users()
    if not users or not name then return end
    local u = users[name] or {}
    users[name] = u
    u.t = GetServerTime()
    if v and v:match("^%d+[%.%d]*$") and #v <= 16 then
        u.v = v
        if OA.CompareVersions(v, OA.VERSION) > 0 and (not newerSeen or OA.CompareVersions(v, newerSeen) > 0) then
            newerSeen = v
            OA.Print(("A guildmate has OpenAchievement %s (you have %s). Update it from CurseForge when you can."):format(v, OA.VERSION))
        end
    end
end
OA.SawUser = SawUser

-- How many guildmates have the addon, and how many of those are online now.
-- (Only current guild members; their version, if known, is in Users()[name].v.)
function OA.AddonUserCount()
    local total, online = 0, 0
    local cutoff = GetServerTime() - USER_DAYS * 86400
    for name, u in pairs(Users() or {}) do
        local r = OA.roster and OA.roster[name]
        if name ~= OA.Me() and r and (u.t or 0) >= cutoff then
            total = total + 1
            if r.online then online = online + 1 end
        end
    end
    return total, online
end
function OA.AddonUsers() return Users() or {} end

local handlers = {}

handlers.V = function(sender, parts)
    SawUser(sender, parts[2])
    if versionReply and OA.CompareVersions(parts[2], versionReply) >= 0 then versionReply = nil end
end

-- Someone with empty saved data gets their history back from ONE guildmate: everyone waits
-- a random moment, and whoever's turn comes first answers; the rest see the answer and stay
-- quiet.
local restoreWait = {}
handlers.H = function(sender, parts)
    local isNew, theirs, digest = false, nil, false
    for i = 2, #parts do
        if parts[i] == "new" then isNew = true end
        if parts[i] == "d=1" then digest = true end
        local v = parts[i]:match("^v=(.+)$")
        if v then theirs = v end
    end
    SawUser(sender, theirs)
    -- Behind (or too old to say): one of us tells them there's something newer.
    if OA.CompareVersions(theirs or "0", OA.VERSION) < 0 then
        versionReply = OA.VERSION
        C_Timer.After(3 + math.random() * 12, function()
            if versionReply then
                versionReply = nil
                OA.Send("V;" .. OA.VERSION, "NORMAL")
            end
        end)
    end
    if digest then
        -- One digest answers every hello heard while it waits.
        if GetTime() > digestDue + 1 then
            local wait = 2 + math.random() * 8
            digestDue = GetTime() + wait
            C_Timer.After(wait, SendDigest)
        end
    else
        C_Timer.After(2 + math.random() * 8, SendMyRecords) -- older versions
    end
    if isNew then
        local gd = OA.GuildData()
        if gd and gd.members[sender] and next(gd.members[sender]) then
            restoreWait[sender] = true
            C_Timer.After(1 + math.random() * 6, function()
                if restoreWait[sender] then
                    restoreWait[sender] = nil
                    SendRecordsFor(sender, "Y;" .. sender)
                end
            end)
        end
    end
end

-- A guildmate's digest, after my hello: ask for their data if mine differs.
handlers.G = function(sender, parts)
    if not helloAt or GetTime() - helloAt > DIGEST_WINDOW then return end
    local theirs = tostring(parts[2]) .. ";" .. tostring(parts[3])
    if #theirs > 48 or theirs == OA.Digest(sender) then return end
    Want(sender)
end

-- A guildmate's own digest, after their login: ask for their data if my copy differs.
handlers.S = function(sender, parts)
    local theirs = tostring(parts[2]) .. ";" .. tostring(parts[3])
    if #theirs > 48 or theirs == OA.Digest(sender) then return end
    Want(sender)
end

-- Someone asking for data. Mine: send it. Anyone else's: whoever has it sends it to the whole
-- guild, so I needn't ask for it too.
handlers.R = function(sender, parts)
    local me, mine = OA.Me(), false
    for i = 2, #parts do
        if parts[i] == me then mine = true else wanted[parts[i]] = nil end
    end
    if mine then ScheduleDump() end
end

handlers.M = function(sender, parts)
    for i = 2, #parts do
        local id, t, old, dated = DecodeRec(parts[i])
        OA.MergeRecord(sender, id, t, old, dated)
    end
end

-- Whether a restored record about me is believable: anything my own game data can measure
-- (level, statistics, quests, skills...) must actually be done. Only things the game keeps
-- no trace of (a boss kill seen live, a guild group, a chat phrase) are taken on trust.
-- Kinds counted in my own saved data (gone when it was wiped, which is when a restore
-- happens), so the game can't confirm them.
-- Pets too: the ones in the bank are only known from saved data until it's opened again.
local SAVED_KINDS = { days = true, counter = true, goldin = true, goldout = true, pets = true }
local function Plausible(id)
    local def = OA.byId[id]
    if not def then return true end -- a Legacy id not loaded yet: MergeRecord decides
    if SAVED_KINDS[def.kind] then return true end
    local ok, cur, goal = pcall(OA.Progress, def)
    if ok and cur and goal and cur < goal then return false end
    return true
end
OA._Plausible = Plausible -- for tests

-- Records about someone, from a guildmate. Records about ME are only taken when I asked
-- (an empty-data hello), only from someone in the guild roster, only if they're believable,
-- and never announced: they're history, not news.
handlers.Y = function(sender, parts)
    local target = parts[2]
    if not target then return end
    restoreWait[target] = nil -- someone else answered
    if target == OA.Me() and restoreAsked and GetTime() - restoreAsked < 120 then
        if OA.rosterLoaded and not OA.roster[sender] then return end
        local n = 0
        for i = 3, #parts do
            local id, t, old, dated = DecodeRec(parts[i])
            if id and t and Plausible(id) and OA.MergeRecord(target, id, t, old, dated) then n = n + 1 end
        end
        if n > 0 then OA.Print(("Restored %d of your achievements from %s."):format(n, OA.ShortName(sender))) end
    end
end

-- A guildmate taking back their own wrong caught-up records.
handlers.D = function(sender, parts)
    local gd = OA.GuildData()
    local m = gd and gd.members[sender]
    if not m then return end
    local n = 0
    for i = 2, #parts do
        local id = parts[i]
        local rec = type(id) == "string" and #id <= 32 and m[id]
        if type(rec) == "table" and (rec.old or rec.dated) then
            m[id] = nil
            n = n + 1
        end
    end
    if n > 0 then
        unconfirmed[m] = nil
        OA.recVersion = OA.recVersion + 1
        if OA.FireUpdate then OA.FireUpdate() end
    end
end

handlers.C = function(sender, parts)
    if OA.ReceiveRecruits then OA.ReceiveRecruits(sender, parts) end
end

-- Messages come from other people's clients, whatever version or state they're in: a
-- malformed one must never throw an error on this screen, so each is handled under pcall
-- and simply ignored if anything goes wrong.
local function OnAddonMessage(prefix, text, channel, sender)
    if prefix ~= OA.PREFIX or channel ~= "GUILD" or type(text) ~= "string" or #text > 255 then return end
    sender = OA.FullName(sender)
    if not sender or sender == OA.Me() or not OA.GuildData() then return end
    local parts = Split(text, ";")
    local handler = handlers[parts[1]]
    if handler then
        pcall(SawUser, sender) -- any message means they have the addon
        pcall(handler, sender, parts)
    end
end
OA._OnAddonMessage = OnAddonMessage -- for tests

-------------------------------------------------------------------------------
-- Earning
-------------------------------------------------------------------------------
-- Guild chat gets one line per burst: a quest turn-in that finishes a zone, a zone count and
-- a quest total at once says so in a single message, not three.
local announceQueue = {}
-- Posting to chat, through whichever function this client has. A failure is said in chat
-- (with the game's own error text) instead of a Lua error, so a bug report can quote it.
local function SendChat(msg, channel)
    local send = (C_ChatInfo and C_ChatInfo.SendChatMessage) or rawget(_G, "SendChatMessage")
    if type(send) ~= "function" then
        OA.Print("|cffff6060Couldn't post to chat: this client has no chat-sending function.|r")
        return false
    end
    local ok, err = pcall(send, msg, channel)
    if not ok then
        OA.Print("|cffff6060Couldn't post to " .. tostring(channel):lower() .. " chat:|r " .. tostring(err))
    end
    return ok
end
OA.SendChat = SendChat

-- The game only lets an addon post to guild chat during a click or key press (from a timer
-- it's blocked: "Interface action failed because of an AddOn"). So an unlock doesn't post by
-- itself: the message waits, and the pop-up's Share button posts it. The offer lasts as long
-- as the pop-up is on screen (OA.ClearPendingShare when it goes).
local SHARE_FOR = 900 -- waiting achievements are offered this long (seconds)
local pendingShare, pendingAt = {}, -1000 -- achievements not shared yet, and when the last came
-- Whether what's waiting came from /oa testunlock, a real unlock, or both. Only a share that's
-- all test says "(test)".
local shareHasTest, shareHasReal = false, false

local function BuildAnnounce(list)
    local pts, links = 0, {}
    for i, def in ipairs(list) do
        pts = pts + def.points
        if i <= 3 then links[#links + 1] = OA.LinkText(def) end
    end
    local text
    if #list == 1 then
        text = links[1]
    elseif #list <= 3 then
        text = table.concat(links, ", ", 1, #links - 1) .. " and " .. links[#links]
    else
        text = table.concat(links, ", ") .. (" and %d more"):format(#list - 3)
    end
    local msg = ("I earned %s (+%d points)!"):format(text, pts)
    if #msg > 255 then msg = ("I earned %d achievements (+%d points)!"):format(#list, pts) end
    return msg
end

-- Whether there's something waiting to be shared (the pop-up says "click to share").
function OA.HasPendingShare()
    if #announceQueue > 0 then return true end
    return #pendingShare > 0 and GetTime() - pendingAt <= SHARE_FOR
end

-- The unlocks of the last moment join the waiting ones.
local function FlushAnnounce()
    local list = announceQueue
    announceQueue = {}
    if #list == 0 then return end
    if GetTime() - pendingAt > SHARE_FOR then
        wipe(pendingShare)
        shareHasTest, shareHasReal = false, false
    end
    for _, it in ipairs(list) do
        pendingShare[#pendingShare + 1] = it.def
        if it.test then shareHasTest = true else shareHasReal = true end
    end
    pendingAt = GetTime()
end

-- The pop-up has gone: whatever wasn't shared isn't offered any more.
function OA.ClearPendingShare()
    wipe(announceQueue)
    wipe(pendingShare)
    shareHasTest, shareHasReal = false, false
end

-- Called from a click (the pop-up's Share button) or /oa share: posts the waiting achievements.
function OA.SharePending()
    FlushAnnounce()
    if #pendingShare == 0 or GetTime() - pendingAt > SHARE_FOR then
        wipe(pendingShare)
        shareHasTest, shareHasReal = false, false
        OA.Print("Nothing new to share.")
        return false
    end
    if not IsInGuild() then return false end
    local msg = BuildAnnounce(pendingShare)
    if shareHasTest and not shareHasReal then msg = "(test) " .. msg end
    wipe(pendingShare)
    shareHasTest, shareHasReal = false, false
    return SendChat(msg, "GUILD")
end

-- /oa testunlock [clean]: a pretend unlock of one of my achievements (an earned one, so nothing
-- new is claimed), to try the pop-up and its Share button without earning anything. clean: the
-- pop-up looks like a real one (for screenshots); the guild message still says it's a test.
function OA.TestUnlock(clean)
    local gd = OA.GuildData()
    local mine = gd and OA.Me() and gd.members[OA.Me()] or {}
    local pick
    for _, def in ipairs(OA.ACHIEVEMENTS) do
        if OA.IsEarnedRec(mine[def.id]) and not def.secret then pick = def break end
    end
    pick = pick or OA.byId.lvl10 or OA.ACHIEVEMENTS[1]
    if not OA.db.settings.announce then
        OA.Print("Sharing is turned off (/oa announce to turn it on): only the pop-up will show.")
    end
    OA.OnEarned(pick.id, { test = true, clean = clean })
end

-- /oa testshare [later]: posts a test line to guild chat through the same code as a real
-- unlock. "now" runs from the key press of the command; "later" waits 1.5 s on a timer, as a
-- real unlock does. If only "later" fails, the game refuses guild chat that isn't sent from a
-- key press or click.
function OA.TestShare(later)
    if not IsInGuild() then
        OA.Print("You're not in a guild.")
        return
    end
    local def = OA.byId.lvl10 or OA.ACHIEVEMENTS[1]
    local function Go(how)
        local ok = SendChat(("OpenAchievement test (%s): %s"):format(how, OA.LinkText(def)), "GUILD")
        OA.Print(("Test share (%s): %s"):format(how, ok and "sent without an error. Did it show in guild chat?"
            or "failed (see above)."))
    end
    if later then
        OA.Print("Test share: posting in 1.5 seconds, from a timer like a real unlock...")
        C_Timer.After(1.5, function() Go("timer") end)
    else
        Go("key press")
    end
end

local shotPending = false
-- opts.test: /oa testunlock - everything an unlock does, but nothing is recorded, the pop-up
-- shows even when turned off, and the guild message says it's a test.
function OA.OnEarned(id, opts)
    local def = OA.byId[id]
    if not def or (opts and opts.silent) then return end
    local test = opts and opts.test or false
    local popup = (OA.db.settings.toast or test) and OA.ShowToast
    -- Queued for sharing first, so the pop-up shows its Share button. No pop-up, no offer:
    -- sharing is only possible from it.
    if popup and OA.db.settings.announce and IsInGuild() then
        announceQueue[#announceQueue + 1] = { def = def, test = test }
        if #announceQueue == 1 then C_Timer.After(1.5, FlushAnnounce) end
    end
    if popup then OA.ShowToast(def, (test and not opts.clean) and "TEST UNLOCK" or nil) end
    OA.Print(("%s: %s%s|r (+%d points)"):format(test and "Test unlock (nothing is recorded)" or "Achievement earned",
        OA.COLOR, def.name, def.points))
    -- A screenshot once the pop-up is on screen (off unless turned on in the options).
    if OA.db.settings.screenshot and not shotPending and not test then
        shotPending = true
        C_Timer.After(1.2, function()
            shotPending = false
            if Screenshot then pcall(Screenshot) end
        end)
    end
end

-- Award an automatic achievement to myself. silent = catching up on progress from before
-- the addon was installed: use the game's own date for it when there is one (Legacy.lua),
-- else mark it "old" (its date is just when the addon noticed).
function OA.Award(id, silent)
    local me = OA.Me()
    if OA.GetRecord(me, id) then return end
    local t, old, dated = GetServerTime(), nil, nil
    if silent then
        local def = OA.byId[id]
        local real = def and OA.TrueDate and OA.TrueDate(def)
        if real then t, dated = real, true else old = true end
    end
    local _, newly = OA.MergeRecord(me, id, t, old, dated)
    if newly then
        local c = OA.CharData()
        if c.dropped then c.dropped[id] = nil end
        MarkUnsent(id)
        OA.OnEarned(id, { silent = silent })
    end
end

-- Give my caught-up achievements the game's own date where it has one, so they show when
-- they really happened. Only "old" records: a live one already has its exact time.
function OA.RebaseDates()
    if not OA.TrueDate then return end
    local me = OA.Me()
    local gd = OA.GuildData()
    local m = gd and gd.members[me]
    if not m then return end
    local changed = {}
    for id, rec in pairs(m) do
        local def = rec.old and OA.byId[id]
        local real = def and OA.TrueDate(def)
        if real then changed[#changed + 1] = { id, real } end
    end
    for _, c in ipairs(changed) do -- (not while walking m: merging replaces its entries)
        if OA.MergeRecord(me, c[1], c[2], nil, true) then MarkUnsent(c[1]) end
    end
end

-------------------------------------------------------------------------------
-- Automatic tracking
--
-- Reading game state (skills, statistics, collections) is the expensive part, and a check
-- looks at every achievement. So each value is read at most once per check: GetTime() is
-- the same for everything done in one frame, and that's what the cache is keyed on.
-------------------------------------------------------------------------------
local started = false -- set once the guild is known (Start, below)
local startedFor = nil -- the data (OA.DataKey) Start ran for

-- The game can say "not in a guild" for a moment (loading screens). Until that has settled
-- (PLAYER_GUILD_UPDATE, below) nothing is checked or earned: against the empty "no guild" data
-- everything I already have would be announced again.
local function DataMoved()
    return started and OA.DataKey() ~= startedFor
end

local memo, memoAt = {}, -1
local function Memo(key, fn, ...)
    local now = GetTime()
    if now ~= memoAt then
        memoAt = now
        wipe(memo)
    end
    local v = memo[key]
    if v == nil then
        v = fn(...)
        memo[key] = v
    end
    return v
end

-- Profession skill, read the way WoW: Forever reports it. Forever's crafting skill lines
-- (2937...) belong to the classic parent professions that GetProfessions reports.
local SKILL_PARENT = { [2937] = 171, [2938] = 164, [2940] = 333, [2941] = 202, [2945] = 165, [2948] = 197 }

-- { byLine = { [skillLine] = rank }, byName = { [name] = rank } } for every profession known.
local function ReadProfessions()
    local byLine, byName = {}, {}
    if GetProfessions and GetProfessionInfo then
        local list = (function(...) return { n = select("#", ...), ... } end)(GetProfessions())
        for i = 1, list.n do
            if list[i] then
                local ok, name, _, rank, _, _, _, skillLine = pcall(GetProfessionInfo, list[i])
                rank = ok and tonumber(rank)
                if rank then
                    if tonumber(skillLine) then byLine[skillLine] = rank end
                    if name then byName[name] = math.max(byName[name] or 0, rank) end
                end
            end
        end
    end
    if GetNumSkillLines and GetSkillLineInfo then -- older clients
        for i = 1, tonumber(GetNumSkillLines()) or 0 do
            local name, isHeader, _, rank = GetSkillLineInfo(i)
            if name and not isHeader and rank then byName[name] = math.max(byName[name] or 0, rank) end
        end
    end
    return { byLine = byLine, byName = byName }
end
local function Professions() return Memo("prof", ReadProfessions) end

-- Whether this client's profession list can be read at all (it lists at least one skill).
function OA.ProfessionsReadable()
    local p = Professions()
    return next(p.byLine) ~= nil or next(p.byName) ~= nil
end

local function ReadSkillByLine(line)
    local p = Professions()
    local v = p.byLine[line] or (SKILL_PARENT[line] and p.byLine[SKILL_PARENT[line]]) or 0
    local fn = C_TradeSkillUI and C_TradeSkillUI.GetProfessionInfoBySkillLineID
    -- Only on a client with no profession list of its own: the trade skill API answers for
    -- whatever profession window is open, so while looking at someone else's it gives THEIR
    -- skill (and opening it is what sets off a check). The list is always this character's.
    local canList = (GetProfessions and GetProfessionInfo) or (GetNumSkillLines and GetSkillLineInfo)
    if fn and not canList then
        local ok, info = pcall(fn, line)
        local lvl = ok and type(info) == "table" and tonumber(info.skillLevel)
        if lvl and lvl > v then v = lvl end
    end
    return v
end
function OA.SkillByLine(line) return Memo("line" .. line, ReadSkillByLine, line) end

-- A profession's skill by its English name ("Cooking"), in case a client numbers it differently.
function OA.SkillByName(name)
    return name and Professions().byName[name] or 0
end

local function Skill(def)
    return math.max(def.skillLine and OA.SkillByLine(def.skillLine) or 0, OA.SkillByName(def.skillName))
end
OA.Skill = Skill

-------------------------------------------------------------------------------
-- Game statistics (the Statistics tab's numbers). WoW: Forever keeps many of them:
-- quests, kills, deaths, battlegrounds, boss kills, gold, mounts and pets owned...
-- They come back as text ("1,234", "--"); money ones as copper or a coin string.
-------------------------------------------------------------------------------
local function ReadMoneyStat(id)
    if not GetStatistic then return 0 end
    local ok, val = pcall(GetStatistic, id)
    if not ok then return 0 end
    if type(val) == "number" then return math.floor(val / 10000) end
    if type(val) ~= "string" or val == "" or val == "--" then return 0 end
    local gold = val:match("([%d,%.]+)%s*|T[^|]*GoldIcon")
    if gold then return tonumber((gold:gsub("[,%.]", ""))) or 0 end
    if val:find("|T", 1, true) then return 0 end
    local copper = tonumber((val:gsub("[,%.%s]", "")))
    return copper and math.floor(copper / 10000) or 0
end

local function ReadStat(id)
    if not GetStatistic then return 0 end
    local ok, val = pcall(GetStatistic, id)
    if not ok then return 0 end
    if type(val) == "number" then return val end
    if type(val) ~= "string" or val == "" or val == "--" then return 0 end
    if val:find("|T", 1, true) then return ReadMoneyStat(id) end
    return tonumber((val:gsub("[,%.%s]", ""))) or 0
end

-- One statistic, or the sum of a list of them.
function OA.Stat(id)
    if type(id) == "table" then
        local sum = 0
        for _, one in ipairs(id) do sum = sum + Memo(one, ReadStat, one) end
        return sum
    end
    return Memo(id, ReadStat, id)
end

-- A gold statistic, in whole gold.
function OA.MoneyStat(id)
    return Memo("g" .. id, ReadMoneyStat, id)
end

local STAT_MOUNTS, STAT_PETS, STAT_MOST_GOLD = 339, 338, 334
local STAT_DEATHS = 60

-- Mounts and pets: WoW: Forever counts them in its statistics ("Mounts owned", "Vanity pets
-- owned"). Other clients: the old companion list.
local function Companions(kind)
    if not GetNumCompanions then return 0 end
    local ok, n = pcall(GetNumCompanions, kind)
    return ok and tonumber(n) or 0
end
function OA.MountCount()
    local n = OA.Stat(STAT_MOUNTS)
    return n > 0 and n or Memo("cm", Companions, "MOUNT")
end
-- Vanity pets the classic way: summoned from items kept in bags (or the bank), not learned.
-- Each kind counts once, however many copies. Item class 15 (Miscellaneous), subclass 2
-- (Companion Pets).
local PET_CLASS, PET_SUBCLASS = 15, 2
local function BagSlots(bag)
    local f = (C_Container and C_Container.GetContainerNumSlots) or rawget(_G, "GetContainerNumSlots")
    if not f then return 0 end
    local ok, n = pcall(f, bag)
    return ok and tonumber(n) or 0
end
local function BagItem(bag, slot)
    local f = (C_Container and C_Container.GetContainerItemID) or rawget(_G, "GetContainerItemID")
    if not f then return nil end
    local ok, id = pcall(f, bag, slot)
    return ok and tonumber(id) or nil
end
local petItem = {} -- itemID -> true/false, so each item is only looked up once
local function IsPetItem(id)
    local known = petItem[id]
    if known ~= nil then return known end
    if not GetItemInfoInstant then return false end
    local ok, _, _, _, _, _, classID, subclassID = pcall(GetItemInfoInstant, id)
    if not ok or classID == nil then return false end -- not cached yet: ask again later
    known = classID == PET_CLASS and subclassID == PET_SUBCLASS
    petItem[id] = known
    return known
end
local function ScanPets(first, last, into, extra)
    for bag = first, last do
        for slot = 1, BagSlots(bag) do
            local id = BagItem(bag, slot)
            if id and IsPetItem(id) then into[id] = true end
        end
    end
    if extra then
        for slot = 1, BagSlots(extra) do
            local id = BagItem(extra, slot)
            if id and IsPetItem(id) then into[id] = true end
        end
    end
    return into
end
local function NumBags() return tonumber(rawget(_G, "NUM_BAG_SLOTS")) or 4 end

-- The bank can only be read while it's open: what was there is remembered per character.
function OA.ScanBankPets()
    local bags = NumBags()
    local banks = tonumber(rawget(_G, "NUM_BANKBAGSLOTS")) or 6
    local found = ScanPets(bags + 1, bags + banks, {}, tonumber(rawget(_G, "BANK_CONTAINER")) or -1)
    OA.CharData().bankPets = found
end

-- Different kinds of pet items in bags (and in the bank when it was last open).
local function PetItems()
    local all = ScanPets(0, NumBags(), {})
    local inBags = 0
    for _ in pairs(all) do inBags = inBags + 1 end
    local bank = OA.CharData().bankPets
    if type(bank) == "table" then
        for id in pairs(bank) do all[id] = true end
    end
    local n = 0
    for _ in pairs(all) do n = n + 1 end
    return { n, inBags }
end

local function JournalPets()
    local j = rawget(_G, "C_PetJournal")
    if type(j) ~= "table" or not j.GetNumPets then return 0 end
    local ok, _, owned = pcall(j.GetNumPets)
    return ok and tonumber(owned) or 0
end

-- Every way the client might know about pets: whichever counts the most.
function OA.PetSources()
    local pi = Memo("pi", PetItems)
    local items, inBags = pi[1], pi[2]
    return {
        stat = OA.Stat(STAT_PETS),
        companions = Memo("cp", Companions, "CRITTER"),
        journal = Memo("pj", JournalPets),
        items = items, inBags = inBags,
    }
end
function OA.PetCount()
    local s = OA.PetSources()
    return math.max(s.stat, s.companions, s.journal, s.items)
end

-------------------------------------------------------------------------------
-- Gold that came in and went out, over the character's life. The game's "Total gold
-- acquired" statistic covers everything before the addon; on top of that every change in
-- my money is added up as it happens (in: loot, quests, sales, mail; out: everything else),
-- except gold moved to or from a guild or account bank.
-------------------------------------------------------------------------------
local STAT_GOLD_ACQUIRED = 328

-- Gold put in or taken out of a bank isn't spent or earned, only moved. Two ways to tell:
--   any change while the guild bank is open (and a moment after: the change can arrive late)
--   a deposit or withdrawal call for exactly that amount, a moment ago (the account bank,
--   which shares its window with the normal bank, where bank slots are really bought)
-- c.banked is the net amount moved in (below 0: more was taken out).
local GUILD_BANKER = 10 -- Enum.PlayerInteractionType.GuildBanker
local TRANSFER_WAIT, BANK_GRACE = 10, 2
local guildBankOpen, guildBankShut = false, -1000
local transfers = {} -- { amount (+ taken out, - put in), when }

function OA.SetGuildBankOpen(open)
    if guildBankOpen and not open then guildBankShut = GetTime() end
    guildBankOpen = open
end

function OA.NoteTransfer(amount)
    amount = tonumber(amount)
    if amount and amount ~= 0 then transfers[#transfers + 1] = { amount, GetTime() } end
end

local function IsTransfer(d)
    local now, found = GetTime(), false
    for i = #transfers, 1, -1 do
        if now - transfers[i][2] > TRANSFER_WAIT then
            table.remove(transfers, i)
        elseif not found and transfers[i][1] == d then
            table.remove(transfers, i)
            found = true
        end
    end
    return found or guildBankOpen or now - guildBankShut <= BANK_GRACE
end

local function HookBanks()
    local function Hook(tbl, name, fn)
        if type(tbl) == "table" and type(rawget(tbl, name)) == "function" then
            pcall(hooksecurefunc, tbl, name, fn)
        end
    end
    Hook(_G, "DepositGuildBankMoney", function(n) OA.NoteTransfer(-(tonumber(n) or 0)) end)
    Hook(_G, "WithdrawGuildBankMoney", function(n) OA.NoteTransfer(n) end)
    local bank = rawget(_G, "C_Bank")
    Hook(bank, "DepositMoney", function(_, n) OA.NoteTransfer(-(tonumber(n) or 0)) end)
    Hook(bank, "WithdrawMoney", function(_, n) OA.NoteTransfer(n) end)
end

function OA.TrackMoney()
    if not OA.Me() then return end
    local c = OA.CharData()
    local now = GetMoney()
    if c.goldIn == nil then
        -- First time: I've had at least as much as I've ever held.
        c.goldIn = math.max(now, OA.MoneyStat(STAT_MOST_GOLD) * 10000)
        c.goldOut = 0
    elseif c.lastMoney then
        local d = now - c.lastMoney
        if d == 0 then -- nothing moved
        elseif IsTransfer(d) then c.banked = (c.banked or 0) - d
        elseif d > 0 then c.goldIn = c.goldIn + d
        else c.goldOut = (c.goldOut or 0) - d end
    end
    c.lastMoney = now
end

function OA.GoldAcquired()
    return math.max(floor((OA.CharData().goldIn or 0) / 10000), OA.MoneyStat(STAT_GOLD_ACQUIRED))
end

-- Without a record of every purchase, what came in but isn't in my bags any more (or moved to
-- a bank, as far as the addon saw) is what I spent.
function OA.GoldSpent()
    local fromStat = OA.MoneyStat(STAT_GOLD_ACQUIRED)
    fromStat = fromStat > 0 and math.max(0, fromStat - floor((GetMoney() + (OA.CharData().banked or 0)) / 10000)) or 0
    return math.max(floor((OA.CharData().goldOut or 0) / 10000), fromStat)
end

-------------------------------------------------------------------------------
-- PvP and reputation
-------------------------------------------------------------------------------
local function ReadHK()
    local n = 0
    if GetPVPLifetimeStats then
        local ok, hk = pcall(GetPVPLifetimeStats)
        n = ok and tonumber(hk) or 0
    end
    return math.max(n, ReadStat(588)) -- 588: the "Honorable kills" statistic
end
function OA.HonorableKills() return Memo("hk", ReadHK) end

-- Every classic faction (so collapsed headers in the reputation panel don't hide any),
-- plus whatever else the panel lists (Forever's own factions).
local FACTIONS = {
    72, 47, 69, 54, 730, 890, 509, 76, 81, 68, 530, 729, 889, 510, 21, 369, 470, 577, 87, 92, 93,
    349, 529, 576, 609, 59, 749, 270, 910, 589, 70, 471, 909,
}
local function ReadReps()
    local by = {}
    local function Put(id, standing)
        id, standing = tonumber(id), tonumber(standing)
        if id and standing then by[id] = math.max(by[id] or 0, standing) end
    end
    if GetNumFactions and GetFactionInfo then
        for i = 1, GetNumFactions() do
            local _, _, standing, _, _, _, _, _, isHeader, _, hasRep, _, _, factionID = GetFactionInfo(i)
            if not isHeader or hasRep then Put(factionID, standing) end
        end
    end
    for _, id in ipairs(FACTIONS) do
        if GetFactionInfoByID then
            local ok, _, _, standing = pcall(GetFactionInfoByID, id)
            if ok then Put(id, standing) end
        elseif C_Reputation and C_Reputation.GetFactionDataByID then
            local ok, d = pcall(C_Reputation.GetFactionDataByID, id)
            if ok and type(d) == "table" then Put(id, d.reaction) end
        end
    end
    return by
end
function OA.Reputations() return Memo("rep", ReadReps) end

local function RepCount(standing)
    local n = 0
    for _, s in pairs(OA.Reputations()) do
        if s >= standing then n = n + 1 end
    end
    return n
end

local function RepAll(def)
    local list = def.factions[UnitFactionGroup("player") or ""] or def.factions
    if not list[1] then return nil end
    local reps, n = OA.Reputations(), 0
    for _, id in ipairs(list) do
        if (reps[id] or 0) >= def.standing then n = n + 1 end
    end
    return n, #list
end

local GuildDays -- days logged in with this guild (defined with TouchDay, below)

-------------------------------------------------------------------------------
-- Progress: my current value and the goal for an achievement (nil if it isn't counted,
-- like boss kills without a statistic or saying something in chat).
-------------------------------------------------------------------------------
local progress = {
    level      = function(def) return UnitLevel("player"), def.target end,
    goldin     = function(def) return OA.GoldAcquired(), def.target end,
    goldout    = function(def) return OA.GoldSpent(), def.target end,
    hk         = function(def) return OA.HonorableKills(), def.target end,
    repcount   = function(def) return RepCount(def.standing), def.target end,
    repall     = RepAll,
    days       = function(def)
        local d = GuildDays()
        return d and d.n or 0, def.target
    end,
    bosscount  = function(def) return OA.Stat(OA.BOSS_STATS), def.target end,
    boss       = function(def)
        if def.stat then return math.min(OA.Stat(def.stat), 1), 1 end
    end,
    skill      = function(def) return Skill(def), def.target end,
    stat       = function(def) return OA.Stat(def.stat), def.target end,
    mounts     = function(def) return OA.MountCount(), def.target end,
    pets       = function(def) return OA.PetCount(), def.target end,
    recruits   = function(def) return OA.RecruitCount and OA.RecruitCount(OA.Me()) or 0, def.target end,
    legacy     = function(def) if OA.LegacyProgress then return OA.LegacyProgress(def) end end,

    -- Reach level <target> having died at most <maxDeaths> times (the game's deaths
    -- statistic). Once that's no longer possible it stops showing progress.
    survival   = function(def)
        if not GetStatistic then return nil end
        if OA.Stat(STAT_DEATHS) > def.maxDeaths then return nil end
        return UnitLevel("player"), def.target
    end,
    -- Finished any of <quests> (a list, or { Alliance = {...}, Horde = {...} }).
    quest      = function(def)
        local list = def.quests[UnitFactionGroup("player") or ""] or def.quests
        for _, id in ipairs(list) do
            if OA.QuestDone(id) then return 1, 1 end
        end
        return 0, 1
    end,
    -- Earned every one of the achievements in <ids> (only the ones that exist count).
    meta       = function(def)
        local gd = OA.GuildData()
        local mine = gd and gd.members[OA.Me()] or {}
        local n, total = 0, 0
        for _, id in ipairs(def.ids) do
            if OA.byId[id] then
                total = total + 1
                if OA.IsEarnedRec(mine[id]) then n = n + 1 end
            end
        end
        if total == 0 then return nil end
        return n, total
    end,
    -- Something this character has done <target> times since installing (OA.SPELL_COUNTERS).
    counter    = function(def)
        local c = OA.CharData().counters
        return c and c[def.counter] or 0, def.target
    end,
}

-- Whether this character has finished a quest (the game keeps this for every quest ever done).
function OA.QuestDone(id)
    local f = (C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted) or rawget(_G, "IsQuestFlaggedCompleted")
    if not f then return false end
    local ok, done = pcall(f, id)
    return ok and done == true
end

-- Count a spell this character cast (Snowball, ...), for "counter" achievements.
function OA.CountSpell(spellID)
    local key = OA.SPELL_COUNTERS and OA.SPELL_COUNTERS[spellID]
    if not key or not OA.Me() then return end
    local c = OA.CharData()
    c.counters = c.counters or {}
    c.counters[key] = (c.counters[key] or 0) + 1
    if OA.QueueCheck then OA.QueueCheck(OA.CHECK.counter) end
end

OA.PROGRESS = progress -- other files add kinds (Zones.lua)

function OA.Progress(def)
    local fn = progress[def.kind]
    if fn then return fn(def) end
end

-- Days logged in, per guild (c.days[guildKey] = { n, last }): joining another guild starts
-- again. The count from before this was per guild (c.dayCount) goes to the first guild seen.
function GuildDays()
    local c = OA.CharData()
    local key = OA.GuildKey()
    if not key or c == nil then return nil end
    c.days = c.days or {}
    local d = c.days[key]
    if not d then
        if c.dayCount then
            d = { n = c.dayCount, last = c.lastDay }
            c.dayCount, c.lastDay = nil, nil
        else
            d = { n = 0 }
        end
        c.days[key] = d
    end
    return d
end
OA.GuildDays = GuildDays

local function TouchDay()
    local d = GuildDays()
    if not d then return end
    local today = date("%Y-%m-%d")
    if d.last ~= today then
        d.last = today
        d.n = (d.n or 0) + 1
    end
end

-- Checks every achievement I haven't earned yet (earned ones cost nothing).
-- Only something I've seen unfinished this session counts as earned just now (announced,
-- toasted, in the feed). Anything already finished the first time its data is readable,
-- like zone quests once Questie's list has loaded, Legacy challenges, or reputations after a
-- loading screen, is progress from before: it unlocks quietly, the same as at login.
-- only: a set of kinds to look at (meta always), or nil for every kind.
local seenOpen = {}
function OA.CheckAll(silent, only)
    local gd = OA.GuildData()
    if not gd or not OA.Me() or DataMoved() then return end
    TouchDay()
    local mine = gd.members[OA.Me()] or {}
    local caughtUp = 0
    -- Meta achievements (made of other achievements) go last, so they see this pass's
    -- unlocks; one completed by a catch-up unlock is a catch-up too.
    local function LastPartQuiet(def)
        local newest
        for _, id in ipairs(def.ids) do
            local r = mine[id]
            if r and r.t and (not newest or r.t >= newest.t) then newest = r end
        end
        return newest and (newest.old or newest.dated)
    end
    for pass = 1, 2 do
        for _, def in ipairs(OA.ACHIEVEMENTS) do
            if (def.kind == "meta") == (pass == 2) and not mine[def.id]
                and (not only or pass == 2 or only[def.kind]) then
                local cur, goal = OA.Progress(def)
                if cur and goal then
                    if cur >= goal then
                        local quiet = silent or not seenOpen[def.id]
                            or (def.kind == "meta" and LastPartQuiet(def)) or false
                        OA.Award(def.id, quiet)
                        if quiet and not silent then caughtUp = caughtUp + 1 end
                        mine = gd.members[OA.Me()] or mine
                    else
                        seenOpen[def.id] = true
                    end
                end
            end
        end
    end
    if caughtUp > 0 then
        OA.Print(("%d achievement%s unlocked from your past progress. Type /oa to see them."):format(
            caughtUp, caughtUp == 1 and "" or "s"))
    end
    OA.checkVersion = (OA.checkVersion or 0) + 1 -- progress may have moved (Guild.lua's caches)
    if OA.RefreshTracker then OA.RefreshTracker() end
end

-- "chat" achievements: my own guild chat line, compared whole (case, outer spaces and
-- trailing punctuation ignored), so a phrase inside a longer message doesn't count.
function OA.CheckChat(msg)
    if type(msg) ~= "string" then return end
    local text = msg:lower():gsub("^%s+", ""):gsub("[%s%p]+$", "")
    for _, def in ipairs(OA.ACHIEVEMENTS) do
        if def.kind == "chat" and def.phrase and text == def.phrase:lower() then OA.Award(def.id) end
    end
end

local function GuildiesInGroup()
    local n = 1 -- me
    if IsInRaid() then
        for i = 1, GetNumGroupMembers() do
            local u = "raid" .. i
            if UnitExists(u) and not UnitIsUnit(u, "player") and UnitIsInMyGuild(u) then n = n + 1 end
        end
    elseif IsInGroup() then
        for i = 1, GetNumSubgroupMembers() do
            if UnitIsInMyGuild("party" .. i) then n = n + 1 end
        end
    end
    return n
end

local function OnEncounterEnd(encounterID, encounterName, _, _, success)
    if success ~= 1 or not started or DataMoved() then return end
    local guildies = GuildiesInGroup()
    for _, def in ipairs(OA.ACHIEVEMENTS) do
        if def.kind == "boss" and (def.boss == encounterName or def.encounterID == encounterID) then
            OA.Award(def.id)
        elseif def.kind == "guildgroup" and guildies >= def.target then
            OA.Award(def.id)
        end
    end
    -- The game updates its kill statistics a moment after the kill.
    OA.QueueCheck(OA.CHECK.kill)
end

-------------------------------------------------------------------------------
-- Startup & events
-------------------------------------------------------------------------------
local guildCheck = 0 -- PLAYER_GUILD_UPDATE counter
-- Runs in a guild and out of one: with no guild, everything that isn't about a guild is
-- still earned (into the "no guild" data), just not shared with anyone.
local function Start(tries)
    if started then return end
    if not OA.GuildData() or not OA.Me() then
        tries = (tries or 0) + 1
        if tries < 10 then C_Timer.After(3, function() Start(tries) end) end
        return
    end
    started = true
    startedFor = OA.DataKey()
    local inGuild = OA.GuildKey() ~= nil
    OA.NoteCharacter()
    CleanRecords()
    if OA.InitUnitTooltip then pcall(OA.InitUnitTooltip) end
    MigrateNames()
    if inGuild then OA.RequestRoster() end
    local gd = OA.GuildData()
    wasEmpty = not (gd.members[OA.Me()] and next(gd.members[OA.Me()]))
    local _, before = OA.MemberStats(OA.Me())
    if inGuild then OA.CarrySolo() end
    OA.TrackMoney()
    OA.CheckAll(true) -- catch up quietly on things done before installing
    OA.RebaseDates()
    local _, after = OA.MemberStats(OA.Me())
    if after > before then
        OA.Print(("You unlocked %d achievements from your past adventures! Type /oa to see them."):format(after - before))
    end
    if inGuild then OA.Sync() end
    if OA.InitLegacy then C_Timer.After(5, function() OA.InitLegacy() end) end
    if OA.db.settings.feedShown and OA.SetFeedShown then OA.SetFeedShown(true) end
    OA.FireUpdate()
end

-- Most events just mean "something may have changed": one check a couple of seconds after
-- the first of them, however many fire (looting fires PLAYER_MONEY over and over, and the
-- game's achievement criteria update on nearly every kill), and never more often than every
-- MIN_GAP seconds, so grinding doesn't run a full check every two seconds.
-- The busiest events say which kinds of achievement they can move (OA.CHECK), so a fight
-- re-reads the statistics but not the bags, reputations or zones. Anything else checks all.
-- While fighting, the check waits until the fight is over.
local function Kinds(...)
    local t = {}
    for i = 1, select("#", ...) do t[select(i, ...)] = true end
    return t
end
OA.CHECK = {
    gold    = Kinds("goldin", "goldout"),
    rep     = Kinds("repcount", "repall"),
    -- the game's achievement criteria: kill statistics and Legacy challenges
    criteria = Kinds("stat", "boss", "bosscount", "survival", "mounts", "hk", "legacy"),
    skill   = Kinds("skill", "legacy"),
    pvp     = Kinds("hk", "stat"),
    pets    = Kinds("pets"),
    counter = Kinds("counter"),
    recruits = Kinds("recruits"),
    zones   = Kinds("zonecount", "zonequests", "zoneexplore", "explorecount", "lore", "explorer", "quest"),
    kill    = Kinds("stat", "boss", "bosscount", "legacy", "guildgroup"),
}
local EVENT_KINDS = {
    PLAYER_MONEY = OA.CHECK.gold,
    UPDATE_FACTION = OA.CHECK.rep,
    CHAT_MSG_SKILL = OA.CHECK.skill, SKILL_LINES_CHANGED = OA.CHECK.skill, TRADE_SKILL_SHOW = OA.CHECK.skill,
    PLAYER_PVP_KILLS_CHANGED = OA.CHECK.pvp,
}

local checkPending, lastCheck = false, -1000
local dirty, dirtyAll = {}, false
local MIN_GAP = 8
local function InCombat()
    return (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player"))
end
local function RunQueued()
    if InCombat() or DataMoved() then
        C_Timer.After(3, RunQueued) -- ask again in a moment (cheap); no checks mid-fight
        return
    end
    checkPending = false
    lastCheck = GetTime()
    local only = not dirtyAll and dirty or nil
    dirty, dirtyAll = {}, false
    OA.CheckAll(nil, only)
end
-- kinds: a set from OA.CHECK, or nil for "anything may have changed".
local function QueueCheck(kinds)
    if not started then return end
    if type(kinds) == "table" then
        for k in pairs(kinds) do dirty[k] = true end
    else
        dirtyAll = true
    end
    if checkPending then return end
    checkPending = true
    C_Timer.After(math.max(2, lastCheck + MIN_GAP - GetTime()), RunQueued)
end
OA.QueueCheck = QueueCheck

-- Pet items: the bank is readable only while open. lastPets only ever goes up: a check is
-- only worth running when a new kind of pet appears (looting fires bag events constantly).
local bankOpen, lastPets, petScanPending = false, 0, false
local function PetScan()
    petScanPending = false
    if not started then return end
    if OA.IsEarnedRec(OA.GetRecord(OA.Me(), "pet100")) then return end -- nothing left to count
    local firstBank = false
    if bankOpen then
        firstBank = OA.CharData().bankPets == nil
        OA.ScanBankPets()
    end
    memo.pi = nil -- the bags just changed: count again
    local n = OA.PetCount()
    if firstBank then
        -- Pets kept in the bank since before the addon knew about them: unlock quietly,
        -- like everything else from before installing.
        lastPets = math.max(lastPets, n)
        OA.CheckAll(true)
    elseif n > lastPets then
        lastPets = n
        QueueCheck(OA.CHECK.pets)
    end
end

local ev = CreateFrame("Frame")
for _, e in ipairs({
    "ADDON_LOADED", "PLAYER_LOGIN", "PLAYER_GUILD_UPDATE", "GUILD_ROSTER_UPDATE", "CHAT_MSG_ADDON",
    "CHAT_MSG_GUILD", "ENCOUNTER_END",
    -- things that can complete an achievement:
    "PLAYER_LEVEL_UP", "PLAYER_MONEY", "SKILL_LINES_CHANGED", "CHAT_MSG_SKILL", "TRADE_SKILL_SHOW",
    "NEW_MOUNT_ADDED", "NEW_PET_ADDED", "COMPANION_LEARNED", "QUEST_TURNED_IN", "PLAYER_DEAD",
    "TAXIMAP_CLOSED", "PLAYER_ENTERING_WORLD", "PLAYER_PVP_KILLS_CHANGED", "UPDATE_FACTION",
    "DUEL_FINISHED", "UPDATE_BATTLEFIELD_STATUS",
    "UNIT_SPELLCAST_SUCCEEDED", -- counted spells (Snowball...)
    "ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN", -- the game refusing something of ours
    "BAG_UPDATE_DELAYED", "BANKFRAME_OPENED", "BANKFRAME_CLOSED", "PLAYERBANKSLOTS_CHANGED", -- pet items
    "GUILDBANKFRAME_OPENED", "GUILDBANKFRAME_CLOSED", -- gold moved, not spent
    "PLAYER_INTERACTION_MANAGER_FRAME_SHOW", "PLAYER_INTERACTION_MANAGER_FRAME_HIDE",
}) do
    pcall(ev.RegisterEvent, ev, e) -- not every client has every event
end
ev:SetScript("OnEvent", function(_, event, ...)
    if event == "ADDON_LOADED" then
        if ... == ADDON then
            InitDB()
            C_ChatInfo.RegisterAddonMessagePrefix(OA.PREFIX)
        end
    elseif event == "PLAYER_LOGIN" then
        HookBanks()
        C_Timer.After(5, function()
            Start()
            if not started then OA.NoteCharacter() end -- still loading: for the Characters page
        end)
    elseif event == "PLAYER_GUILD_UPDATE" then
        -- The game can say "not in a guild" for a moment (loading screens, guild changes), so
        -- only act once it has said the same thing for a few seconds.
        guildCheck = guildCheck + 1
        local mine = guildCheck
        C_Timer.After(IsInGuild() and 3 or 5, function()
            if mine ~= guildCheck then return end
            local key = OA.DataKey()
            if started and key == startedFor then return end -- nothing really changed
            if started then
                -- Joined, left or moved to another guild: forget the old guild's roster, and
                -- start again on the new data.
                started, startedFor = false, nil
                wipe(roster)
                OA.rosterLoaded = false
                OA.rosterVersion = OA.rosterVersion + 1
                OA.FireUpdate()
            end
            Start()
        end)
    elseif event == "ADDON_ACTION_BLOCKED" or event == "ADDON_ACTION_FORBIDDEN" then
        -- Not a Lua error (pcall can't catch it): the game refused a call of ours. Said in
        -- chat, so a bug report can say which one.
        local who, what = ...
        if who == ADDON then
            OA.Print(("|cffff6060The game blocked %s (%s).|r Please tell the addon's author."):format(
                tostring(what), event == "ADDON_ACTION_FORBIDDEN" and "forbidden" or "blocked"))
        end
    elseif event == "GUILD_ROSTER_UPDATE" then
        QueueRoster()
    elseif event == "CHAT_MSG_ADDON" then
        if started then OnAddonMessage(...) end
    elseif event == "ENCOUNTER_END" then
        OnEncounterEnd(...)
    elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
        local unit, _, spellID = ...
        if started and unit == "player" and OA.SPELL_COUNTERS and OA.SPELL_COUNTERS[spellID] then
            OA.CountSpell(spellID)
        end
    elseif event == "BAG_UPDATE_DELAYED" or event == "BANKFRAME_OPENED" or event == "PLAYERBANKSLOTS_CHANGED" then
        if event == "BANKFRAME_OPENED" then bankOpen = true end
        -- Sorting the bank fires one event per slot: count once, a moment after the last.
        if started and not petScanPending then
            petScanPending = true
            C_Timer.After(0.3, PetScan)
        end
    elseif event == "GUILDBANKFRAME_OPENED" or event == "GUILDBANKFRAME_CLOSED" then
        OA.SetGuildBankOpen(event == "GUILDBANKFRAME_OPENED")
    elseif event == "PLAYER_INTERACTION_MANAGER_FRAME_SHOW" or event == "PLAYER_INTERACTION_MANAGER_FRAME_HIDE" then
        if ... == GUILD_BANKER then OA.SetGuildBankOpen(event == "PLAYER_INTERACTION_MANAGER_FRAME_SHOW") end
    elseif event == "BANKFRAME_CLOSED" then
        if started and bankOpen then PetScan() end -- the bank can't be read once it's shut
        bankOpen = false
    elseif event == "CHAT_MSG_GUILD" then
        if not started or DataMoved() then return end
        -- My own line? Compare GUIDs (the 12th argument); names can be spelled differently.
        local msg, sender = ...
        local guid = select(12, ...)
        local mine
        if type(guid) == "string" and guid ~= "" then
            mine = guid == UnitGUID("player")
        else
            mine = OA.NameKey(sender) == OA.Me()
        end
        if mine then OA.CheckChat(msg) end
    else
        if event == "PLAYER_ENTERING_WORLD" then OA.SetGuildBankOpen(false) end -- in case its closing was missed
        if event == "PLAYER_MONEY" and started then OA.TrackMoney() end
        if event == "PLAYER_LEVEL_UP" and started then OA.NoteCharacter((...)) end
        QueueCheck(EVENT_KINDS[event])
    end
end)

-------------------------------------------------------------------------------
-- Slash commands
-------------------------------------------------------------------------------
-------------------------------------------------------------------------------
-- /oa verify: checks every game id the addon relies on against the names it expects, in
-- the game itself, and says what the game gives to tell an account's characters apart.
-------------------------------------------------------------------------------
function OA.QuestName(id)
    local loader = rawget(_G, "QuestieLoader")
    if type(loader) == "table" and loader.ImportModule then
        local ok, db = pcall(loader.ImportModule, loader, "QuestieDB")
        if ok and type(db) == "table" and db.QueryQuestSingle then
            local ok2, n = pcall(db.QueryQuestSingle, id, "name")
            if ok2 and type(n) == "string" and n ~= "" then return n end
        end
    end
    if C_QuestLog and C_QuestLog.GetTitleForQuestID then
        local ok, n = pcall(C_QuestLog.GetTitleForQuestID, id)
        if ok and type(n) == "string" and n ~= "" then return n end
    end
end

local EXPECT = {
    quests = {
        [6502] = "Drakefire Amulet", [6602] = "Blood of the Black Dragon Champion",
        [7848] = "Attunement to the Core", [7761] = "Blackhand's Command", [4743] = "Seal of Ascension",
        [9121] = "The Dread Citadel - Naxxramas", [9122] = "The Dread Citadel - Naxxramas",
        [9123] = "The Dread Citadel - Naxxramas",
        [7022] = "Greatfather Winter is Here!", [7023] = "Greatfather Winter is Here!",
        [7021] = "Great-father Winter is Here!", [7024] = "Great-father Winter is Here!",
        [6961] = "Great-father Winter is Here!",
        [7025] = "Treats for Greatfather Winter", [6962] = "Treats for Great-father Winter",
        [8762] = "Metzen the Reindeer", [8746] = "Metzen the Reindeer",
        [7043] = "You're a Mean One...", [6983] = "You're a Mean One...",
    },
    spells = { [21343] = "Snowball" },
    stats = { [319] = "Duels won", [328] = "Total gold acquired", [334] = "Most gold ever owned",
              [338] = "Vanity pets owned", [339] = "Mounts owned", [588] = "Total Honorable Kills" },
    factions = { [72] = "Stormwind", [47] = "Ironforge", [69] = "Darnassus", [54] = "Gnomeregan Exiles",
        [76] = "Orgrimmar", [81] = "Thunder Bluff", [68] = "Undercity", [530] = "Darkspear Trolls",
        [529] = "Argent Dawn", [576] = "Timbermaw Hold", [609] = "Cenarion Circle", [59] = "Thorium Brotherhood",
        [749] = "Hydraxian Waterlords", [270] = "Zandalar Tribe", [910] = "Brood of Nozdormu", [21] = "Booty Bay",
        [369] = "Gadgetzan", [470] = "Ratchet", [577] = "Everlook", [87] = "Bloodsail Buccaneers" },
}

local function Plain(s) return (tostring(s or ""):lower():gsub("[^%w]", "")) end

local function SpellName(id)
    if C_Spell and C_Spell.GetSpellName then
        local ok, n = pcall(C_Spell.GetSpellName, id)
        if ok and n then return n end
    end
    if GetSpellInfo then
        local ok, n = pcall(GetSpellInfo, id)
        if ok then return n end
    end
end

local function FactionName(id)
    if GetFactionInfoByID then
        local ok, n = pcall(GetFactionInfoByID, id)
        if ok and n then return n end
    end
    if C_Reputation and C_Reputation.GetFactionDataByID then
        local ok, d = pcall(C_Reputation.GetFactionDataByID, id)
        if ok and type(d) == "table" then return d.name end
    end
end

local function StatName(id)
    if not GetAchievementInfo then return nil end
    local ok, _, n = pcall(GetAchievementInfo, id)
    return ok and n or nil
end

function OA.Verify()
    local bad, okN, total = {}, 0, 0
    local function Check(kind, id, got, want)
        total = total + 1
        if got and (not want or Plain(got):find(Plain(want), 1, true) or Plain(want):find(Plain(got), 1, true)) then
            okN = okN + 1
        else
            bad[#bad + 1] = ("%s %d: game says \"%s\"%s"):format(kind, id, tostring(got or "nothing"),
                want and (", expected \"" .. want .. "\"") or "")
        end
    end
    for id, want in pairs(EXPECT.quests) do Check("quest", id, OA.QuestName(id), want) end
    for id, want in pairs(EXPECT.spells) do Check("spell", id, SpellName(id), want) end
    for id, want in pairs(EXPECT.stats) do Check("statistic", id, StatName(id), want) end
    for id, want in pairs(EXPECT.factions) do Check("faction", id, FactionName(id), want) end
    for _, sid in ipairs(OA.BOSS_STATS or {}) do Check("boss statistic", sid, StatName(sid)) end
    local maps = {}
    for _, z in ipairs(OA.QUEST_ZONES or {}) do
        local info = C_Map and C_Map.GetMapInfo and select(2, pcall(C_Map.GetMapInfo, z[2]))
        local name = type(info) == "table" and info.name or nil
        Check("map", z[2], name, z[3])
        if z[1] == "new" then maps[#maps + 1] = z[2] .. " = " .. tostring(name) end
    end
    OA.Print(("verify: %d of %d game ids look right."):format(okN, total))
    for _, line in ipairs(bad) do print("  |cffff6060" .. line .. "|r") end
    print("  New zones: " .. table.concat(maps, ", "))
    if OA.LegacyWhoInfo then
        local w = OA.LegacyWhoInfo()
        if w.steps > 0 then -- only when some Legacy group is made per step (none since 0.1.4)
            print(("  Legacy steps checked by this character's boss kills: %d of %d (statistics with a boss: %d)."):format(
                w.mapped, w.steps, w.statsWithCreature))
        end
        print("  Who finished a Legacy challenge: " .. (w.sample or "no completed challenge to look at"))
    else
        print("  Legacy challenges not loaded yet: try again in a minute.")
    end
    local p = OA.PetSources()
    print(("  Pets: statistic %d, companions %d, journal %d, pet items %d (%d in bags%s)."):format(
        p.stat, p.companions, p.journal, p.items, p.inBags,
        OA.CharData().bankPets == nil and "; open the bank once to add the bank's" or ", the rest in the bank"))
    print("  Please send this to the addon's author (screenshot or copy).")
end

local function Help()
    OA.Print("commands:")
    print("  /oa - open or close the achievement window")
    print("  /oa feed - show or hide the guild achievement chat window")
    print("  /oa recruit - open the recruitment page")
    print("  /oa recruit <name>[, recruiter] - log a recruit (yours, or anyone's if you're an officer)")
    print("  /oa unrecruit <name> - (officers) remove a recruit from the log")
    print("  /oa list - show every achievement and its id")
    print("  /oa debug - show what the addon reads for you (skills, collections, Legacy challenges)")
    print("  /oa verify - check the game ids the addon uses (for bug reports)")
    print("  /oa share - share your latest achievements in guild chat")
    print("  /oa announce - turn the offer to share new achievements on/off")
    print("  /oa testunlock [clean] - pretend to unlock an achievement (pop-up and Share button; nothing is recorded; clean: no TEST label on the pop-up)")
    print("  /oa testshare [later] - post a test line to guild chat (later: from a timer, like an unlock)")
    print("  /oa toast - turn the pop-up on/off")
    print("  /oa minimap - hide/show the minimap button")
    print("  /oa sync - ask online guild members for their achievements")
    print("  /oa report [guild|party|raid|say|officer] - post your points and latest achievement")
    print("  /oa options - open the options")
    print("  /oa version - your version, and how many guildmates have the addon")
end

-- One line about my progress, for /oa report.
function OA.ReportLine()
    local me = OA.Me()
    local pts, n = OA.MemberStats(me)
    local title = OA.TitleFor and OA.TitleFor(pts) or nil
    local line = ("OpenAchievement: %s%d points, %d/%d achievements."):format(
        title and (title .. " - ") or "", pts, n, #OA.ACHIEVEMENTS)
    local recent = OA.RecentFor(me, 1)[1]
    local def = recent and OA.byId[recent.id]
    if def then line = line .. " Latest: " .. def.name .. "." end
    return line:sub(1, 250)
end

local REPORT_CHANNELS = { guild = "GUILD", party = "PARTY", raid = "RAID", say = "SAY", officer = "OFFICER", instance = "INSTANCE_CHAT" }

SLASH_OPENACHIEVEMENT1 = "/oa"
SLASH_OPENACHIEVEMENT2 = "/openachievement"
SlashCmdList.OPENACHIEVEMENT = function(input)
    local cmd, rest = (input or ""):match("^%s*(%S*)%s*(.-)%s*$")
    cmd = cmd:lower()
    if cmd == "" then
        OA.ToggleUI()
    elseif cmd == "feed" then
        OA.ToggleFeed()
    elseif cmd == "recruit" then
        if rest == "" then
            OA.OpenTo("recruit")
        else
            OA.LogRecruitFromText(rest)
        end
    elseif cmd == "unrecruit" then
        OA.RemoveRecruit(rest)
    elseif cmd == "debug" then
        OA.Print(("Level %d, gold %d (most ever %d). Cooking %d, Fishing %d, First Aid %d."):format(
            UnitLevel("player"), floor(GetMoney() / 10000), OA.MoneyStat(STAT_MOST_GOLD),
            Skill({ skillLine = 185, skillName = "Cooking" }),
            Skill({ skillLine = 356, skillName = "Fishing" }),
            Skill({ skillLine = 129, skillName = "First Aid" })))
        OA.Print(("Mounts %d, pets %d, bosses killed %d."):format(OA.MountCount(), OA.PetCount(), OA.Stat(OA.BOSS_STATS)))
        local rep = { 0, 0, 0 }
        for _, s in pairs(OA.Reputations()) do
            if s >= 6 then rep[1] = rep[1] + 1 end
            if s >= 7 then rep[2] = rep[2] + 1 end
            if s >= 8 then rep[3] = rep[3] + 1 end
        end
        OA.Print(("Gold acquired %d (statistic %d), spent %d. Honorable kills %d. Factions honored %d, revered %d, exalted %d."):format(
            OA.GoldAcquired(), OA.MoneyStat(STAT_GOLD_ACQUIRED), OA.GoldSpent(), OA.HonorableKills(), rep[1], rep[2], rep[3]))
        if OA.ZoneProgress then
            local map = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
            local q = map and OA.ZoneProgress(map, "quests")
            local a = map and OA.ZoneProgress(map, "areas")
            OA.Print(("This zone (%s): quests %s, explored %s."):format(tostring(map),
                q and (q.done .. "/" .. q.total) or "?", a and (a.done .. "/" .. a.total) or "?"))
        end
        OA.Print("Guild data: " .. tostring(OA.DataKey()))
        if OA.LegacyDebug then OA.LegacyDebug() end
    elseif cmd == "quests" then
        -- The attunement and holiday quest ids, with their names, to check they're right.
        local names = {}
        for _, id in ipairs(OA.CHECK_QUESTS or {}) do
            names[#names + 1] = ("%d %s%s"):format(id, OA.QuestName(id) or "?", OA.QuestDone(id) and " (done)" or "")
        end
        OA.Print("Quest ids: " .. table.concat(names, ", "))
    elseif cmd == "verify" then
        OA.Verify()
    elseif cmd == "list" then
        OA.Print("achievements (id - name, points):")
        for _, def in ipairs(OA.ACHIEVEMENTS) do
            if not def.secret then
                print(("  %s%s|r - %s, %d"):format(OA.COLOR, def.id, def.name, def.points))
            end
        end
    elseif cmd == "announce" then
        OA.db.settings.announce = not OA.db.settings.announce
        OA.Print("Offer to share new achievements in guild chat: " .. (OA.db.settings.announce and "on." or "off."))
    elseif cmd == "share" then
        OA.SharePending()
    elseif cmd == "toast" then
        OA.db.settings.toast = not OA.db.settings.toast
        OA.Print("Achievement pop-ups " .. (OA.db.settings.toast and "on." or "off."))
    elseif cmd == "minimap" then
        if OA.ToggleMinimapButton then OA.ToggleMinimapButton() end
    elseif cmd == "report" then
        local ch = REPORT_CHANNELS[(rest or ""):lower()] or (rest == "" and "GUILD")
        if not ch then
            OA.Print("/oa report guild, party, raid, say or officer.")
        elseif ch == "GUILD" and not IsInGuild() then
            OA.Print("You're not in a guild.")
        else
            SendChat(OA.ReportLine(), ch)
        end
    elseif cmd == "testunlock" then
        OA.TestUnlock(rest:lower() == "clean")
    elseif cmd == "testshare" then
        OA.TestShare(rest:lower() == "later")
    elseif cmd == "options" or cmd == "config" then
        if OA.OpenOptions then OA.OpenOptions() end
    elseif cmd == "screenshot" then
        OA.db.settings.screenshot = not OA.db.settings.screenshot
        OA.Print("Screenshot on each new achievement " .. (OA.db.settings.screenshot and "on." or "off."))
    elseif cmd == "version" then
        local total, online = OA.AddonUserCount()
        OA.Print(("version %s. %d guildmate%s ha%s the addon (%d online)."):format(OA.VERSION, total,
            total == 1 and "" or "s", total == 1 and "s" or "ve", online))
    elseif cmd == "sync" then
        if IsInGuild() then OA.Sync(); OA.Print("Asked the guild for achievements.") end
    else
        Help()
    end
end