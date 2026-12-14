"""End-to-end tests (run: python -I tests/test_events.py OpenAchievement).

Logs a character in with a stubbed game, fires real game events at the addon and checks what
it records: someone else's profession window, gold moved to a bank, a moment without a guild.
"""
import sys, pathlib
from lupa import lua51 as L

addon = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else "OpenAchievement")
# The same game stubs as test_rules.py.
src = (pathlib.Path(__file__).parent / "test_rules.py").read_text(encoding="utf-8")
start = src.index("rt.execute(r'''") + len("rt.execute(r'''")
rt = L.LuaRuntime()
rt.execute(src[start:src.index("''')", start)])
rt.execute(r'''
FRAMES, HOOKS = {}, {}
CreateFrame = function()
  local f = setmetatable({}, { __index = function() return function() end end })
  rawset(f, "SetScript", function(_, what, fn) if what == "OnEvent" then FRAMES[#FRAMES + 1] = fn end end)
  return f
end
function FIRE(...) for _, fn in ipairs(FRAMES) do fn(nil, ...) end end
hooksecurefunc = function(tbl, name, fn)
  local old = tbl[name]
  tbl[name] = function(...) old(...); fn(...) end
end
G = 10000
MONEY, GUILD, LEVEL, RANK, THEIRS = 1000 * G, true, 20, 80, nil
GetMoney = function() return MONEY end
GetStatistic = function() return "--" end
IsInGuild = function() return GUILD end
GetGuildInfo = function() if GUILD then return "Guild", "Rank", 3 end end
UnitFactionGroup = function() return "Horde" end
IsLoggedIn = function() return true end
InCombatLockdown = function() return false end
UnitAffectingCombat = InCombatLockdown
UnitLevel = function() return LEVEL end
UnitClass = function() return "Mage", "MAGE", 8 end
UnitFullName = function() return "Me", "Self" end
UnitGUID = function() return "P1" end
GetNumGuildMembers = function() return 0 end
GetPVPLifetimeStats = function() return 0 end
GetNumFactions = function() return 0 end
GetFactionInfoByID = function() end
GetNumCompanions = function() return 0 end
GetNumSkillLines = function() return 0 end
C_PetJournal, C_Traits, LegacyForever, ChatThrottleLib = false, false, false, false
C_Container = { GetContainerNumSlots = function() return 0 end }
C_QuestLog = { IsQuestFlaggedCompleted = function() return false end }
GetCategoryList = function() return {} end
GetProfessions = function() return 1 end
GetProfessionInfo = function() return "Cooking", "", RANK, 300, 0, 0, 185 end
C_TradeSkillUI = { GetProfessionInfoBySkillLineID = function() return { skillLevel = THEIRS or RANK } end }
C_ChatInfo = { SendAddonMessage = function() return 0 end, RegisterAddonMessagePrefix = function() end }
DepositGuildBankMoney = function() end
WithdrawGuildBankMoney = function() end
C_Bank = { DepositMoney = function() end, WithdrawMoney = function() end }
OpenAchievementDB = { settings = { toast = false, feedShown = false } }
CHAT = {}
print = function(...) CHAT[#CHAT + 1] = tostring((...)) end
''')
OA = rt.eval("{}")
load = rt.eval("""function(src, name, OA)
  local f, err = loadstring(src, name)
  if not f then return err end
  local ok, e = pcall(f, "OpenAchievement", OA)
  if not ok then return tostring(e) end
end""")
toc = next(addon.glob("*.toc")).read_text(encoding="utf-8").splitlines()
for name in (l.strip() for l in toc):
    if name.endswith(".lua") and name not in ("UI.lua", "Options.lua", "MinimapButton.lua", "ChatLinks.lua"):
        err = load((addon / name).read_text(encoding="utf-8"), "@" + name, OA)
        if err:
            print(name, err); sys.exit(1)
rt.globals().OA = OA
rt.execute(r'''
EARNED = {}
local real = OA.OnEarned
OA.OnEarned = function(id, opts)
  if not (opts and opts.silent) then EARNED[#EARNED + 1] = id end
  return real(id, opts)
end
function HAS(id) return OA.GetRecord(OA.Me(), id) ~= nil end
function SPENT() return OA.GoldSpent() end
function PAY(gold) MONEY = MONEY - gold * G; FIRE("PLAYER_MONEY"); ADVANCE(CLOCK + 20) end
FIRE("ADDON_LOADED", "OpenAchievement")
FIRE("PLAYER_LOGIN")
ADVANCE(CLOCK + 30)
''')

results = []
def check(name, cond):
    results.append(bool(cond))
    print(("PASS " if cond else "FAIL ") + name)
do, ev = rt.execute, rt.eval

check("logged in", ev("OA.DataKey()") == "Guild - Horde" and ev("HAS('lvl10')"))

# Someone else's profession window.
do("THEIRS = 300; FIRE('TRADE_SKILL_SHOW'); ADVANCE(CLOCK + 20)")
check("someone else's profession window earns me nothing", not ev("HAS('cook150')") and not ev("HAS('cook300')"))
do("THEIRS = nil; RANK = 150; FIRE('SKILL_LINES_CHANGED'); ADVANCE(CLOCK + 20)")
check("my own skill still does", ev("HAS('cook150')") and not ev("HAS('cook300')"))

# Banks.
do("FIRE('PLAYER_INTERACTION_MANAGER_FRAME_SHOW', 10); PAY(200); FIRE('PLAYER_INTERACTION_MANAGER_FRAME_HIDE', 10)")
check("guild bank deposit isn't spending", ev("SPENT()") == 0 and not ev("HAS('spend10')"))
do("ADVANCE(CLOCK + 20); DepositGuildBankMoney(100 * G); PAY(100)")
check("deposit seen by its call alone isn't either", ev("SPENT()") == 0)
do("WithdrawGuildBankMoney(50 * G); PAY(-50); C_Bank.WithdrawMoney(2, 25 * G); PAY(-25)")
check("withdrawals aren't acquired", ev("OA.GoldAcquired()") == 1000)
do("C_Bank.DepositMoney(2, 40 * G); PAY(40)")
check("account bank deposit isn't spending", ev("SPENT()") == 0)
do("FIRE('PLAYER_INTERACTION_MANAGER_FRAME_SHOW', 5); PAY(12)")
check("a real purchase is", ev("SPENT()") == 12 and ev("HAS('spend10')"))

# Professions: the clean-up of another character's Legacy challenges runs once, so what was
# earned with a profession unlearned later stays.
do("""OA.byId.lgcX = { id = "lgcX", name = "X", points = 10, kind = "legacy", skillLine = 171, skillReq = 125 }
function GIVE() OA.GuildData().members[OA.Me()].lgcX = { t = NOW - 9, old = true }; ADVANCE(CLOCK + 1) end
OA.CharData().profsCleaned = nil
GIVE(); FIRST = OA.DropWrongRecords()""")
check("another character's profession challenge is still cleaned up", ev("FIRST") == 1 and not ev("HAS('lgcX')"))
do("GIVE(); SECOND = OA.DropWrongRecords()")
check("an unlearned profession keeps its achievement", ev("SECOND") == 0 and ev("HAS('lgcX')"))

# The game says "no guild" for a moment, with a check waiting.
do("""EARNED, CHAT = {}, {}
FIRE('PLAYER_ENTERING_WORLD'); GUILD = false; FIRE('PLAYER_GUILD_UPDATE'); ADVANCE(CLOCK + 4)
GUILD = true; FIRE('PLAYER_GUILD_UPDATE'); ADVANCE(CLOCK + 30)""")
check("a moment without a guild announces nothing again",
      ev("#EARNED") == 0 and ev("#CHAT") == 0 and ev("OA.db.guilds['#noguild']") is None)
do("LEVEL = 25; FIRE('PLAYER_LEVEL_UP', 25); ADVANCE(CLOCK + 20)")
check("and new achievements are still earned after it", ev("HAS('lvl25')") or ev("HAS('lvl20')"))
do("GUILD = false; FIRE('PLAYER_GUILD_UPDATE'); ADVANCE(CLOCK + 30)")
check("really leaving moves to the no-guild data", ev("OA.DataKey()") == "#noguild" and ev("HAS('lvl10')"))

print(f"\n{sum(results)}/{len(results)} passed")
sys.exit(0 if all(results) else 1)
