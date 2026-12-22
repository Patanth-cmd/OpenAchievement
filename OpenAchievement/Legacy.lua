local _, OA = ...

-------------------------------------------------------------------------------
-- Achievements built from WoW: Forever's Legacy challenges (the Legacy pane).
--
-- A Legacy challenge is an achievement worth Legacy points
-- (C_Traits.GetTraitCurrencyForAchievement(4225, id) > 0). OA.CONFIG.legacyCategories
-- says which of the pane's groups become which category:
--   perStep  every criterion (a dungeon) is its own achievement, "dng<criteriaID>", plus
--            "dngall<challengeID>" for finishing the whole challenge
--   else     one achievement per challenge, "lgc<challengeID>" (the profession ones)
-- They then work like any other achievement: feed, leaderboard, tracking.
-------------------------------------------------------------------------------
local LC = Constants and Constants.LegacyConsts
local CURRENCY = (LC and LC.LEGACY_POINTS_TRAIT_CURRENCY_ID) or 4225
local CT_SKILL = 7   -- criteria type: reach a skill level (asset = skill line)

local function Pack(ok, ...)
    if ok then return ... end
end
local function Try(fn, ...)
    if type(fn) ~= "function" then return nil end
    return Pack(pcall(fn, ...))
end

local function LegacyPoints(id)
    local fn = C_Traits and C_Traits.GetTraitCurrencyForAchievement
    return tonumber((Try(fn, CURRENCY, id))) or 0
end

local function TopGroup(catId)
    local title, parent = Try(GetCategoryInfo, catId)
    local group, guard = title, 0
    while type(parent) == "number" and parent > 0 and guard < 6 do
        local t, p = Try(GetCategoryInfo, parent)
        group = t or group
        parent = p
        guard = guard + 1
    end
    return group
end

local FindChallenges -- defined with the Legacy overview below (one walk over the game's list)

local function Criteria(id)
    local out = {}
    local n = tonumber((Try(GetAchievementNumCriteria, id))) or 0
    for i = 1, n do
        local text, ctype, _, _, req, _, _, asset, _, critID = Try(GetAchievementCriteriaInfo, id, i)
        out[i] = { text = (type(text) == "string" and text ~= "") and text or ("Part " .. i),
                   type = tonumber(ctype), req = tonumber(req) or 0, asset = tonumber(asset), critID = tonumber(critID) }
    end
    return out
end

local function BuildDefs(found)
    local defs = {}
    for _, cfg in ipairs(OA.CONFIG.legacyCategories or {}) do
        for _, ch in ipairs(found[cfg.group] or {}) do
            local crits = Criteria(ch.id)
            if cfg.perStep then
                for i, c in ipairs(crits) do
                    defs[#defs + 1] = {
                        id = "dng" .. (c.critID or (ch.id * 100 + i)),
                        category = cfg.category, group = ch.name,
                        name = c.text, desc = "Legacy challenge: " .. ch.name,
                        points = cfg.points or 5, icon = ch.icon,
                        kind = "legacy", legacyId = ch.id, critIndex = i,
                    }
                end
                defs[#defs + 1] = {
                    id = "dngall" .. ch.id,
                    category = cfg.category, group = ch.name,
                    name = ch.name,
                    desc = #crits > 0 and ("Complete every dungeon in " .. ch.name .. ".") or (ch.desc ~= "" and ch.desc or ch.name),
                    points = cfg.finishPoints or cfg.points or 10, icon = ch.icon,
                    kind = "legacy", legacyId = ch.id, total = #crits,
                }
            else
                local def = {
                    id = "lgc" .. ch.id,
                    category = cfg.category, group = "Legacy Challenges",
                    name = ch.name, desc = ch.desc ~= "" and ch.desc or ch.name,
                    points = cfg.points or 10, icon = ch.icon,
                    kind = "legacy", legacyId = ch.id, total = #crits,
                }
                -- A single "reach skill X" criterion: track the skill itself, per character.
                local c = crits[1]
                if #crits == 1 and c.type == CT_SKILL and c.asset and c.req > 1 then
                    def.skillLine, def.skillReq = c.asset, c.req
                end
                defs[#defs + 1] = def
            end
        end
    end
    return defs
end

-------------------------------------------------------------------------------
-- Which character did it. Legacy challenges are account-wide: the game marks them done for
-- every character once any of them finishes, and WoW: Forever doesn't reliably say which one
-- (alts were credited with their main's challenges). So, for this character:
--   professions  its own skill (Core.lua reads it)
--   dungeons     the game's per-character kill statistic for the dungeon's final boss
--                (OA.BOSS_STATS), matched to the step by the creature it asks for
--   otherwise    the game naming this character as the one who finished it, or the step
--                getting done while this character is logged in
-------------------------------------------------------------------------------
local CT_KILL = 0           -- criteria type: kill a creature (asset = creature id)
local live = {}             -- [achId] = true: completed while this character was logged in
local seenDone = {}         -- ["achId:step"] = done when first looked at this session

-- true: this character finished it; false: another one did; nil: the game doesn't say.
local function Whose(achId)
    local id, _, _, completed, _, _, _, _, _, _, _, _, byMe, by = Try(GetAchievementInfo, achId)
    if not id or not completed then return nil end
    if live[achId] then return true end
    if type(by) == "string" and by ~= "" then
        local me = Try(UnitName, "player")
        return by:match("^([^%s%-]+)") == me
    end
    if byMe == false then return false end
    return nil -- (a "true" here was seen on alts too, so it isn't trusted)
end
OA.LegacyWhose = Whose

-- Kill statistic for a creature: [creature id] = statistic id. Built from the statistics'
-- own criteria once they've loaded.
local statByCreature, statMapAt = nil, -1000
local function StatForCreature(creature)
    if not statByCreature and GetTime() - statMapAt > 30 then
        statMapAt = GetTime()
        local map, any = {}, false
        for _, sid in ipairs(OA.BOSS_STATS or {}) do
            local n = tonumber((Try(GetAchievementNumCriteria, sid))) or 0
            for i = 1, n do
                local _, _, _, _, _, _, _, asset = Try(GetAchievementCriteriaInfo, sid, i)
                asset = tonumber(asset)
                if asset and asset > 0 then map[asset], any = sid, true end
            end
        end
        if any then statByCreature = map end
    end
    return statByCreature and statByCreature[creature]
end

-- Did this character do step i of a challenge? Returns credited, and (when not) whether
-- that's certain (the boss was never killed on this character).
local function StepMine(achId, i, whose)
    local _, ctype, done, _, _, _, _, asset = Try(GetAchievementCriteriaInfo, achId, i)
    done = done and true or false
    local key = achId .. ":" .. i
    local first = seenDone[key]
    if first == nil then
        seenDone[key] = done
        first = done
    end
    if not done then return false, false end
    local stat = tonumber(ctype) == CT_KILL and StatForCreature(tonumber(asset))
    if stat then
        if OA.Stat(stat) > 0 then return true end
        return false, true
    end
    if whose == true then return true end
    if first == false then return true end -- done while this character was playing
    return false, false
end

-- Progress for a "legacy" achievement: current, goal.
function OA.LegacyProgress(def)
    -- Profession challenges: only this character's own skill counts.
    if def.skillLine then
        local cur = OA.SkillByLine(def.skillLine)
        if cur >= def.skillReq then return def.skillReq, def.skillReq end
        return cur, def.skillReq
    end
    local whose = Whose(def.legacyId)
    if def.critIndex then
        return StepMine(def.legacyId, def.critIndex, whose) and 1 or 0, 1
    end
    local n = def.total or 0
    if n == 0 then return whose == true and 1 or 0, 1 end
    local got = 0
    for i = 1, n do
        if StepMine(def.legacyId, i, whose) then got = got + 1 end
    end
    return got, n
end

-- Certain that this character never did it (an alt holding its main's challenge from an
-- older version). Only then is a caught-up record of it taken back (Core.lua).
function OA.LegacyNotMine(def)
    if def.kind ~= "legacy" then return false end
    if def.skillLine then
        -- Only when this client's profession list can be read at all, so a broken read never
        -- takes away a real one.
        return OA.ProfessionsReadable and OA.ProfessionsReadable() and OA.SkillByLine(def.skillLine) < def.skillReq
    end
    local whose = Whose(def.legacyId)
    if def.critIndex then
        local ok, sure = StepMine(def.legacyId, def.critIndex, whose)
        return not ok and sure
    end
    for i = 1, def.total or 0 do
        local ok, sure = StepMine(def.legacyId, i, whose)
        if not ok and sure then return true end
    end
    return false
end

-- For /oa verify: what the game gives to tell characters apart.
function OA.LegacyWhoInfo()
    local out = { mapped = 0, steps = 0, statsWithCreature = 0 }
    StatForCreature(0)
    for _ in pairs(statByCreature or {}) do out.statsWithCreature = out.statsWithCreature + 1 end
    for _, def in ipairs(OA.ACHIEVEMENTS) do
        if def.kind == "legacy" and def.critIndex then
            out.steps = out.steps + 1
            local _, ctype, _, _, _, _, _, asset = Try(GetAchievementCriteriaInfo, def.legacyId, def.critIndex)
            if tonumber(ctype) == CT_KILL and StatForCreature(tonumber(asset)) then out.mapped = out.mapped + 1 end
        end
        if def.kind == "legacy" and not out.sample then
            local id, _, _, completed, _, _, _, _, _, _, _, _, byMe, by = Try(GetAchievementInfo, def.legacyId)
            if completed then
                out.sample = ("%s: earnedByMe=%s, earnedBy=%s"):format(tostring(def.name), tostring(byMe), tostring(by))
            end
        end
    end
    return out
end

-------------------------------------------------------------------------------
-- Legacy overview: every Legacy Challenge in the game, in every group (Dungeons, Raids,
-- Classes, Tradeskills, PvP, Adventure...), with account-wide completion and Legacy Points.
-- Legacy Points are the game's own account-wide currency and are kept apart from our
-- achievement points (those are per character, and shared with the guild).
-------------------------------------------------------------------------------
-- The list of challenges never changes during a session, so it's found once (a walk over
-- every achievement in the game); after that only completion is re-read, and only when the
-- game says achievement progress changed and someone actually looks.
local structure          -- { order = {group...}, groups = {[group] = {list = {entry...}}} }
local statusDirty = true
local overview
-- CRITERIA_UPDATE fires on nearly every kill, so a change it reports is read at most every
-- STATUS_EVERY seconds; a challenge completed (ACHIEVEMENT_EARNED) is read right away.
local STATUS_EVERY = 10
local statusAt, statusNow = -1000, false

-- Day the game says it was completed, as noon of that day (it has no time of day).
local function GameDate(month, day, year)
    month, day, year = tonumber(month), tonumber(day), tonumber(year)
    if not (month and day and year) then return nil end
    if year < 100 then year = year + 2000 end
    return time({ year = year, month = month, day = day, hour = 12 })
end

-- Which Legacy groups are already achievements of ours (OA.CONFIG.legacyCategories).
local function MirroredGroups()
    local m = {}
    for _, cfg in ipairs(OA.CONFIG.legacyCategories or {}) do m[cfg.group] = cfg.category end
    return m
end

local function BuildStructure()
    if not (C_Traits and C_Traits.GetTraitCurrencyForAchievement and GetCategoryList) then return nil end
    local cats = Try(GetCategoryList)
    if type(cats) ~= "table" then return nil end
    local groups, order, seen, count = {}, {}, {}, 0
    for _, catId in ipairs(cats) do
        local group = TopGroup(catId) or "Other"
        local n = tonumber((Try(GetCategoryNumAchievements, catId))) or 0
        local names = {}
        for i = 1, n do
            local id, name, _, _, _, _, _, desc, _, icon = Try(GetAchievementInfo, catId, i)
            local pts = type(id) == "number" and not seen[id] and LegacyPoints(id) or 0
            if pts > 0 then
                seen[id] = true
                if not groups[group] then
                    groups[group] = { name = group, list = {} }
                    order[#order + 1] = group
                end
                name = name or ("#" .. id)
                -- Normal and Hardcore twins share a category and a name; the second is the Hardcore one.
                local twin = names[name] and true or nil
                names[name] = true
                local list = groups[group].list
                list[#list + 1] = { id = id, name = twin and (name .. " (Hardcore)") or name, baseName = name,
                                    twin = twin, desc = desc or "", icon = icon, points = pts,
                                    critTotal = tonumber((Try(GetAchievementNumCriteria, id))) or 0 }
                count = count + 1
            end
        end
    end
    if count == 0 then return nil end
    return { groups = groups, order = order, count = count }
end

local function RefreshStatus()
    local mirrored = MirroredGroups()
    local earned, total, done = 0, 0, 0
    for _, gname in ipairs(structure.order) do
        local g = structure.groups[gname]
        g.earned, g.total, g.category = 0, 0, mirrored[gname]
        for _, e in ipairs(g.list) do
            -- A single challenge one of our categories already covers (OA.CONFIG.legacyMirrors).
            e.category = (OA.CONFIG.legacyMirrors or {})[e.id]
            local _, _, _, completed, month, day, year, _, _, _, _, _, byMe = Try(GetAchievementInfo, e.id)
            e.completed = completed and true or false
            e.mine = Whose(e.id) ~= false
            e.t = e.completed and GameDate(month, day, year) or nil
            g.total = g.total + e.points
            if e.completed then g.earned = g.earned + e.points; done = done + 1 end
        end
        earned, total = earned + g.earned, total + g.total
    end
    overview = { groups = structure.groups, order = structure.order,
                 earned = earned, total = total, done = done, count = structure.count }
end

-- How many steps of each unfinished challenge are done (only the Legacy page shows this,
-- and it's the costly part, so it isn't read for the header's point total).
local critsDirty = true
local function RefreshCriteria()
    for _, gname in ipairs(structure.order) do
        for _, e in ipairs(structure.groups[gname].list) do
            local n = 0
            if not e.completed then
                for i = 1, e.critTotal do
                    local _, _, cDone = Try(GetAchievementCriteriaInfo, e.id, i)
                    if cDone then n = n + 1 end
                end
            end
            e.critDone = n
        end
    end
end

-- { groups = {[name] = {name, list, earned, total, category}}, order, earned, total, done,
-- count } or nil. category = the category of ours that already shows that group.
-- withCriteria: also count each challenge's finished steps (e.critDone).
-- The walk finding nothing (the game's achievement data not loaded yet) is tried again at most
-- every STRUCTURE_RETRY seconds: the window asks on every redraw, and the walk is long.
local STRUCTURE_RETRY = 10
local structureTried = -1000
function OA.LegacyOverview(withCriteria)
    if not structure then
        if GetTime() - structureTried < STRUCTURE_RETRY then return nil end
        structureTried = GetTime()
        structure = BuildStructure()
        if not structure then return nil end
        statusDirty = true
    end
    if not overview or statusNow or (statusDirty and GetTime() - statusAt >= STATUS_EVERY) then
        statusDirty, statusNow = false, false
        statusAt = GetTime()
        critsDirty = true
        RefreshStatus()
    end
    if withCriteria and critsDirty then
        critsDirty = false
        RefreshCriteria()
    end
    return overview
end

-- The configured groups' challenges, for turning into achievements (Normal/Hardcore twins:
-- the first only). Comes from the same walk as the overview.
FindChallenges = function()
    if not OA.LegacyOverview() then return nil end
    local wanted = {}
    for _, cfg in ipairs(OA.CONFIG.legacyCategories or {}) do wanted[cfg.group] = true end
    local found, any = {}, false
    for _, gname in ipairs(structure.order) do
        if wanted[gname] then
            for _, e in ipairs(structure.groups[gname].list) do
                if not e.twin then
                    found[gname] = found[gname] or {}
                    table.insert(found[gname], { id = e.id, name = e.baseName, desc = e.desc, icon = e.icon })
                    any = true
                end
            end
        end
    end
    return any and found or nil
end
-- Opens the game's own Legacy window (rewards and Legacy talent trees).
function OA.OpenLegacyWindow()
    if ToggleLegacySystemUI then
        ToggleLegacySystemUI()
        return true
    end
    OA.Print("The game's Legacy window isn't available on this client.")
    return false
end

-------------------------------------------------------------------------------
-- The game's own date for an achievement, so progress from before the addon was installed
-- shows when it really happened. Legacy challenges are dated by the game when completed
-- (day precision). Only the date of something that happened at or after the achievement
-- is used, so a date is never earlier than the truth.
-------------------------------------------------------------------------------
-- Class challenges "reach level N as <class>": normal world, then their Hardcore twins.
local CLASS_CHALLENGES = {
    [1]  = { 61499, 61500, 61501, 63969, 63970, 63971 },   -- Warrior
    [11] = { 61502, 61503, 61504, 63972, 63973, 63974 },   -- Druid
    [3]  = { 61989, 61992, 61993, 63975, 63976, 63977 },   -- Hunter
    [8]  = { 61994, 61995, 61996, 63978, 63979, 63980 },   -- Mage
    [2]  = { 61997, 61998, 61999, 63981, 63982, 63983 },   -- Paladin
    [5]  = { 62000, 62001, 62002, 63984, 63985, 63986 },   -- Priest
    [4]  = { 62003, 62004, 62005, 63987, 63988, 63989 },   -- Rogue
    [7]  = { 62006, 62007, 62008, 63990, 63991, 63992 },   -- Shaman
    [9]  = { 62009, 62010, 62011, 63993, 63994, 63995 },   -- Warlock
}
local CLASS_LEVELS = { 25, 45, 60, 25, 45, 60 }

-- Noon (realm date) of the day this character completed the achievement, or nil.
local function CompletedDate(achId)
    local id, _, _, completed, month, day, year, _, _, _, _, _, earnedByMe = Try(GetAchievementInfo, achId)
    if not id or not completed or earnedByMe == false then return nil end
    return GameDate(month, day, year)
end

function OA.TrueDate(def)
    if def.kind == "level" then
        local _, _, classId = UnitClass("player")
        local ids = CLASS_CHALLENGES[classId]
        if not ids then return nil end
        -- The earliest class challenge at or above this level (exact for 25, 45 and 60).
        local best
        for i, id in ipairs(ids) do
            if CLASS_LEVELS[i] >= (def.target or 0) then
                local d = CompletedDate(id)
                if d and (not best or d < best) then best = d end
            end
        end
        return best
    end
    if def.kind == "legacy" and def.legacyId then
        -- The date is the account's: only used when the game says this character finished it.
        if def.skillLine or Whose(def.legacyId) ~= true then return nil end
        -- A dungeon step has no date of its own: the whole challenge's date is the latest it
        -- can have happened.
        return CompletedDate(def.legacyId)
    end
    return nil
end

-- Called once the guild is known. Achievement data can arrive late, so retry a few times.
local added = false
function OA.InitLegacy(tries)
    if added then return end
    tries = tonumber(tries) or 0
    local found = FindChallenges()
    if not found then
        if tries < 8 then C_Timer.After(15, function() OA.InitLegacy(tries + 1) end) end
        return
    end
    added = true
    local _, before = OA.MemberStats(OA.Me())
    OA.AddAchievements(BuildDefs(found))
    OA.legacyLoaded = true -- from now on only real Legacy ids are accepted from guildmates
    -- Alts that got their main's challenges from an older version give them back.
    if OA.DropWrongRecords then pcall(OA.DropWrongRecords) end
    OA.CheckAll(true) -- progress made before now unlocks quietly
    OA.RebaseDates()
    local _, after = OA.MemberStats(OA.Me())
    if after > before then
        OA.Print(("You unlocked %d achievements from your Legacy progress! Type /oa to see them."):format(after - before))
    end
    -- Share just the new ones, packed together (the guild already has everything else from
    -- the login sync).
    OA.FlushRecords()
end

-- What the addon found, for /oa debug.
function OA.LegacyDebug()
    local found = FindChallenges()
    if not found then OA.Print("Legacy: no challenges found yet (achievement data not loaded?).") return end
    for _, cfg in ipairs(OA.CONFIG.legacyCategories or {}) do
        local list = found[cfg.group] or {}
        OA.Print(("Legacy group \"%s\" -> %s: %d challenges"):format(cfg.group, cfg.category, #list))
        for _, ch in ipairs(list) do
            local crits = Criteria(ch.id)
            local c = crits[1]
            local extra = ""
            if #crits == 1 and c.type == CT_SKILL and c.asset then
                extra = (" - skill line %d, need %d, you have %d"):format(c.asset, c.req, OA.SkillByLine(c.asset))
            end
            print(("  %d  %s  (%d steps)%s"):format(ch.id, ch.name, #crits, extra))
        end
    end
end

-- Check again whenever the game updates achievement progress (CRITERIA_UPDATE fires on
-- nearly every kill, so this only marks things stale and joins the shared, debounced check).
local ev = CreateFrame("Frame")
ev:RegisterEvent("ACHIEVEMENT_EARNED")
ev:RegisterEvent("CRITERIA_UPDATE")
ev:SetScript("OnEvent", function(_, event, achId, alreadyEarned)
    statusDirty = true
    if event == "ACHIEVEMENT_EARNED" then
        statusNow = true
        -- alreadyEarned: another character on the account had finished it before.
        if type(achId) == "number" and alreadyEarned ~= true then live[achId] = true end
    end
    -- Earned challenges: anything may follow; criteria updates: statistics and Legacy only.
    if added and OA.QueueCheck then OA.QueueCheck(event == "CRITERIA_UPDATE" and OA.CHECK.criteria or nil) end
end)
