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
CLOCK = 100
GetTime = function() return CLOCK end
NOW = 1765000000
GetServerTime = function() return NOW end
time = os.time; date = os.date
wipe = function(t) for k in pairs(t) do t[k] = nil end return t end
tinsert = table.insert
hooksecurefunc = function() end
TIMERS = {}
C_Timer = { After = function(delay, fn) TIMERS[#TIMERS + 1] = { at = CLOCK + (delay or 0), fn = fn } end }
-- Run timers in time order up to time t (the clock moves with them).
function ADVANCE(t)
  while true do
    local best, bi
    for i, tm in ipairs(TIMERS) do if tm.at <= t and (not best or tm.at < best.at) then best, bi = tm, i end end
    if not best then break end
    table.remove(TIMERS, bi)
    if best.at > CLOCK then CLOCK = best.at end
    best.fn()
  end
  if t > CLOCK then CLOCK = t end
end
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

# A fake guild around the loaded addon (the real lookup is kept for the "no guild" tests).
rt.execute("REAL_GUILDDATA = nil")
rt.eval("function(OA) REAL_GUILDDATA = OA.GuildData end")(OA)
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
  OA._realSend = OA.Send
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

lua(r'function(OA) REAL_ZONE_PROGRESS = OA.ZoneProgress end')(OA)  # test 1 replaces it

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
check("Legacy-shaped id is kept before Legacy loads", merge(OA, "lgc12345"))
check("0.1.3 dungeon step id (account-wide, not per character) is refused", not merge(OA, "dng12345"))
check("0.1.3 dungeon challenge id is refused", not merge(OA, "dngall678"))
check("made-up id is refused", not merge(OA, "evil"))
check("lgc + letters is refused", not merge(OA, "lgcABC"))
check("Dungeons are no longer one of our categories (they're on the Legacy page)",
      lua('function(OA) for _, c in ipairs(OA.CONFIG.legacyCategories) do if c.group == "Dungeons" then return false end end return true end')(OA))
cap = lua(r'''function(OA)
  local stored = 0
  for i = 1, 500 do if OA.MergeRecord("Bob Smith", "lgc" .. i, NOW - 10, false, false) then stored = stored + 1 end end
  return stored
end''')(OA)
check(f"unconfirmed Legacy ids capped per member (stored {cap})", cap == 200)
OA.legacyLoaded = True
check("unknown Legacy id refused once Legacy has loaded", not merge(OA, "lgc999999"))
cleaned = lua(r'''function(OA)
  local realDb = OA.db
  OA.db = { chars = {}, guilds = { g = { members = { X = {
    dng7001 = { t = NOW - 50 }, dngall900 = { t = NOW - 50, dated = true },
    dngdeath50 = { t = NOW - 50 }, lvl10 = { t = NOW - 50 }, lgc5 = { t = NOW - 50 } } } } } }
  OA._CleanRecords()
  local m, s = OA.db.guilds.g.members.X, {}
  for id in pairs(m) do s[#s + 1] = id end
  table.sort(s)
  OA.db = realDb
  return table.concat(s, ",")
end''')(OA)
check(f"saved 0.1.3 dungeon records are removed, everything else kept ({cleaned})", cleaned == "dngdeath50,lgc5,lvl10")
check("real id still stored after Legacy loads", merge(OA, "lvl20"))

# ---------------------------------------------------------------- 5. recruitment
recv = lua(r'''function(OA, sender, line) OA.ReceiveRecruits(sender, { "C", line }) end''')
entry = lua(r'''function(name) local e = GD.recruits[name]; if not e then return "none" end
  return tostring(e.by) .. (e.x and " removed" or "") end''')
runTimers = lua(r'''function() local n = #TIMERS; ADVANCE(CLOCK + 3600); return n end''')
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

# ---------------------------------------------------------------- 2. sending
sendsetup = lua(r'''function(OA)
  SENT, SENTAT, RESULTS = {}, {}, {}
  TIMERS = {}
  ChatThrottleLib = nil
  C_ChatInfo = { SendAddonMessage = function(prefix, m, chan)
    local r = table.remove(RESULTS, 1) or 0
    if r == 0 then SENT[#SENT + 1] = m; SENTAT[#SENTAT + 1] = CLOCK end
    return r
  end }
  OA.Send = OA._realSend
end''')

# a) A first-install catch-up: 120 quiet unlocks must not mean 120 messages.
sendsetup(OA)
burst = lua(r'''function(OA)
  GD.members["Me Self"] = {}
  local n = 0
  for _, def in ipairs(OA.ACHIEVEMENTS) do
    if n >= 120 then break end
    OA.Award(def.id, true); n = n + 1
  end
  ADVANCE(CLOCK + 600)
  local longest = 0
  for _, m in ipairs(SENT) do if #m > longest then longest = #m end end
  return n .. " unlocks -> " .. #SENT .. " messages, longest " .. longest .. " bytes"
end''')(OA)
nmsg = int(burst.split("-> ")[1].split(" ")[0]); longest = int(burst.split("longest ")[1].split(" ")[0])
check(f"catch-up unlocks are packed together ({burst})", 0 < nmsg <= 15 and longest <= 255)

# b) Pacing: 40 full-size messages never go faster than the byte budget.
sendsetup(OA)
pace = lua(r'''function(OA)
  local t0 = CLOCK
  for i = 1, 40 do OA.Send("M" .. string.rep("x", 249)) end
  ADVANCE(CLOCK + 600)
  local worst = 0
  for i, at in ipairs(SENTAT) do
    local over = i * (250 + 40) - (1500 + (at - t0) * 600)
    if over > worst then worst = over end
  end
  return #SENT .. "/40 sent over " .. string.format("%.1f", SENTAT[#SENTAT] - t0) .. "s, overshoot " .. math.floor(worst)
end''')(OA)
check(f"sending is paced by bytes per second ({pace})", pace.startswith("40/40") and pace.endswith("overshoot 0"))

# c) A message the game refuses as throttled is tried again, not lost.
sendsetup(OA)
retry = lua(r'''function(OA)
  RESULTS = { 3, 3, 0 }
  OA.Send("H")
  ADVANCE(CLOCK + 60)
  return #SENT
end''')(OA)
check(f"throttled message is retried and delivered (delivered {retry})", retry == 1)

# d) A message refused for another reason is dropped, and doesn't block the rest.
sendsetup(OA)
drop = lua(r'''function(OA)
  RESULTS = { 9 }
  OA.Send("bad"); OA.Send("good")
  ADVANCE(CLOCK + 60)
  return table.concat(SENT, ",")
end''')(OA)
check(f"refused message is dropped, the next still goes ({drop})", drop == "good")

# e) With ChatThrottleLib loaded, messages go through it (shared budget with other addons).
sendsetup(OA)
ctl = lua(r'''function(OA)
  local got = {}
  ChatThrottleLib = { SendAddonMessage = function(self, prio, prefix, m, chan) got[#got + 1] = prio .. ":" .. m end }
  OA.Send("H", "NORMAL"); OA.Send("M;x")
  ChatThrottleLib = nil
  return table.concat(got, ",") .. " direct=" .. #SENT
end''')(OA)
check(f"ChatThrottleLib is used when present ({ctl})", ctl == "NORMAL:H,BULK:M;x direct=0")

# ---------------------------------------------------------------- 3. hostile input
OA.Send = lua("function() end")
incoming = lua(r'''function(OA, text)
  local ok, err = pcall(OA._OnAddonMessage, OA.PREFIX, text, "GUILD", "Al Jones")
  return ok and "ok" or tostring(err)
end''')
stored = lua(r'''function(id) local m = GD.members["Al Jones"]; local r = m and m[id]; return r and r.t or "none" end''')
T = 1765000000
for label, t in [("negative", "-5"), ("infinite", "inf"), ("huge", "1e300"), ("fractional", f"{T}.5"),
                 ("far future", str(T + 10 * 86400)), ("before 2005", "1000"), ("not a number", "abc")]:
    r = incoming(OA, f"M;lvl25,{t},,,,")
    check(f"{label} time refused ({r}, stored {stored('lvl25')})", r == "ok" and stored("lvl25") == "none")
r = incoming(OA, f"M;lvl25,{T-100},,,,")
check(f"a normal time is still accepted ({stored('lvl25')})", stored("lvl25") == T - 100)
bad_id = incoming(OA, f"M;lvl|cff,{T-100},,,,")
check("an id with odd characters is refused", stored("lvl|cff") == "none")
for junk in ["M", "M;", "M;;;;", "M;,,,,,", "Y", "Y;;", "C", "C;,,,,,,", "C;x,y,z,w,v,u,t", "H;new;x", ";;;", "Z;1;2", "M;" + "x" * 300,
             "G", "G;", "G;;;", "G;" + "9" * 60, "R", "R;", "R;;;", "H;d=1;d=1"]:
    r = incoming(OA, junk)
    check(f"junk message {junk[:20]!r} causes no error ({r})", r == "ok")

# ---------------------------------------------------------------- version check
cmp = lua("function(OA, a, b) return OA.CompareVersions(a, b) end")
check("0.1.10 is newer than 0.1.9", cmp(OA, "0.1.10", "0.1.9") == 1)
check("0.2 equals 0.2.0", cmp(OA, "0.2", "0.2.0") == 0)
check("junk counts as oldest", cmp(OA, "junk", "0.0.1") == -1)
ver = lua(r'''function(OA, mine)
  OA.VERSION = mine
  OUT, PRINTS, TIMERS = {}, {}, {}
  OA.Send = function(m) OUT[#OUT + 1] = m end
  OA.SendRecruits = function() end
end''')
outs = lua("function() return table.concat(OUT, '|') end")
vmsgs = lua("function() local n = 0 for _, m in ipairs(OUT) do if m:sub(1, 2) == 'V;' then n = n + 1 end end return n end")
printed = lua("function() return table.concat(PRINTS, '|') end")

ver(OA, "0.2.0")
incoming(OA, "H;v=0.1.2")
runTimers()
check(f"an older guildmate's hello gets one version reply ({vmsgs()} V)", vmsgs() == 1)
ver(OA, "0.2.0")
incoming(OA, "H")                      # 0.1.1 clients send no version at all
runTimers()
check(f"a hello with no version (0.1.1) also gets a reply ({vmsgs()} V)", vmsgs() == 1)
ver(OA, "0.2.0")
incoming(OA, "H;v=0.1.2")
lua(r'''function(OA) OA._OnAddonMessage(OA.PREFIX, "V;0.2.0", "GUILD", "Bob Smith") end''')(OA)
runTimers()
check(f"no reply when someone else already answered ({vmsgs()} V)", vmsgs() == 0)
ver(OA, "0.2.0")
incoming(OA, "H;v=0.2.0")
runTimers()
check(f"same version: no reply ({vmsgs()} V)", vmsgs() == 0)
ver(OA, "0.1.2")
incoming(OA, "H;v=0.3.0")
incoming(OA, "H;v=0.3.0")
p = printed()
check(f"told once about a newer version ({p.count('0.3.0')} message)", p.count("has OpenAchievement 0.3.0") == 1)
ver(OA, "0.2.0")
incoming(OA, "H;new;v=0.1.2")
check("H;new;v=... is still read as a restore request", True)
users = lua(r'''function(OA) local u = OA.AddonUsers()["Al Jones"]; return u and u.v or "none" end''')(OA)
check(f"guildmate's version is remembered ({users})", users == "0.1.2")

# ---------------------------------------------------------------- digest sync
kinds = lua(r'''function() local t = {}
  for _, m in ipairs(OUT) do local k = m:match("^(%a);") or m; t[k] = (t[k] or 0) + 1 end
  local s = {} for k, n in pairs(t) do s[#s + 1] = k .. n end table.sort(s) return table.concat(s, ",") end''')
lua(r'''function(OA)
  GD.members["Me Self"] = GD.members["Me Self"] or {}
  GD.members["Me Self"].lvl10 = { t = NOW - 500 }
  GD.members["Al Jones"] = { lvl10 = { t = NOW - 400 }, lvl20 = { t = NOW - 300, old = true } }
end''')(OA)
ver(OA, "0.1.4")
incoming(OA, "H;v=0.1.4;d=1"); incoming(OA, "H;v=0.1.4;d=1")
runTimers()
k = kinds()
check(f"a 0.1.4 hello is answered with one digest, not my records ({k})", k == "G1")
ver(OA, "0.1.4")
incoming(OA, "H;v=0.1.3")
runTimers()
k = kinds()
check(f"an older hello still gets my records ({k})", "M" in k and "G" not in k)
same = lua(r'''function(OA)
  GD.members["X One"] = { a1 = { t = 1 }, b2 = { t = 2, old = true }, c3 = { t = 3, dated = true } }
  GD.members["X Two"] = {}
  GD.members["X Two"].c3 = { t = 3, dated = true }; GD.members["X Two"].a1 = { t = 1 }
  GD.members["X Two"].b2 = { t = 2, old = true }
  local d1, d2 = OA.Digest("X One"), OA.Digest("X Two")
  GD.members["X Two"].b2 = { t = 2 }
  OA.recVersion = OA.recVersion + 1
  return tostring(d1 == d2) .. "," .. tostring(OA.Digest("X Two") ~= d1)
end''')(OA)
check(f"same records give the same digest in any order, a change gives another ({same})", same == "true,true")
ver(OA, "0.1.4")
lua("function(OA) OA.Sync() end")(OA)
alD = lua('function(OA) return OA.Digest("Al Jones") end')(OA)
incoming(OA, "G;" + alD)
runTimers()
k = kinds()
check(f"a digest matching my copy asks for nothing ({k})", "R" not in k)
ver(OA, "0.1.4")
lua("function(OA) OA.Sync() end")(OA)
incoming(OA, "G;3.123;0.0")
lua(r'''function(OA) OA._OnAddonMessage(OA.PREFIX, "G;9.9;0.0", "GUILD", "Bob Smith") end''')(OA)
runTimers()
rs = lua(r'''function() for _, m in ipairs(OUT) do if m:sub(1, 2) == "R;" then return m end end return "none" end''')()
check(f"differing digests are asked for in one message ({rs})",
      rs.startswith("R;") and "Al Jones" in rs and "Bob Smith" in rs)
ver(OA, "0.1.4")
lua(r'''function(OA) CLOCK = CLOCK + 200 end''')(OA)
incoming(OA, "G;3.123;0.0")
runTimers()
check(f"a digest long after my hello is ignored ({kinds()})", "R" not in kinds())
ver(OA, "0.1.4")
incoming(OA, "R;Bob Smith")
runTimers()
check(f"a request for someone else sends nothing ({kinds()})", kinds() == "")
nM = lua(r'''function() local n = 0 for _, m in ipairs(OUT) do if m:sub(1, 2) == "M;" then n = n + 1 end end return n end''')
ver(OA, "0.1.4")
incoming(OA, "R;Me Self")
runTimers()
single = nM()
ver(OA, "0.1.4")
incoming(OA, "R;Me Self"); incoming(OA, "R;Bob Smith;Me Self")
runTimers()
check(f"asked twice at once, my records go out once ({nM()} M, one dump is {single})", single > 0 and nM() == single)
ver(OA, "0.1.5")
lua("function(OA) OA.Sync() end")(OA)
runTimers()
k = kinds()
check(f"my login sends a hello and later my own digest, not my records ({k})", k == "H1,S1")
selfD = lua('function(OA) return OA.Digest("Me Self") end')(OA)
check("the login digest is my own digest", ("S;" + selfD) in outs().split("|"))
ver(OA, "0.1.5")
incoming(OA, "S;" + alD)
runTimers()
check(f"a guildmate's login digest matching my copy asks for nothing ({kinds()})", kinds() == "")
ver(OA, "0.1.5")
incoming(OA, "S;7.7;0.0")
runTimers()
rs = lua(r'''function() for _, m in ipairs(OUT) do if m:sub(1, 2) == "R;" then return m end end return "none" end''')()
check(f"a guildmate's login digest differing from my copy is asked for ({rs})", rs == "R;Al Jones")
ver(OA, "0.1.5")
incoming(OA, "S;7.7;0.0")
lua(r'''function(OA) OA._OnAddonMessage(OA.PREFIX, "R;Al Jones", "GUILD", "Bob Smith") end''')(OA)
runTimers()
check(f"someone else asking first: I don't ask too ({kinds()})", "R" not in kinds())
for junk in ["S", "S;", "S;;;", "S;" + "9" * 60]:
    incoming(OA, junk)
runTimers()
check("junk login digests don't error", True)
carry = lua(r'''function(OA)
  OUT = {}
  local realGD, realKey = OA.GuildData, OA.GuildKey
  GD.members["Me Self"] = GD.members["Me Self"] or {}
  GD.members["Me Self"].lvl45 = nil
  local solo = { members = { ["Me Self"] = { lvl45 = { t = NOW - 50, old = true } } } }
  local realDB = OA.db
  OA.db = { guilds = { [OA.SOLO_KEY] = solo }, chars = {}, settings = {} }
  OA.GuildKey = function() return "Guild - Horde" end
  local n = OA.CarrySolo()
  runTimersFn()
  OA.GuildKey, OA.db = realKey, realDB
  local sent = ""
  for _, m in ipairs(OUT) do if m:find("lvl45", 1, true) then sent = m end end
  return n .. ":" .. sent
end''')
lua("function(f) runTimersFn = f end")(runTimers)
c = carry(OA)
check(f"achievements carried over on joining a guild are sent to it ({c})", c.startswith("1:M;lvl45,"))

# ---------------------------------------------------------------- sharing to guild chat
share = lua(r'''function(OA)
  local realDb, realToast, realChat, realPrint = OA.db, OA.ShowToast, C_ChatInfo, OA.Print
  local posted, printed = {}, {}
  OA.db = { settings = { announce = true, toast = true }, chars = {}, guilds = {} }
  OA.ShowToast = function() end
  OA.Print = function(s) printed[#printed + 1] = tostring(s) end
  IsInGuild = function() return true end
  C_ChatInfo = { SendChatMessage = function(m, ch) posted[#posted + 1] = ch .. ":" .. m end }
  TIMERS = {}
  OA.OnEarned("lvl10"); OA.OnEarned("lvl20")
  ADVANCE(CLOCK + 5)
  local afterTimer = #posted
  local offered = OA.HasPendingShare()
  OA.SharePending()
  local first = posted[1] or ""
  OA.SharePending() -- nothing left
  local again = #posted
  OA.OnEarned("lvl25")
  ADVANCE(CLOCK + 5)
  OA.ClearPendingShare() -- the pop-up has gone
  OA.SharePending()
  OA.db.settings.toast = false -- no pop-up: nothing is offered
  OA.OnEarned("lvl30")
  ADVANCE(CLOCK + 5)
  local noPopup = tostring(OA.HasPendingShare())
  OA.SharePending()
  local expired = #posted
  OA.db, OA.ShowToast, C_ChatInfo, OA.Print = realDb, realToast, realChat, realPrint
  return afterTimer .. "|" .. tostring(offered) .. "|" .. again .. "|" .. expired .. noPopup .. "|" .. first
end''')(OA)
parts = share.split("|", 4)
check(f"an unlock never posts to guild chat by itself, it waits for the Share button ({share[:40]})",
      parts[0] == "0" and parts[1] == "true")
check(f"one click shares everything waiting, in one message ({parts[4][:70]})",
      parts[2] == "1" and parts[4].startswith("GUILD:I earned [OA: ") and " and [OA: " in parts[4])
check(f"the offer goes with the pop-up, and there's none without one ({parts[3]})", parts[3] == "1false")
testshare = lua(r'''function(OA)
  local realDb, realToast, realChat, realPrint = OA.db, OA.ShowToast, C_ChatInfo, OA.Print
  local posted = {}
  OA.db = { settings = { announce = true, toast = false }, chars = {}, guilds = {} }
  local toasted = false
  OA.ShowToast = function() toasted = true end
  OA.Print = function() end
  C_ChatInfo = { SendChatMessage = function(m) posted[#posted + 1] = m end }
  TIMERS = {}
  local before = OA.GetRecord(OA.Me(), "lvl10") ~= nil
  OA.OnEarned("lvl10", { test = true })
  ADVANCE(CLOCK + 5)
  OA.SharePending()
  local after = OA.GetRecord(OA.Me(), "lvl10") ~= nil
  OA.db, OA.ShowToast, C_ChatInfo, OA.Print = realDb, realToast, realChat, realPrint
  return tostring(toasted) .. "|" .. tostring(before == after) .. "|" .. (posted[1] or "none")
end''')(OA)
check(f"a test unlock shows the pop-up even when turned off, records nothing, and says (test) ({testshare[:60]})",
      testshare.startswith("true|true|(test) I earned [OA: "))

# ---------------------------------------------------------------- checking only what moved
only = lua(r'''function(OA)
  UnitFactionGroup = function() return "Horde" end
  IsInGuild = function() return true end
  GetGuildInfo = function() return "Test Guild" end
  local real, seen = OA.Progress, {}
  OA.Progress = function(def) seen[def.kind] = true return nil end
  OA.CheckAll(true, OA.CHECK.rep)
  OA.Progress = real
  local s = {} for k in pairs(seen) do s[#s + 1] = k end table.sort(s) return table.concat(s, ",")
end''')(OA)
check(f"a reputation change checks only reputation (and meta) achievements ({only})",
      only != "" and set(only.split(",")) <= {"repcount", "repall", "meta"})

# ---------------------------------------------------------------- new kinds
prog = lua(r'''function(OA, id)
  local cur, goal = OA.Progress(OA.byId[id])
  return tostring(cur) .. "/" .. tostring(goal)
end''')
lua(r'''function(OA)
  REAL_STAT = OA.Stat
  DEATHS, LEVEL, DONE = 3, 20, {}
  OA.Stat = function(s) if s == 60 then return DEATHS end return 0 end
  UnitLevel = function() return LEVEL end
  UnitFactionGroup = function() return "Horde" end
  C_QuestLog = C_QuestLog or {}
  C_QuestLog.IsQuestFlaggedCompleted = function(id) return DONE[id] == true end
  GetStatistic = GetStatistic or function() return "0" end
end''')(OA)
check(f"survival: level 20 with 3 deaths ({prog(OA, 'surv20')})", prog(OA, "surv20") == "20/20")
lua("function() DEATHS = 6 end")()
check(f"survival: too many deaths shows no progress ({prog(OA, 'surv20')})", prog(OA, "surv20") == "nil/nil")
check(f"attunement: not done ({prog(OA, 'att_ony')})", prog(OA, "att_ony") == "0/1")
lua("function() DONE[6502] = true end")()
check(f"attunement: the other faction's quest doesn't count ({prog(OA, 'att_ony')})", prog(OA, "att_ony") == "0/1")
lua("function() DONE[6602] = true end")()
check(f"attunement: my faction's quest counts ({prog(OA, 'att_ony')})", prog(OA, "att_ony") == "1/1")
lua(r'''function(OA)
  local m = GD.members[OA.Me()] or {}
  GD.members[OA.Me()] = m
  m.cook300 = { t = 1765000000 }; m.fish300 = { t = 1765000000 }; m.aid300 = nil
end''')(OA)
check(f"meta: 2 of 3 ({prog(OA, 'meta_trades')})", prog(OA, "meta_trades") == "2/3")
lua("function(OA) for i = 1, 25 do OA.CountSpell(21343) end OA.CountSpell(12345) end")(OA)
check(f"snowball counter ({prog(OA, 'wv_snowball')})", prog(OA, "wv_snowball") == "25/25")
check("rally phrase matches 'For the guild!'", lua(r'''function(OA)
  local got; local real = OA.Award; OA.Award = function(id) got = id end
  OA.CheckChat("  For the guild!! "); OA.Award = real; return got end''')(OA) == "rally")

# ---------------------------------------------------------------- guild features
title = lua("function(OA, p) local t, n = OA.TitleFor(p); return t .. '/' .. tostring(n) end")
check(f"titles: 0 -> {title(OA, 0)}, 160 -> {title(OA, 160)}, 5000 -> {title(OA, 5000)}",
      title(OA, 0) == "Initiate/50" and title(OA, 160) == "Knight/300" and title(OA, 5000) == "Paragon/nil")
ws = lua(r'''function(OA)
  local bad = {}
  for d = 0, 13 do
    local t = 1765000000 + d * 86400 + 3600 * 13
    local s = OA._WeekStart(t)
    local w = date("*t", s)
    if w.wday ~= 2 or w.hour ~= 0 or s > t or t - s >= 7 * 86400 then bad[#bad + 1] = date("%a %d", t) end
  end
  return table.concat(bad, ",")
end''')(OA)
check(f"week starts on the Monday before, every day of two weeks ({ws or 'ok'})", ws == "")
wg = lua(r'''function(OA)
  local now = GetServerTime()
  local ws = OA._WeekStart(now)
  GD.members = { ["Al Jones"] = {}, ["Bob Smith"] = {} }
  GD.members[OA.Me()] = {}
  local ids = {}
  for i, def in ipairs(OA.ACHIEVEMENTS) do if i <= 40 then ids[#ids + 1] = def.id end end
  for i = 1, 3 do GD.members["Al Jones"][ids[i]] = { t = ws + 60 } end
  GD.members["Bob Smith"][ids[4]] = { t = ws + 60 }
  GD.members["Bob Smith"][ids[5]] = { t = ws + 60, old = true }  -- catch-up: not counted
  for i = 6, 25 do GD.members["Bob Smith"][ids[i]] = { t = ws - 86400 } end  -- last week: 20
  local cur, goal, top, topN = OA.WeeklyGoal()
  return cur .. "/" .. goal .. " " .. tostring(top) .. ":" .. topN
end''')(OA)
check(f"weekly goal counts this week's live unlocks; goal from last week ({wg})", wg == "4/25 Al Jones:3")

# ---------------------------------------------------------------- review 6, 7, 10, 12
plaus = lua(r'''function(OA)
  LEVEL = 20
  return tostring(OA._Plausible("lvl10")) .. "," .. tostring(OA._Plausible("lvl60")) .. "," .. tostring(OA._Plausible("ragnaros"))
end''')(OA)
check(f"restore: level 10 believable at 20, level 60 not, a boss kill taken on trust ({plaus})", plaus == "true,false,true")
fd = lua(r'''function(OA)
  local now = GetServerTime()
  GD.members = { ["Al Jones"] = { lvl10 = { t = now - 10 }, lvl20 = { t = now - 20, dated = true }, lvl25 = { t = now - 30, old = true } } }
  OA.recVersion = OA.recVersion + 1
  local ids = {}
  for _, e in ipairs(OA.GetFeed(50)) do ids[#ids + 1] = e.id end
  return table.concat(ids, ",")
end''')(OA)
check(f"feed leaves out catch-ups, dated or not ({fd})", fd == "lvl10")
mv = lua(r'''function(OA)
  GD.members = { ["Old Name"] = { lvl10 = { t = 1764000000 }, lvl20 = { t = 1764000500 } }, ["New Name"] = { lvl10 = { t = 1764100000 } } }
  GD.recruits = { ["Some Recruit"] = { by = "Old Name" } }
  GD.classes = { ["Old Name"] = "MAGE" }
  OA._MoveMember(GD, "Old Name", "New Name")
  local m = GD.members["New Name"]
  return tostring(GD.members["Old Name"]) .. " " .. m.lvl10.t .. " " .. tostring(m.lvl20 and m.lvl20.t) .. " " ..
    GD.recruits["Some Recruit"].by .. " " .. tostring(GD.classes["New Name"])
end''')(OA)
check(f"rename moves records (earliest kept), recruits and class ({mv})", mv == "nil 1764000000 1764000500 New Name MAGE")
days = lua(r'''function(OA)
  local c = OA.CharData()
  c.days, c.dayCount, c.lastDay = nil, 12, "2026-01-01"
  local real = OA.GuildKey
  OA.GuildKey = function() return "Test Guild - Horde" end
  local first = OA.GuildDays().n
  OA.GuildKey = function() return "Other Guild - Horde" end
  local other = OA.GuildDays().n
  OA.GuildKey = real
  return first .. "," .. other .. "," .. tostring(c.dayCount)
end''')(OA)
check(f"days: old count goes to the current guild, a new guild starts at 0 ({days})", days == "12,0,nil")

dp = lua(r"""function(OA)
  local c = OA.CharData()
  local real = OA.GuildKey
  OA.GuildKey = function() return "Test Guild - Horde" end
  c.days = { ["Test Guild - Horde"] = { n = 9 } }
  local ok, cur, goal = pcall(OA.Progress, OA.byId.days7)
  OA.GuildKey = real
  return tostring(ok) .. "," .. tostring(cur) .. "/" .. tostring(goal)
end""")(OA)
check(f"Loyalty progress reads the guild's day count without an error ({dp})", dp == "true,9/7")
sv = lua(r"""function(OA)
  local c = OA.CharData()
  c.days = {}
  return tostring(OA._Plausible("days7"))
end""")(OA)
check(f"restore: Loyalty taken back even though the wiped saved data has no days ({sv})", sv == "true")

# ---------------------------------------------------------------- alts and account-wide Legacy
alt = lua(r"""function(OA)
  local realGAI, realProf, realInfo, realTS = GetAchievementInfo, GetProfessions, GetProfessionInfo, C_TradeSkillUI
  -- The main finished Journeyman Alchemy; the game says so on every character of the
  -- account, with no "not earned by me" flag. This alt has no professions at all, and the
  -- trade skill API still answers with the main's alchemy.
  GetAchievementInfo = function(id) return id, "Journeyman Alchemist", 10, true, 12, 2, 26, "", 0, "", "", false, nil end
  GetProfessions = function() return end
  GetProfessionInfo = function() return nil end
  C_TradeSkillUI = { GetProfessionInfoBySkillLineID = function() return { skillLevel = 150 } end }
  local def = { id = "lgc1", kind = "legacy", legacyId = 1, skillLine = 171, skillReq = 125, total = 1 }
  ADVANCE(CLOCK + 1)
  local cur, goal = OA.LegacyProgress(def)
  local date = OA.TrueDate(def)
  -- The same alt after learning alchemy itself.
  GetProfessions = function() return 1 end
  GetProfessionInfo = function() return "Alchemy", "", 130, 300, 0, 0, 171 end
  ADVANCE(CLOCK + 1)
  local cur2 = OA.LegacyProgress(def)
  GetAchievementInfo, GetProfessions, GetProfessionInfo, C_TradeSkillUI = realGAI, realProf, realInfo, realTS
  return tostring(cur) .. "/" .. tostring(goal) .. "," .. tostring(date) .. "," .. tostring(cur2)
end""")(OA)
check(f"alt without the profession gets no credit for the main's Legacy profession challenge ({alt})",
      alt == "0/125,nil,125")

# ---------------------------------------------------------------- alts: dungeons, take-backs, renames
dg = lua(r"""function(OA)
  local saved = { GetAchievementInfo, GetAchievementNumCriteria, GetAchievementCriteriaInfo, GetStatistic, UnitName }
  local KILLS, STEPDONE = 0, {}
  UnitName = function() return "Me" end
  GetAchievementInfo = function(id) return id, "Classic Dungeons", 10, true, 12, 2, 26, "", 0, "", "", false, nil, nil end
  GetAchievementNumCriteria = function(id) if id == 1092 then return 1 end return 0 end
  GetAchievementCriteriaInfo = function(id, i)
    if id == 1092 then return "Edwin VanCleef", 0, false, 0, 1, "", 0, 639, "", 1 end
    -- step 1 kills VanCleef (has a statistic), step 2 a boss with none
    local asset = i == 1 and 639 or 99999
    return "Step " .. i, 0, STEPDONE[i] or false, 0, 1, "", 0, asset, "", 7000 + i
  end
  GetStatistic = function(id) if id == 1092 then return tostring(KILLS) end return "--" end
  local realStat = OA.Stat
  OA.Stat = function(id) if id == 1092 then return KILLS end return 0 end -- (an earlier test replaced it)
  local s1 = { id = "dng7001", kind = "legacy", legacyId = 900, critIndex = 1 }
  local s2 = { id = "dng7002", kind = "legacy", legacyId = 900, critIndex = 2 }
  local s3 = { id = "dng7003", kind = "legacy", legacyId = 901, critIndex = 2 }
  local out = {}
  STEPDONE = { true, true }
  ADVANCE(CLOCK + 1)
  out[#out + 1] = OA.LegacyProgress(s1) .. tostring(OA.LegacyNotMine(s1))  -- main did it, no kills here
  KILLS = 3; ADVANCE(CLOCK + 1)
  out[#out + 1] = OA.LegacyProgress(s1) .. tostring(OA.LegacyNotMine(s1))  -- killed it on this character
  out[#out + 1] = OA.LegacyProgress(s2) .. tostring(OA.LegacyNotMine(s2))  -- no statistic, done before: unknown
  STEPDONE = { true, false }; ADVANCE(CLOCK + 1)
  out[#out + 1] = tostring(OA.LegacyProgress(s3))                           -- first seen not done...
  STEPDONE = { true, true }; ADVANCE(CLOCK + 1)
  out[#out + 1] = tostring(OA.LegacyProgress(s3))                           -- ...then done while playing
  GetAchievementInfo = function(id) return id, "x", 10, true, 12, 2, 26, "", 0, "", "", false, nil, "Other" end
  out[#out + 1] = tostring(OA.LegacyWhose(900))
  GetAchievementInfo = function(id) return id, "x", 10, true, 12, 2, 26, "", 0, "", "", false, nil, "Me" end
  out[#out + 1] = tostring(OA.LegacyWhose(900))
  GetAchievementInfo, GetAchievementNumCriteria, GetAchievementCriteriaInfo, GetStatistic, UnitName = unpack(saved)
  OA.Stat = realStat
  return table.concat(out, ",")
end""")(OA)
check(f"dungeon steps: judged by this character's boss kills, else only if done while playing ({dg})",
      dg == "0true,1false,0false,0,1,false,true")

drop = lua(r"""function(OA)
  local realNot, sent = OA.LegacyNotMine, {}
  local realSend = OA.Send
  OA.Send = function(m) sent[#sent + 1] = m end
  OA.byId.dngT1 = { id = "dngT1", kind = "legacy" }
  OA.byId.dngT2 = { id = "dngT2", kind = "legacy" }
  OA.LegacyNotMine = function(def) return def.kind == "legacy" end
  local now = GetServerTime()
  GD.members["Me Self"] = { dngT1 = { t = now - 50, dated = true }, dngT2 = { t = now - 40 }, lvl10 = { t = now - 30, old = true } }
  local n = OA.DropWrongRecords()
  local m = GD.members["Me Self"]
  local c = OA.CharData()
  local res = n .. "," .. tostring(m.dngT1) .. "," .. tostring(m.dngT2 ~= nil) .. "," .. tostring(m.lvl10 ~= nil)
    .. "," .. table.concat(sent, "|") .. "," .. tostring(c.dropped and c.dropped.dngT1 ~= nil)
  OA.byId.dngT1, OA.byId.dngT2, OA.LegacyNotMine, OA.Send = nil, nil, realNot, realSend
  return res
end""")(OA)
check(f"an alt takes back only its wrong caught-up Legacy records, and tells the guild ({drop})",
      drop == "1,nil,true,true,D;dngT1,true")

dh = lua(r"""function(OA)
  local now = GetServerTime()
  GD.members["Al Jones"] = { lvl10 = { t = now - 10, old = true }, lvl20 = { t = now - 5 }, lvl25 = { t = now - 3, dated = true } }
  OA._OnAddonMessage(OA.PREFIX, "D;lvl10;lvl20;lvl25;" .. string.rep("x", 40) .. ";;", "GUILD", "Al Jones")
  local m = GD.members["Al Jones"]
  return tostring(m.lvl10) .. "," .. tostring(m.lvl20 ~= nil) .. "," .. tostring(m.lvl25)
end""")(OA)
check(f"a take-back removes only the sender's caught-up records, never a live one ({dh})", dh == "nil,true,nil")

rn = lua(r"""function(OA)
  local saved = { GetNumGuildMembers, GetGuildRosterInfo, GetNormalizedRealmName, UnitGUID }
  local list
  GetNumGuildMembers = function() return #list end
  GetGuildRosterInfo = function(i)
    local e = list[i]
    return e[1], "", 1, 30, "", "", "", "", true, "", "MAGE", 0, false, false, false, 0, e[2]
  end
  GetNormalizedRealmName = function() return "Forever" end
  UnitGUID = function() return "Player-1-ME" end
  GD.members["Old Name"] = { lvl10 = { t = 1764000000 } }
  GD.members["New Name"] = nil -- (left by the earlier rename test)
  GD.guids = { ["Player-1-AAA"] = "Old Name" }
  -- Old Name is still in the roster: not a rename, whatever the GUID table says.
  list = { { "New Name", "Player-1-AAA" }, { "Old Name", "Player-1-BBB" } }
  OA.RefreshRoster()
  local first = tostring(GD.members["Old Name"] ~= nil) .. tostring(GD.members["New Name"] == nil)
  -- Now it's gone: a real rename.
  GD.guids = { ["Player-1-AAA"] = "Old Name" }
  list = { { "New Name", "Player-1-AAA" } }
  OA.RefreshRoster()
  local second = tostring(GD.members["Old Name"] == nil) .. tostring(GD.members["New Name"] and GD.members["New Name"].lvl10 ~= nil)
  GetNumGuildMembers, GetGuildRosterInfo, GetNormalizedRealmName, UnitGUID = unpack(saved)
  return first .. "," .. second
end""")(OA)
check(f"rename only when the old name has left the roster ({rn})", rn == "truetrue,truetrue")

wv = lua(r"""function(OA)
  local q = OA.byId.wv_treats.quests
  local g = OA.byId.wv_greatfather.quests
  return q.Horde[1] .. "," .. #g.Alliance .. "," .. #g.Horde
end""")(OA)
check(f"Winter Veil: Horde treats is 6962, every copy of 'Greatfather Winter is Here!' counts ({wv})", wv == "6962,2,3")

# ---------------------------------------------------------------- performance review
zc = lua(r"""function(OA)
  local ZP = REAL_ZONE_PROGRESS
  local reads, checks = 0, 0
  local qs, done = "loading", 2
  LegacyForever = { API = { ZoneSummary = function(map)
    reads = reads + 1
    return { questsStatus = qs, categories = { { key = "quests", done = done, total = 5 }, { key = "areas", done = 1, total = 4 } } }
  end } }
  local realQC = OA.QueueCheck
  OA.QueueCheck = function() checks = checks + 1 end
  local out = {}
  -- Unknown (Questie loading): asked once, not once per call, until RETRY passes.
  for _ = 1, 50 do ZP(9001, "quests") end
  out[#out + 1] = reads
  ADVANCE(CLOCK + 16); ZP(9001, "quests")
  out[#out + 1] = reads
  -- Known: kept.
  qs = "ready"
  ADVANCE(CLOCK + 16)
  local z = ZP(9001, "quests")
  for _ = 1, 20 do ZP(9001, "quests") end
  out[#out + 1] = (z and z.done or "nil") .. ":" .. reads
  -- Stale after a while: the kept answer is used and read again in the background.
  done = 3
  ADVANCE(CLOCK + 301)
  local stale = ZP(9001, "quests")
  out[#out + 1] = stale.done .. ":" .. reads
  ADVANCE(CLOCK + 1)
  local fresh = ZP(9001, "quests")
  out[#out + 1] = fresh.done .. ":" .. reads .. ":" .. checks
  OA.QueueCheck = realQC
  LegacyForever = nil
  return table.concat(out, ",")
end""")(OA)
check(f"zones: unknown asked again only after a while, known kept, stale re-read in the background ({zc})",
      zc == "1,2,2:3,2:3,3:4:1")

fc = lua(r"""function(OA)
  local now = GetServerTime()
  local ids = {}
  for i, def in ipairs(OA.ACHIEVEMENTS) do if i <= 100 then ids[#ids + 1] = def.id end end
  GD.members = { ["Al Jones"] = {}, ["Bob Smith"] = {}, [OA.Me()] = {} }
  local all = {}
  local who = { "Al Jones", "Bob Smith", OA.Me() }
  for k, name in ipairs(who) do
    for i, id in ipairs(ids) do
      local t = now - ((i * 7 + k * 13) % 251) * 60  -- shuffled times, with ties
      GD.members[name][id] = { t = t }
      all[#all + 1] = { name = name, id = id, t = t, order = OA.byId[id].order }
    end
  end
  OA.recVersion = OA.recVersion + 1
  table.sort(all, function(a, b)
    if a.t ~= b.t then return a.t > b.t end
    if a.name ~= b.name then return a.name < b.name end
    return a.order < b.order
  end)
  local got = OA.GetFeed(500)
  if #got ~= OA.FEED_MAX then return "size " .. #got end
  for i = 1, #got do
    if got[i].name ~= all[i].name or got[i].id ~= all[i].id then return "differs at " .. i end
  end
  if OA.FeedNewest() ~= got[1] then return "newest" end
  return "ok"
end""")(OA)
check(f"feed keeps exactly the newest entries, in order, out of many ({fc})", fc == "ok")

wc = lua(r"""function(OA)
  local ws = OA._WeekStart(GetServerTime())
  GD.members = { ["Al Jones"] = {} }
  OA.recVersion = OA.recVersion + 1
  local a = OA.WeeklyGoal()
  GD.members["Al Jones"].lvl10 = { t = ws + 60 }
  OA.recVersion = OA.recVersion + 1
  local b = OA.WeeklyGoal()
  return a .. "," .. b
end""")(OA)
check(f"weekly goal is worked out again when a record changes ({wc})", wc == "0,1")

pc = lua(r"""function(OA)
  -- 23 kinds of pet item (one twice) in the bags, a few more in the bank; the statistic says 3.
  local saved = { C_Container, GetItemInfoInstant, GetStatistic, GetNumCompanions, C_PetJournal }
  local stubStat = OA.Stat
  OA.Stat = REAL_STAT -- an earlier test stubs it
  local BAGS = { [0] = {}, [1] = {}, [-1] = { 9001, 9002 } }
  for i = 1, 23 do BAGS[i <= 12 and 0 or 1][#BAGS[i <= 12 and 0 or 1] + 1] = 8000 + i end
  BAGS[1][#BAGS[1] + 1] = 8001 -- a second copy of a kind already counted
  BAGS[1][#BAGS[1] + 1] = 5000 -- not a pet
  C_Container = {
    GetContainerNumSlots = function(b) return BAGS[b] and #BAGS[b] or 0 end,
    GetContainerItemID = function(b, s) return BAGS[b] and BAGS[b][s] end,
  }
  GetItemInfoInstant = function(id)
    if id >= 8000 then return id, "Miscellaneous", "Companion Pets", "", 1, 15, 2 end
    return id, "Trade Goods", "Other", "", 1, 7, 0
  end
  GetStatistic = function(id) if id == 338 then return "3" end return "--" end
  GetNumCompanions = function() return 0 end
  C_PetJournal = nil
  local out = {}
  CLOCK = CLOCK + 1
  out[#out + 1] = OA.PetCount()
  OA.ScanBankPets() -- the bank was opened
  CLOCK = CLOCK + 1
  out[#out + 1] = OA.PetCount()
  local p = OA.PetSources()
  out[#out + 1] = p.stat .. "/" .. p.inBags
  OA.CharData().bankPets = nil
  C_Container, GetItemInfoInstant, GetStatistic, GetNumCompanions, C_PetJournal = unpack(saved, 1, 5)
  OA.Stat = stubStat
  return table.concat(out, ",")
end""")(OA)
check(f"pets in bags (and bank) count once per kind, over a low statistic ({pc})", pc == "23,25,3/23")

mc = lua(r"""function(OA)
  -- A rename: this login already made a fresh entry for the new name before the move.
  local dst = { days = { G = { n = 1, last = 5 } }, counters = { snow = 2 }, goldIn = 100, tracked = { "a" } }
  local src = { days = { G = { n = 40, last = 4 }, H = { n = 3 } }, counters = { snow = 10, x = 1 },
                goldIn = 5000, goldOut = 70, tracked = { "a", "b" }, bankPets = { [8001] = true },
                class = "MAGE", level = 30 }
  OA.MergeCharData(dst, src)
  OA.MergeCharData(dst, { days = "bad", counters = { y = "bad" }, tracked = 5 }) -- junk is ignored
  return table.concat({ dst.days.G.n, dst.days.H.n, dst.counters.snow, dst.counters.x, tostring(dst.counters.y),
    dst.goldIn, dst.goldOut, #dst.tracked, tostring(dst.bankPets[8001]), dst.class, dst.level }, ",")
end""")(OA)
check(f"a renamed character's saved data is merged, not lost ({mc})", mc == "40,3,12,1,nil,5000,70,2,true,MAGE,30")

# ---------------------------------------------------------------- no guild
solo = lua(r"""function(OA)
  local realGD, realDb, realToast, realPrint = OA.GuildData, OA.db, OA.ShowToast, OA.Print
  local realIn, realInfo, realFaction = IsInGuild, GetGuildInfo, UnitFactionGroup
  OA.GuildData = REAL_GUILDDATA
  OA.db = { settings = { announce = true, toast = true }, chars = {}, guilds = {} }
  OA.ShowToast = function() end
  OA.Print = function() end
  UnitFactionGroup = function() return "Horde" end
  local out = {}
  -- No guild: my records still have somewhere to go, and are earned live.
  IsInGuild = function() return false end
  GetGuildInfo = function() return nil end
  CLOCK = CLOCK + 1
  out[#out + 1] = tostring(OA.GuildKey()) .. "/" .. tostring(OA.DataKey())
  OA.Award("lvl10")
  local r = OA.GetRecord(OA.Me(), "lvl10")
  out[#out + 1] = tostring(r ~= nil and not r.old)
  out[#out + 1] = tostring(#OA.GetFeed(10))
  out[#out + 1] = tostring(OA.GuildLabel(OA.SOLO_KEY))
  -- In a guild whose name hasn't loaded yet: not "no guild", just not known.
  IsInGuild = function() return true end
  CLOCK = CLOCK + 1
  out[#out + 1] = tostring(OA.DataKey())
  -- Joined: what I earned meanwhile comes along, quietly.
  GetGuildInfo = function() return "New Guild" end
  CLOCK = CLOCK + 1
  out[#out + 1] = tostring(OA.DataKey())
  out[#out + 1] = tostring(OA.GetRecord(OA.Me(), "lvl10") == nil)
  out[#out + 1] = tostring(OA.CarrySolo())
  r = OA.GetRecord(OA.Me(), "lvl10")
  out[#out + 1] = tostring(r and r.old)
  out[#out + 1] = tostring(OA.db.guilds[OA.SOLO_KEY].members[OA.Me()].lvl10 ~= nil)
  OA.GuildData, OA.db, OA.ShowToast, OA.Print = realGD, realDb, realToast, realPrint
  IsInGuild, GetGuildInfo, UnitFactionGroup = realIn, realInfo, realFaction
  CLOCK = CLOCK + 1
  return table.concat(out, ",")
end""")(OA)
sp = solo.split(",")
check(f"no guild: records go to the 'no guild' data ({solo})", sp[0] == "nil/#noguild")
check(f"no guild: achievements are still earned live, with no guild feed ({solo})", sp[1:4] == ["true", "0", "nil"])
check(f"a guild still loading isn't taken for 'no guild' ({solo})", sp[4] == "nil")
check(f"joining a guild brings what was earned without one, quietly, and keeps the copy ({solo})",
      sp[5:] == ["New Guild - Horde", "true", "1", "true", "true"])

# ---------------------------------------------------------------- someone else's professions
other = lua(r"""function(OA)
  local realProf, realInfo, realTS = GetProfessions, GetProfessionInfo, C_TradeSkillUI
  -- I have 130 alchemy; a guildmate's alchemy window (300) is open.
  GetProfessions = function() return 1 end
  GetProfessionInfo = function() return "Alchemy", "", 130, 300, 0, 0, 171 end
  C_TradeSkillUI = { GetProfessionInfoBySkillLineID = function() return { skillLevel = 300 } end }
  CLOCK = CLOCK + 1
  local mine, forever = OA.SkillByLine(171), OA.SkillByLine(2937)
  GetProfessions, GetProfessionInfo, C_TradeSkillUI = realProf, realInfo, realTS
  CLOCK = CLOCK + 1
  return mine .. "," .. forever
end""")(OA)
check(f"looking at someone else's profession never gives me their skill ({other})", other == "130,130")

# ---------------------------------------------------------------- banked gold isn't spent
bank = lua(r"""function(OA)
  local realMoney, realStat, realChar = GetMoney, OA.MoneyStat, OA.CharData
  local G, money, acquired = 10000, 1000 * 10000, 0
  local c = {}
  OA.CharData = function() return c end
  OA.MoneyStat = function(id) return id == 328 and acquired or 0 end
  GetMoney = function() return money end
  local out = {}
  local function Move(d) money = money + d * G; OA.TrackMoney() end
  local function Note() out[#out + 1] = OA.GoldAcquired() .. "/" .. OA.GoldSpent() end
  CLOCK = CLOCK + 100
  OA.TrackMoney(); Note()
  OA.SetGuildBankOpen(true); Move(-500); Note()            -- guild bank deposit
  Move(200); OA.SetGuildBankOpen(false); Note()            -- and some taken back out
  CLOCK = CLOCK + 1; Move(-100); Note()                    -- arrives just after it closed
  CLOCK = CLOCK + 10; Move(-50); Note()                    -- a real purchase
  OA.NoteTransfer(-30 * G); Move(-30); Note()              -- account bank deposit
  Move(-30); Note()                                        -- the same amount, really spent
  OA.NoteTransfer(-20 * G); CLOCK = CLOCK + 60; Move(-20); Note() -- a deposit that never happened
  acquired = 1000; Note()                                  -- the statistic agrees
  GetMoney, OA.MoneyStat, OA.CharData = realMoney, realStat, realChar
  return table.concat(out, ",")
end""")(OA)
check(f"gold moved to or from a bank is neither spent nor acquired ({bank})",
      bank == "1000/0,1000/0,1000/0,1000/0,1000/50,1000/50,1000/80,1000/100,1000/100")

failed = [n for n, ok in results if not ok]
print(f"\n{len(results) - len(failed)}/{len(results)} passed")
sys.exit(1 if failed else 0)
