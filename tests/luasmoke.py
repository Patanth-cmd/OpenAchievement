import sys, pathlib
from lupa import lua51 as L

addon = pathlib.Path(sys.argv[1])
toc = next(addon.glob("*.toc")).read_text(encoding="utf-8").splitlines()
files = [l.strip() for l in toc if l.strip().endswith(".lua")]

rt = L.LuaRuntime()
# A stand-in for the game: any unknown global or field is a "stub" that can be called,
# indexed and assigned to, so loading only fails on real mistakes in the addon's own code.
rt.execute(r'''
local stubmt = {}
local function new() return setmetatable({}, stubmt) end
stubmt.__index = function(t, k) local v = new(); rawset(t, k, v); return v end
stubmt.__call = function() return new() end
STUB = new
GetBuildInfo = function() return "1.60.1", "70888", "Dec 2026", 16001 end
GetTime = function() return 100 end
GetServerTime = function() return 1765000000 end
time = os.time; date = os.date
wipe = function(t) for k in pairs(t) do t[k] = nil end return t end
tinsert = table.insert
hooksecurefunc = function() end
C_Timer = { After = function() end }
C_Map = { GetMapInfo = function(id) return { name = "Map" .. id } end }
CreateFrame = function() return new() end
ChatFrame_AddMessageEventFilter = function() end
StaticPopupDialogs = {}
UISpecialFrames = {}
SlashCmdList = {}
UnitName = function() return "Tester", "Smith" end
setmetatable(_G, { __index = function(t, k) return new() end })
''')

PK = rt.eval("{}")
loader = rt.eval("""function(src, name, PK)
  local f, err = loadstring(src, name)
  if not f then return "compile: " .. err end
  local ok, e = pcall(f, "OpenAchievement", PK)
  if not ok then return "load: " .. tostring(e) end
end""")
ok = True
for name in files:
    err = loader((addon / name).read_text(encoding="utf-8"), "@" + name, PK)
    print(name, "loads OK" if err is None else err)
    ok = ok and err is None

# A few sanity checks on what got built.
print(rt.eval("""function(PK)
  local n, kinds, missing = 0, {}, {}
  for _, def in ipairs(PK.ACHIEVEMENTS) do
    n = n + 1
    if not PK.PROGRESS[def.kind] and def.kind ~= "chat" and def.kind ~= "guildgroup" and def.kind ~= "boss" then
      missing[#missing+1] = def.id .. "(" .. def.kind .. ")"
    end
  end
  local dup = 0
  local seen = {}
  for _, def in ipairs(PK.ACHIEVEMENTS) do if seen[def.id] then dup = dup + 1 end seen[def.id] = true end
  return ("%d achievements, %d duplicate ids, kinds without progress: %s"):format(n, dup, table.concat(missing, " "))
end""")(PK))
# Draw every page once with stub frames, so a mistake in page code shows up here and not
# in the game. Frame methods are stubs; numbers the pages compute with are given real values.
render = rt.eval(r"""function(PK)
  local stubmt = getmetatable(STUB())
  stubmt.__index = function(t, k)
    if k == "GetWidth" or k == "GetHeight" or k == "GetScale" or k == "GetEffectiveScale"
       or k == "GetVerticalScroll" or k == "GetStringWidth" or k == "GetLeft" or k == "GetTop"
       or k == "GetFrameLevel" or k == "GetRight" or k == "GetBottom" or k == "GetVerticalScrollRange" then
      return function() return 100 end
    end
    if k == "GetText" then return function() return "" end end
    if k == "IsShown" or k == "IsVisible" then return function() return true end end
    local v = STUB(); rawset(t, k, v); return v
  end
  local GD = { members = {}, recruits = {}, feed = {}, classes = {} }
  PK.GuildData = function() return GD end
  PK.Me = function() return "Tester Smith" end
  PK.db = { settings = {}, chars = {}, guilds = {} }
  -- An alt in another guild, and one not seen since before the Characters page.
  PK.db.guilds["Other Guild - Horde"] = { members = { ["Alt Smith"] = { lvl10 = { t = 1764990000 } } }, classes = {} }
  PK.db.chars["Alt Smith"] = { class = "MAGE", level = 12, guild = "Other Guild - Horde" }
  PK.db.chars["Old Smith"] = {}
  PK.db.chars["Tester Smith"] = {}
  PK.GuildKey = function() return "Test Guild - Alliance" end
  PK.CharData = function() return { } end
  PK.Progress = function(def) return 1, 3 end
  GD.members["Tester Smith"] = { lvl10 = { t = 1764990000 }, cook300 = { t = 1764990000 } }
  GD.members["Al Jones"] = { lvl10 = { t = 1764990000 } }
  PK.roster["Al Jones"] = { rank = 3, class = "MAGE", level = 30, online = true }
  RAID_CLASS_COLORS = { MAGE = { r = 0.4, g = 0.8, b = 1 } }
  GetServerTime = function() return 1765000000 end
  UnitLevel = function() return 20 end
  local reached = {}
  for _, fn in ipairs({ "AlmostThere", "WeeklyGoal", "Compare", "StillNeeds", "TitleFor" }) do
    local real = PK[fn]
    PK[fn] = function(...) reached[fn] = true; return real(...) end
  end
  local errs = {}
  local function try(label, f)
    local ok, e = pcall(f)
    if not ok then errs[#errs + 1] = label .. ": " .. tostring(e) end
  end
  try("open", function() PK.ToggleUI() end)
  local keys = { "summary", "chars", "board", "stats", "recruitment", "legacy" }
  for _, cat in ipairs({ "Leveling", "Feats", "Holidays", "Raids" }) do keys[#keys + 1] = "cat:" .. cat end
  for _, k in ipairs(keys) do try(k, function() PK.OpenTo(k) end) end
  -- The Legacy page with some groups (collapsible headings), one of ours (Professions).
  local realOverview = PK.LegacyOverview
  PK.LegacyOverview = function()
    local function E(id, done) return { id = id, name = "Ch" .. id, desc = "", icon = 134400, points = 10,
      completed = done, critTotal = 2, critDone = done and 2 or 0 } end
    return { earned = 20, total = 60, done = 2, count = 6, order = { "Dungeons", "Raids", "Tradeskills" },
      groups = {
        Dungeons = { name = "Dungeons", earned = 10, total = 30, list = { E(1, true), E(2, false), E(3, false) } },
        Raids = { name = "Raids", earned = 0, total = 10, list = { E(4, false) } },
        Tradeskills = { name = "Tradeskills", earned = 10, total = 20, category = "Professions", list = { E(5, true), E(6, false) } },
      } }
  end
  try("legacy groups", function() PK.OpenTo("legacy") end)
  PK.LegacyOverview = realOverview
  try("tooltip", function() PK.AchTooltip(STUB(), PK.byId.onyxia, nil) end)
  try("tooltip other", function() PK.AchTooltip(STUB(), PK.byId.lvl10, GD.members["Al Jones"].lvl10) end)
  try("other member", function() PK.ViewMember("Al Jones") end)
  try("characters", function()
    local list = PK.MyCharacters()
    assert(#list == 3 and list[1].me, "my characters first")
    local alt
    for _, e in ipairs(list) do if e.name == "Alt Smith" then alt = e end end
    assert(alt and alt.n == 1 and alt.guild == "Other Guild - Horde", "alt's records from its own guild")
    assert(PK.GuildLabel(alt.guild) == "Other Guild", "guild label")
    PK.HideCharacter("Old Smith")
    assert(#PK.MyCharacters() == 2, "hidden character left out")
    PK.HideCharacter("Tester Smith")
    assert(#PK.MyCharacters() == 2, "can't hide myself")
  end)
  try("options", function() PK.OpenOptions() end)
  try("verify", function() PK.Verify() end)
  try("drop check", function() PK.DropWrongRecords() end)
  try("report", function() local l = PK.ReportLine(); assert(type(l) == "string" and #l < 255, "report line") end)
  for _, fn in ipairs({ "AlmostThere", "WeeklyGoal", "StillNeeds", "TitleFor" }) do
    if not reached[fn] then errs[#errs + 1] = "never drawn: " .. fn end
  end
  return table.concat(errs, "\n")
end""")
errs = render(PK)
print("pages draw OK" if not errs else "page errors:\n" + errs)
ok = ok and not errs
sys.exit(0 if ok else 1)
