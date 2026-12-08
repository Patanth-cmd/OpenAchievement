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
sys.exit(0 if ok else 1)
