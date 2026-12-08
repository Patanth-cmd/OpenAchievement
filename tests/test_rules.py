"""Behaviour tests for the sync/data rules (run: python -I tests/test_rules.py OpenAchievement).

Loads the addon like luasmoke.py (game API stubbed), then fakes a guild, a roster and incoming
messages, and checks:
  * zone-count achievements report "unknown" (not a too-low number) while zone data loads;
  * guildmates can't store made-up achievement ids, and unconfirmed Legacy ids are capped;
  * recruitment rules: own recruits only, real guild members only, sane times, officer
    removals stick, and bad /oa recruit input doesn't error.
"""
import sys, pathlib
from lupa import lua51 as L

addon = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else "OpenAchievement")
toc = next(addon.glob("*.toc")).read_text(encoding="utf-8").splitlines()
files = [l.strip() for l in toc if l.strip().endswith(".lua")]

rt = L.LuaRuntime()
rt.execute(r'''
local stubmt = {}
local function new() return setmetatable({}, stubmt) end
stubmt.__index = function(t, k) local v = new(); rawset(t, k, v); return v end
stubmt.__call = function() return new() end
GetBuildInfo = function() return "1.60.1", "70888", "Dec 2026", 16001 end
GetTime = function() return 100 end
NOW = 1765000000
GetServerTime = function() return NOW end
time = os.time; date = os.date
wipe = function(t) for k in pairs(t) do t[k] = nil end return t end
tinsert = table.insert
hooksecurefunc = function() end
TIMERS = {}
C_Timer = { After = function(_, fn) TIMERS[#TIMERS + 1] = fn end }
C_Map = { GetMapInfo = function(id) return { name = "Map" .. id } end }
CreateFrame = function() return new() end
ChatFrame_AddMessageEventFilter = function() end
StaticPopupDialogs = {}; UISpecialFrames = {}; SlashCmdList = {}
UnitName = function() return "Me", "Self" end
setmetatable(_G, { __index = function(t, k) return new() end })
''')

OA = rt.eval("{}")
loader = rt.eval("""function(src, name, OA)
  local f, err = loadstring(src, name)
  if not f then return "compile: " .. err end
  local ok, e = pcall(f, "OpenAchievement", OA)
  if not ok then return "load: " .. tostring(e) end
end""")
for name in files:
    err = loader((addon / name).read_text(encoding="utf-8"), "@" + name, OA)
    if err:
        print(name, err); sys.exit(1)

# A fake guild around the loaded addon.
setup = rt.eval(r'''function(OA)
  GD = { members = {}, recruits = {} }
  ROSTER = { ["Me Self"] = {}, ["Al Jones"] = {}, ["Bob Smith"] = {}, ["Olga Officer"] = {} }
  OFFICERS = { ["Olga Officer"] = true }
  PRINTS = {}
  OA.GuildData = function() return GD end
  OA.Me = function() return "Me Self" end
  OA.roster = ROSTER
  OA.rosterLoaded = true
  OA.IsOfficer = function(n) return OFFICERS[n] == true end
  OA.IAmOfficer = function() return OFFICERS["Me Self"] == true end
  OA.ResolveMember = function(n) if ROSTER[n] then return n end end
  OA.FullName = function(n) if n and n ~= "" then return n end end
  OA.RequestRoster = function() end
  OA.FireUpdate = function() end
  OA.QueueCheck = function() end
  OA.Send = function() end
  OA.Print = function(...)
    local out = {}
    for i = 1, select("#", ...) do out[i] = tostring((select(i, ...))) end
    PRINTS[#PRINTS + 1] = table.concat(out, " ")
  end
end''')
setup(OA)

results = []
def check(name, cond):
    results.append((name, bool(cond)))
    print(("PASS " if cond else "FAIL ") + name)

lua = rt.eval

# ---------------------------------------------------------------- 1. zone counts
zone = lua(r'''function(OA, mode)
  local def
  for _, d in ipairs(OA.ACHIEVEMENTS) do if d.kind == "zonecount" and d.target > 1 then def = d break end end
  if not def then return "no zonecount def" end
  local i = 0
  OA.ZoneProgress = function(map, key)
    i = i + 1
    if mode == "loading" then
      if i % 2 == 0 then return nil, false end           -- half the zones unknown
      return { done = 0, total = 5 }, false               -- the rest unfinished
    elseif mode == "loaded" then
      return { done = 5, total = 5 }, false               -- everything finished
    elseif mode == "enough" then
      if i <= def.target then return { done = 5, total = 5 }, false end
      return nil, false                                   -- rest unknown, goal already met
    end
  end
  local cur, goal = OA.PROGRESS.zonecount(def)
  return tostring(cur) .. "/" .. tostring(goal) .. "/" .. def.target
end''')
r = zone(OA, "loading"); check(f"zonecount is unknown while zones load ({r})", r.startswith("nil/"))
r = zone(OA, "loaded");  check(f"zonecount counts once loaded ({r})", not r.startswith("nil/"))
r = zone(OA, "enough");  check(f"zonecount reports when known zones already reach the goal ({r})", not r.startswith("nil/"))

# ---------------------------------------------------------------- 4. ids from guildmates
merge = lua(r'''function(OA, id) return (OA.MergeRecord("Al Jones", id, NOW - 10, false, false)) == true end''')
OA.legacyLoaded = False
check("real achievement id is stored", merge(OA, "lvl10"))
check("Legacy-shaped id is kept before Legacy loads", merge(OA, "dng12345"))
check("dngall id is kept before Legacy loads", merge(OA, "dngall678"))
check("made-up id is refused", not merge(OA, "evil"))
check("dng + letters is refused", not merge(OA, "dngABC"))
cap = lua(r'''function(OA)
  local stored = 0
  for i = 1, 500 do if OA.MergeRecord("Bob Smith", "lgc" .. i, NOW - 10, false, false) then stored = stored + 1 end end
  return stored
end''')(OA)
check(f"unconfirmed Legacy ids capped per member (stored {cap})", cap == 200)
OA.legacyLoaded = True
check("unknown Legacy id refused once Legacy has loaded", not merge(OA, "dng999999"))
check("real id still stored after Legacy loads", merge(OA, "lvl20"))

# ---------------------------------------------------------------- 5. recruitment
recv = lua(r'''function(OA, sender, line) OA.ReceiveRecruits(sender, { "C", line }) end''')
entry = lua(r'''function(name) local e = GD.recruits[name]; if not e then return "none" end
  return tostring(e.by) .. (e.x and " removed" or "") end''')
runTimers = lua(r'''function() local t = TIMERS; TIMERS = {}; for _, f in ipairs(t) do f() end; return #t end''')
T = 1765000000

recv(OA, "Al Jones", f"Bob Smith,Al Jones,{T-100},WARRIOR,10,{T-100},")
check("member logs own recruit who is in the guild", entry("Bob Smith") == "Al Jones")
recv(OA, "Bob Smith", f"Bob Smith,Bob Smith,{T-50},WARRIOR,10,{T-50},")
check("member can't take over someone else's recruit", entry("Bob Smith") == "Al Jones")
recv(OA, "Al Jones", f"Me Self,Al Jones,{T-90},MAGE,10,{T+9000000000},")
check("far-future update time refused", entry("Me Self") == "none")
recv(OA, "Al Jones", f"Me Self,Me Self,{T-90},MAGE,10,{T-90},")
check("member can't log on someone else's behalf", entry("Me Self") == "none")
recv(OA, "Al Jones", f"Made Up,Al Jones,{T-80},,,{T-80},")
check("made-up recruit not stored at first", entry("Made Up") == "none")
n = runTimers()
check(f"made-up recruit looked at once more later, then still refused ({n} retry)", n == 1 and entry("Made Up") == "none")
recv(OA, "Olga Officer", f"Bob Smith,Al Jones,{T-100},WARRIOR,10,{T-10},{T-10}")
check("officer removal is accepted", entry("Bob Smith") == "Al Jones removed")
recv(OA, "Al Jones", f"Bob Smith,Al Jones,{T-5},WARRIOR,10,{T-5},")
check("member can't bring back a removed recruit", entry("Bob Smith") == "Al Jones removed")
recv(OA, "Olga Officer", f"Old Member,Al Jones,{T-999},,,{T-999},")
check("officer can log anyone, even past members", entry("Old Member") == "Al Jones")

slash = lua(r'''function(OA, text)
  local ok, err = pcall(OA.LogRecruitFromText, text)
  return ok and "ok" or tostring(err)
end''')
r = slash(OA, ", Me Self"); check(f"'/oa recruit , Me Self' doesn't error ({r})", r == "ok")
r = slash(OA, "-"); check(f"'/oa recruit -' doesn't error ({r})", r == "ok")
before = entry("Nobody Real")
slash(OA, "Nobody Real")
check("member can't hand-log a name that isn't in the guild", entry("Nobody Real") == "none")
slash(OA, "Al Jones")
check("member can hand-log a real guildmate", entry("Al Jones") == "Me Self")

failed = [n for n, ok in results if not ok]
print(f"\n{len(results) - len(failed)}/{len(results)} passed")
sys.exit(1 if failed else 0)
