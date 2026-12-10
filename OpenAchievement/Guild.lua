local _, OA = ...

-------------------------------------------------------------------------------
-- Guild features built on everyone's shared records: titles, the weekly guild goal,
-- "almost there", who still needs an achievement, and guildmates' unit tooltips.
-------------------------------------------------------------------------------

-- Cosmetic titles by achievement points (only shown inside the addon).
OA.TITLES = {
    { 0,    "Initiate" },
    { 50,   "Squire" },
    { 150,  "Knight" },
    { 300,  "Champion" },
    { 600,  "Hero" },
    { 1000, "Legend" },
    { 1500, "Paragon" },
}
function OA.TitleFor(points)
    local title, nextAt = OA.TITLES[1][2], nil
    for i, t in ipairs(OA.TITLES) do
        if (points or 0) >= t[1] then
            title = t[2]
            nextAt = OA.TITLES[i + 1] and OA.TITLES[i + 1][1]
        end
    end
    return title, nextAt
end

-------------------------------------------------------------------------------
-- Weekly guild goal: achievements earned by the guild this week (Monday to Sunday, local
-- time). Only ones seen happening count (not catch-up unlocks of things done before the
-- addon, even when the game knows their date). The goal is a bit more than last week's total, and never below 10.
-------------------------------------------------------------------------------
local function WeekStart(now)
    local d = date("*t", now)
    local back = (d.wday + 5) % 7          -- days since Monday (wday: 1 = Sunday)
    return time({ year = d.year, month = d.month, day = d.day - back, hour = 0 })
end
OA._WeekStart = WeekStart

-- Kept until a record, the roster or the achievement list changes (or ten minutes pass):
-- the summary asks on every redraw, and this walks every member's records.
local weekly, weeklySig = nil, nil
function OA.WeeklyGoal()
    local gd = OA.GuildData()
    local now = GetServerTime()
    local sig = table.concat({ tostring(gd), OA.recVersion or 0, OA.rosterVersion or 0, OA.achVersion or 0,
        math.floor(now / 600) }, ":")
    if weekly and sig == weeklySig then return unpack(weekly, 1, 5) end
    local thisWeek = WeekStart(now)
    local lastWeek = WeekStart(thisWeek - 3 * 86400)
    local cur, prev, by = 0, 0, {}
    if gd then
        for name, m in pairs(gd.members) do
            if OA.IsMember(name) then
                for id, rec in pairs(m) do
                    if OA.byId[id] and rec.t and not rec.old and not rec.dated then
                        if rec.t >= thisWeek and rec.t <= now + 300 then
                            cur = cur + 1
                            by[name] = (by[name] or 0) + 1
                        elseif rec.t >= lastWeek and rec.t < thisWeek then
                            prev = prev + 1
                        end
                    end
                end
            end
        end
    end
    local goal = math.max(10, math.ceil(prev * 1.1 / 5) * 5)
    local top, topN = nil, 0
    for name, n in pairs(by) do
        if n > topN or (n == topN and top and name < top) then top, topN = name, n end
    end
    weekly, weeklySig = { cur, goal, top, topN, thisWeek + 7 * 86400 }, sig
    return cur, goal, top, topN, thisWeek + 7 * 86400
end

-------------------------------------------------------------------------------
-- My closest unearned achievements: the furthest along by fraction, with real progress
-- (something done, more than one step). Secret and unavailable ones are left out.
-------------------------------------------------------------------------------
-- Progress only moves between checks (CheckAll bumps OA.checkVersion), so the list is kept
-- until the next check, or until a record or the achievement list changes.
local almost, almostSig = nil, nil
function OA.AlmostThere(limit)
    local gd = OA.GuildData()
    local sig = table.concat({ tostring(gd), OA.checkVersion or 0, OA.recVersion or 0, OA.achVersion or 0,
        limit or 3 }, ":")
    if almost and sig == almostSig then return almost end
    local mine = gd and gd.members[OA.Me()] or {}
    local list = {}
    for _, def in ipairs(OA.ACHIEVEMENTS) do
        if not mine[def.id] and not def.secret and def.kind ~= "chat" and def.kind ~= "legacy"
            and not (OA.Unavailable and OA.Unavailable(def)) then
            local ok, cur, goal = pcall(OA.Progress, def)
            if ok and cur and goal and goal > 1 and cur > 0 and cur < goal then
                list[#list + 1] = { def = def, cur = cur, goal = goal, f = cur / goal }
            end
        end
    end
    table.sort(list, function(a, b)
        if a.f ~= b.f then return a.f > b.f end
        return a.def.points > b.def.points
    end)
    for i = #list, (limit or 3) + 1, -1 do list[i] = nil end
    almost, almostSig = list, sig
    return list
end

-------------------------------------------------------------------------------
-- Guildmates with the addon (heard from in the last 30 days) who haven't got an
-- achievement yet; online ones first. For raids, attunements and group kills, so a raid
-- leader can see who'd benefit from a run.
-------------------------------------------------------------------------------
local GROUP_KINDS = { boss = true, quest = true, guildgroup = true }
function OA.WantsWhoNeeds(def)
    return def and GROUP_KINDS[def.kind] and def.category ~= "Holidays" or false
end

function OA.StillNeeds(id)
    local gd = OA.GuildData()
    local list = {}
    if not gd then return list end
    local cutoff = GetServerTime() - 30 * 86400
    for name, u in pairs(OA.AddonUsers and OA.AddonUsers() or {}) do
        local r = OA.roster[name]
        if r and (u.t or 0) >= cutoff then
            local rec = gd.members[name] and gd.members[name][id]
            if not (rec and rec.t) then list[#list + 1] = { name = name, online = r.online, level = r.level } end
        end
    end
    -- I count too, if I haven't got it.
    local mine = gd.members[OA.Me()] and gd.members[OA.Me()][id]
    if not (mine and mine.t) then
        list[#list + 1] = { name = OA.Me(), online = true, level = UnitLevel("player") }
    end
    table.sort(list, function(a, b)
        if (a.online and 1 or 0) ~= (b.online and 1 or 0) then return a.online and true or false end
        return a.name < b.name
    end)
    return list
end

-------------------------------------------------------------------------------
-- What two members have in common: for the compare line on someone else's summary.
-------------------------------------------------------------------------------
-- gkeyA: the guild data a's records are in, when it isn't the current guild (an alt).
function OA.Compare(a, b, gkeyA)
    local ma = OA.RecordsIn(gkeyA, a) or {}
    local mb = OA.RecordsIn(nil, b) or {}
    local both, onlyA, onlyB = 0, 0, 0
    for _, def in ipairs(OA.ACHIEVEMENTS) do
        local x = ma[def.id] and ma[def.id].t
        local y = mb[def.id] and mb[def.id].t
        if x and y then both = both + 1 elseif x then onlyA = onlyA + 1 elseif y then onlyB = onlyB + 1 end
    end
    return both, onlyA, onlyB
end

-------------------------------------------------------------------------------
-- Guildmates' unit tooltips: their points and title (only for people with records).
-------------------------------------------------------------------------------
-- A unit's name key, spelled the way the roster spells it ("First Surname" on Forever).
function OA.UnitKey(unit)
    if UnitIsUnit(unit, "player") then return OA.Me() end
    local ok, name, second = pcall(UnitFullName, unit)
    if not ok or type(name) ~= "string" or name == "" then return nil end
    if type(second) == "string" and second ~= "" then return OA.NameKey(name .. "-" .. second) end
    return OA.NameKey(name)
end

local function AddUnitLine(tt)
    if not OA.db or not OA.db.settings or OA.db.settings.unitTooltip == false then return end
    local ok, _, unit = pcall(tt.GetUnit, tt)
    if not ok or not unit or not UnitIsPlayer(unit) then return end
    if not UnitIsUnit(unit, "player") and not (UnitIsInMyGuild and UnitIsInMyGuild(unit)) then return end
    local name = OA.UnitKey(unit)
    if not name then return end
    local gd = OA.GuildData()
    if not gd or not gd.members[name] or not OA.IsMember(name) then return end
    if name ~= OA.Me() and not OA.roster[name] then return end
    local pts, n = OA.MemberStats(name)
    if n == 0 then return end
    tt:AddLine(("%s %s|r  %d points (%d achievements)"):format(OA.COLOR, OA.TitleFor(pts), pts, n), 0.85, 0.85, 0.87)
    tt:Show()
end

function OA.InitUnitTooltip()
    if OA.unitTooltipHooked then return end
    OA.unitTooltipHooked = true
    local proc = rawget(_G, "TooltipDataProcessor")
    local unitType = Enum and Enum.TooltipDataType and Enum.TooltipDataType.Unit
    if proc and proc.AddTooltipPostCall and unitType then
        proc.AddTooltipPostCall(unitType, function(tt)
            if tt == GameTooltip then pcall(AddUnitLine, tt) end
        end)
    elseif GameTooltip and GameTooltip.HookScript then
        pcall(GameTooltip.HookScript, GameTooltip, "OnTooltipSetUnit", function(tt) pcall(AddUnitLine, tt) end)
    end
end
