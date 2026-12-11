local _, OA = ...

-------------------------------------------------------------------------------
-- Zone completion, for the "Complete every quest in <zone>" and "Explore <zone>"
-- achievements.
--
-- Read from the Legacy Forever addon's public API (LegacyForever.API.ZoneSummary):
--   quests  each zone's quests for this character (faction, race, class) from Questie's
--           quest database, against the ones the game has marked done;
--   areas   each zone's explorable areas against the ones the game shows as explored.
-- Both come from the game's own records, so progress from before installing counts.
-- Legacy Forever leaves out what isn't ticked under its "What counts" settings, so Quests
-- and Areas need to be ticked there. Without it, these achievements show no progress.
--
-- Each zone is read once and kept. Progress only happens where you are, so when Legacy
-- Forever says something changed only the current zone is read again. A turned-in quest (it
-- may belong to another zone) marks every zone stale within a minute, and otherwise they all
-- go stale every few minutes. A stale zone keeps its answer and is read again in the
-- background, a few zones per frame, so no single frame reads all of them.
-- An unknown answer (Questie still loading, Quests not ticked) is asked again at most every
-- RETRY seconds, or as soon as Legacy Forever says something changed.
-------------------------------------------------------------------------------
local cache = {}           -- [map] = { quests = {done,total}|false, areas = ..., at = GetTime() }
local fullAt = 0           -- GetTime() of the last "everything is stale"
local staleBefore = 0      -- answers read before this are stale
local FULL_EVERY = 300
local RETRY = 15
local PER_TICK = 3         -- stale zones read again per frame
local retry = { quests = {}, areas = {} } -- [key][map] = GetTime() to ask an unknown again
local problem = {}         -- [key] = why there's no answer, for tooltips

local function API()
    local lf = rawget(_G, "LegacyForever")
    local api = type(lf) == "table" and lf.API
    return type(api) == "table" and type(api.ZoneSummary) == "function" and api or nil
end

local NOT_TICKED = {
    quests = "Tick \"Quests\" under What counts in Legacy Forever's settings.",
    areas  = "Tick \"Areas\" under What counts in Legacy Forever's settings.",
}
local QUEST_STATUS = {
    missing = "Needs Questie (QuestieDB) for the zone quest lists.",
    loading = "Zone quests are still loading...",
    unsupported = "This Questie version isn't supported by Legacy Forever.",
}

-- One category out of a zone summary: { done, total }, false = nothing of it for me,
-- nil = unknown (still loading, or not counted in Legacy Forever).
local function Category(s, key)
    if key == "quests" and s.questsStatus ~= "ready" then
        problem.quests = s.questsStatus == "disabled" and NOT_TICKED.quests or QUEST_STATUS[s.questsStatus]
        return nil
    end
    for _, c in ipairs(s.categories or {}) do
        if c.key == key then
            problem[key] = nil
            if (c.pending or 0) > 0 then return nil end
            if (c.total or 0) == 0 then return false end
            return { done = c.done or 0, total = c.total }
        end
    end
    problem[key] = NOT_TICKED[key]
    return nil
end

-- Both categories of a zone at once (one call to Legacy Forever per zone).
local function Read(map)
    local api = API()
    if not api then
        problem.quests = "Needs the Legacy Forever addon to track zones."
        problem.areas = problem.quests
        return nil
    end
    local ok, s, why = pcall(api.ZoneSummary, map)
    if not ok then return nil end
    if type(s) ~= "table" then
        if why == "none" then return { quests = false, areas = false } end -- not on this client
        problem.quests = "Zone data is still loading..."
        problem.areas = problem.quests
        return nil
    end
    return { quests = Category(s, "quests"), areas = Category(s, "areas") }
end

local function Same(a, b)
    if a == b then return true end
    return type(a) == "table" and type(b) == "table" and a.done == b.done and a.total == b.total
end

-- Stale zones, read again in the background.
local queue, queued, pumping, moved = {}, {}, false, false
local function Pump()
    for _ = 1, PER_TICK do
        local map = table.remove(queue, 1)
        if not map then break end
        queued[map] = nil
        local z = cache[map]
        if z then
            local fresh = Read(map)
            if fresh then
                for _, k in ipairs({ "quests", "areas" }) do
                    if fresh[k] ~= nil and not Same(z[k], fresh[k]) then
                        z[k] = fresh[k]
                        moved = true
                    end
                end
            end
            z.at = GetTime()
        end
    end
    if #queue > 0 then
        C_Timer.After(0, Pump)
        return
    end
    pumping = false
    if moved then
        -- Something moved: look at the achievements again (debounced), and redraw.
        moved = false
        if OA.QueueCheck then OA.QueueCheck(OA.CHECK.zones) end
        if OA.FireUpdate then OA.FireUpdate() end
    end
end

local function Queue(map)
    if queued[map] then return end
    queued[map] = true
    queue[#queue + 1] = map
    if not pumping then
        pumping = true
        C_Timer.After(0, Pump)
    end
end

-- { done, total } or nil, then true when the zone has none of it for me.
function OA.ZoneProgress(map, key)
    local now = GetTime()
    if now - fullAt > FULL_EVERY then
        fullAt = now
        staleBefore = now
    end
    local z = cache[map]
    if z and z[key] ~= nil then
        if z.at < staleBefore then Queue(map) end -- the answer kept meanwhile
    elseif (retry[key][map] or 0) <= now then
        local fresh = Read(map)
        if fresh then
            z = z or {}
            for k, v in pairs(fresh) do z[k] = v end
            z.at = now
            cache[map] = z
        end
        -- Still unknown: don't ask again for a while (a check asks about every zone).
        retry[key][map] = not (z and z[key] ~= nil) and now + RETRY or nil
    end
    local v = z and z[key]
    return v or nil, v == false
end
OA._ZoneQueue = queue -- for tests

-- What each zone achievement kind reads.
local KEY = {
    zonequests = "quests", zonecount = "quests", lore = "quests",
    zoneexplore = "areas", explorecount = "areas", explorer = "areas",
}
local ZONE_KIND = { quests = "zonequests", areas = "zoneexplore" }

-- Why a zone achievement shows no progress (for its tooltip), or nil.
function OA.ZoneProblem(def)
    local key = KEY[def.kind]
    return key and problem[key]
end

local function MyRecs()
    local gd = OA.GuildData()
    return gd and OA.Me() and gd.members[OA.Me()] or {}
end

-- A zone with nothing of its kind for this character isn't shown or counted.
function OA.Unavailable(def)
    local key = KEY[def.kind]
    if not key or def.kind ~= ZONE_KIND[key] then return false end
    local _, none = OA.ZoneProgress(def.map, key)
    return none
end

local P = OA.PROGRESS

local function OneZone(def)
    local z = OA.ZoneProgress(def.map, KEY[def.kind])
    if z then return z.done, z.total end
end
P.zonequests, P.zoneexplore = OneZone, OneZone

-- The zone achievements of one kind, found once.
local zonesOf = {}
local function ZoneDefs(kind)
    local list = zonesOf[kind]
    if not list then
        list = {}
        for _, d in ipairs(OA.ACHIEVEMENTS) do
            if d.kind == kind then list[#list + 1] = d end
        end
        zonesOf[kind] = list
    end
    return list
end

-- How many zones are finished (earned, or finished now and about to be).
-- While some zone is still unknown (Questie or Legacy Forever loading) a count short of the
-- goal could be too low, so it's reported as unknown instead: otherwise CheckAll would mark
-- the achievement as seen unfinished, and zones finished long ago would then unlock as news
-- (toast, guild chat, feed) once the data arrives. Enough known zones to reach the goal is
-- safe to report either way.
local function CountZones(def)
    local key = KEY[def.kind]
    local mine, n, unknown = MyRecs(), 0, false
    for _, d in ipairs(ZoneDefs(ZONE_KIND[key])) do
        if OA.IsEarnedRec(mine[d.id]) then
            n = n + 1
        else
            local z, none = OA.ZoneProgress(d.map, key)
            if z then
                if z.done >= z.total then n = n + 1 end
            elseif not none then
                unknown = true
            end
        end
    end
    if unknown and n < def.target then return nil end
    return n, def.target
end
P.zonecount, P.explorecount = CountZones, CountZones

-- Every zone on these continents that has something for me; unknown while any zone is.
local function AllZones(def)
    local key = KEY[def.kind]
    local mine, done, total = MyRecs(), 0, 0
    for _, d in ipairs(ZoneDefs(ZONE_KIND[key])) do
        if def.continents[d.continent] then
            if OA.IsEarnedRec(mine[d.id]) then
                done, total = done + 1, total + 1
            else
                local z, none = OA.ZoneProgress(d.map, key)
                if not none then
                    if not z then return nil end
                    total = total + 1
                    if z.done >= z.total then done = done + 1 end
                end
            end
        end
    end
    if total > 0 then return done, total end
end
P.lore, P.explorer = AllZones, AllZones

-------------------------------------------------------------------------------
-- When to look again
-------------------------------------------------------------------------------
local function CurrentZoneChanged()
    local map = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    if map then cache[map] = nil end
    -- Whatever was unknown may be known now (Questie finished loading, a box was ticked).
    wipe(retry.quests); wipe(retry.areas)
    if OA.QueueCheck then OA.QueueCheck(OA.CHECK.zones) end
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("QUEST_TURNED_IN")
ev:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_LOGIN" then
        local api = API()
        if api and type(api.Subscribe) == "function" then
            -- Legacy Forever says when anything it counts changes (its quest list finishing
            -- loading, an area explored, a quest done...).
            pcall(api.Subscribe, function() CurrentZoneChanged() end)
        end
    else
        -- The game records the quest a moment later. It may be any zone's quest: the zone I'm
        -- in is read again now, and every zone goes stale within the next minute (at most once
        -- a minute while questing, instead of reading all of them on every turn-in).
        C_Timer.After(1, function()
            fullAt = math.min(fullAt, GetTime() - FULL_EVERY + 60)
            CurrentZoneChanged()
        end)
    end
end)
