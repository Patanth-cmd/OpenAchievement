local _, OA = ...

-------------------------------------------------------------------------------
-- SETTINGS
-------------------------------------------------------------------------------
OA.CONFIG = {
    -- Guild ranks that count as officers for the recruitment log (they can log anyone's
    -- recruits and remove entries). 0 = Guild Master, 1 = the rank below it, and so on.
    -- Everyone in the guild should run the same value.
    officerMaxRank = 1,

    -- Recruitment: recruits the guild aims for each month (Recruiter of the Month unlocks
    -- once it's passed), and how long after you invite someone their joining still counts.
    recruitGoal = 25,
    recruitWindowMinutes = 30,

    -- WoW: Forever's Legacy challenges turned into achievements, by the group name the game's
    -- Legacy window shows. perStep = one achievement per step of the challenge (plus one for
    -- finishing it); otherwise one achievement per challenge. The Legacy page then points to
    -- these categories instead of listing the same challenges again.
    -- Only groups the game can credit to one character belong here: professions are read from
    -- the character's own skill. Dungeon challenges are account-wide and the game can't say
    -- which character ran them (alts were credited with their main's runs), so they stay on
    -- the Legacy page, like the raid challenges.
    legacyCategories = {
        { group = "Tradeskills", category = "Professions", points = 10 },
    },
    -- Single Legacy challenges (by achievement id) that one of our categories already covers:
    -- the Legacy page shows a link to the category instead of the challenge.
    -- 62382 / 64015: the zone exploration challenge (fed by the game's "Explore <zone>").
    legacyMirrors = { [62382] = "Exploration", [64015] = "Exploration" },
}

-------------------------------------------------------------------------------
-- ACHIEVEMENTS
--
-- To add one, copy a line and change it. Rules:
--   id       unique, short, letters/numbers/underscore only. NEVER rename an id
--            once people have earned it, or they lose it.
--   icon     any icon name from Interface\Icons (no path needed).
--   kind     what unlocks it (progress from before the addon was installed counts wherever
--            the game keeps a record of it):
--              level       reach character level <target>
--              goldin      acquire <target> gold in total over the character's life
--              goldout     spend <target> gold in total
--              hk          get <target> honorable kills (lifetime)
--              repcount    reach <standing> (6 Honored, 7 Revered, 8 Exalted) with <target> factions
--              repall      reach <standing> with every faction id in <factions> (or a per-side list)
--              zonequests / zonecount / lore         zone quests   (made below the list,
--              zoneexplore / explorecount / explorer  zone exploration   read in Zones.lua)
--              days        log in on <target> different days while in the guild
--              bosscount   kill <target> dungeon/raid bosses (the game's boss statistics)
--              boss        kill the boss named <boss> (English name); <stat> = the game's
--                          kill statistic for it, so earlier kills count too
--              guildgroup  kill any boss with <target> guild members in the group (you included)
--              skill       reach <target> in the profession with skill line <skillLine>
--                          (its English <skillName> is checked too)
--              stat        the game statistic <stat> (an id, or a list summed) reaches <target>
--              mounts      have <target> mounts ("Mounts owned" statistic)
--              pets        have <target> pets (the most of: "Vanity pets owned" statistic,
--                          companions, pet journal, kinds of pet items in bags and bank)
--              recruits    recruit <target> people (see the Recruitment page)
--              chat        say <phrase> in guild chat (the whole message, any capitals)
--            and, made at runtime from the Legacy pane (Legacy.lua): legacy
--   secret   true = shown as "???" until earned
--
-- Every achievement counts something different: nothing here repeats a Legacy challenge
-- that legacyCategories already turns into achievements.
-- Every guild member must use the same version of this file, so share the whole
-- OpenAchievement folder when you change it.
-------------------------------------------------------------------------------
-- The game's boss-kill statistics: each dungeon's final boss (as Forever counts them) and the
-- raid bosses it keeps a statistic for. "bosscount" achievements add these up.
OA.BOSS_STATS = {
    15027, 15028, 1092, 15029, 63570, 6137, 6139, 6140, 6141, 1093, 6786, 6142, 1094,
    6143, 6144, 1095, 6146, 6145, 1096, 15030, 1097,
    63571, 63572, 63589, 63573, 63574, 63590, 63592, 63593, 63575,   -- Forever's own dungeons
    1098, 63580, 63581,                                              -- Onyxia, The Wild King, Sonya Darkhallow
}

OA.ACHIEVEMENTS = {
    -- Leveling
    { id = "lvl10",  category = "Leveling", name = "Squire of the Realm", desc = "Reach level 10.", points = 5,  icon = "INV_Sword_04",    kind = "level", target = 10 },
    { id = "lvl20",  category = "Leveling", name = "Knight of the Realm", desc = "Reach level 20.", points = 5,  icon = "INV_Shield_06",   kind = "level", target = 20 },
    { id = "lvl25",  category = "Leveling", name = "Sworn Blade",           desc = "Reach level 25.", points = 5,  icon = "INV_Sword_39",    kind = "level", target = 25 },
    { id = "lvl40",  category = "Leveling", name = "Swift Rider",          desc = "Reach level 40.", points = 10, icon = "Ability_Mount_RidingHorse", kind = "level", target = 40 },
    { id = "lvl45",  category = "Leveling", name = "Banneret of the Realm", desc = "Reach level 45.", points = 10, icon = "INV_Shield_05", kind = "level", target = 45 },
    { id = "lvl60",  category = "Leveling", name = "Royal Champion",        desc = "Reach level 60.", points = 20, icon = "INV_Helmet_08",   kind = "level", target = 60 },

    -- Loyalty
    { id = "days7",     category = "Loyalty", name = "Loyal Subject",         desc = "Log in on 7 different days as a member of the guild.",   points = 5,  icon = "INV_Misc_PocketWatch_01", kind = "days", target = 7 },
    { id = "days30",    category = "Loyalty", name = "Sworn Vassal",          desc = "Log in on 30 different days as a member of the guild.",  points = 10, icon = "INV_Misc_PocketWatch_01", kind = "days", target = 30 },
    { id = "days100",   category = "Loyalty", name = "Pillar of the Guild", desc = "Log in on 100 different days as a member of the guild.", points = 25, icon = "INV_Misc_PocketWatch_01", kind = "days", target = 100 },
    { id = "recruit1",  category = "Loyalty", name = "Herald of the Guild", desc = "Recruit someone into the guild.",   points = 5,  icon = "Ability_Warrior_BattleShout", kind = "recruits", target = 1 },
    { id = "recruit5",  category = "Loyalty", name = "Banner Bearer",         desc = "Recruit 5 people into the guild.",  points = 10, icon = "INV_BannerPVP_02",            kind = "recruits", target = 5 },
    { id = "recruit25", category = "Loyalty", name = "Voice of the Guild",  desc = "Recruit 25 people into the guild.", points = 25, icon = "Spell_Holy_DivineSpirit",     kind = "recruits", target = 25 },

    -- Wealth: gold that has come in over the character's life (not what's held now), and gold
    -- that has gone out (spent at vendors, trainers, repairs, the auction house, mail...).
    { id = "gold100",   category = "Wealth", group = "Gold Acquired", name = "Royal Treasury",       desc = "Acquire 100 gold over your adventures.",    points = 10, icon = "INV_Misc_Coin_02", kind = "goldin",  target = 100 },
    { id = "gold500",   category = "Wealth", group = "Gold Acquired", name = "Coffers of the Crown", desc = "Acquire 500 gold over your adventures.",    points = 15, icon = "INV_Misc_Coin_03", kind = "goldin",  target = 500 },
    { id = "gold1000",  category = "Wealth", group = "Gold Acquired", name = "A Tidy Fortune",       desc = "Acquire 1,000 gold over your adventures.",  points = 20, icon = "INV_Misc_Coin_01", kind = "goldin",  target = 1000 },
    { id = "gold5000",  category = "Wealth", group = "Gold Acquired", name = "Midas Touch", desc = "Acquire 5,000 gold over your adventures.",  points = 30, icon = "INV_Misc_Coin_04", kind = "goldin",  target = 5000 },
    { id = "spend10",   category = "Wealth", group = "Gold Spent",    name = "Coin Tosser",          desc = "Spend 10 gold.",     points = 5,  icon = "INV_Misc_Coin_05", kind = "goldout", target = 10 },
    { id = "spend100",  category = "Wealth", group = "Gold Spent",    name = "Patron of the Markets", desc = "Spend 100 gold.",   points = 10, icon = "INV_Misc_Bag_10",  kind = "goldout", target = 100 },
    { id = "spend500",  category = "Wealth", group = "Gold Spent",    name = "Generous Purse",       desc = "Spend 500 gold.",    points = 15, icon = "INV_Misc_Bag_11",  kind = "goldout", target = 500 },
    { id = "spend1000", category = "Wealth", group = "Gold Spent",    name = "Lavish Lord",          desc = "Spend 1,000 gold.",  points = 20, icon = "INV_Misc_Bag_17",  kind = "goldout", target = 1000 },
    { id = "spend5000", category = "Wealth", group = "Gold Spent",    name = "Royal Extravagance",   desc = "Spend 5,000 gold.",  points = 30, icon = "INV_Crown_01",     kind = "goldout", target = 5000 },

    -- Secondary professions (shown in Professions, above the Legacy pane's profession challenges)
    { id = "cook150",  category = "Professions", group = "Secondary Professions", name = "Hearth Cook",                 desc = "Reach 150 skill in Cooking.",   points = 5, icon = "INV_Misc_Food_15",           kind = "skill", skillLine = 185, skillName = "Cooking",   target = 150 },
    { id = "cook225",  category = "Professions", group = "Secondary Professions", name = "Royal Chef",                   desc = "Reach 225 skill in Cooking.",   points = 5, icon = "INV_Misc_Food_15",           kind = "skill", skillLine = 185, skillName = "Cooking",   target = 225 },
    { id = "cook300",  category = "Professions", group = "Secondary Professions", name = "Master of the Royal Kitchen",  desc = "Reach 300 skill in Cooking.",   points = 5, icon = "INV_Misc_Food_15",           kind = "skill", skillLine = 185, skillName = "Cooking",   target = 300 },
    { id = "fish150",  category = "Professions", group = "Secondary Professions", name = "Bait Dangler",                 desc = "Reach 150 skill in Fishing.",   points = 5, icon = "Trade_Fishing",              kind = "skill", skillLine = 356, skillName = "Fishing",   target = 150 },
    { id = "fish225",  category = "Professions", group = "Secondary Professions", name = "Royal Angler",                 desc = "Reach 225 skill in Fishing.",   points = 5, icon = "Trade_Fishing",              kind = "skill", skillLine = 356, skillName = "Fishing",   target = 225 },
    { id = "fish300",  category = "Professions", group = "Secondary Professions", name = "Master Angler", desc = "Reach 300 skill in Fishing.",   points = 5, icon = "Trade_Fishing",              kind = "skill", skillLine = 356, skillName = "Fishing",   target = 300 },
    { id = "aid150",   category = "Professions", group = "Secondary Professions", name = "Field Medic",                  desc = "Reach 150 skill in First Aid.", points = 5, icon = "Spell_Holy_SealOfSacrifice", kind = "skill", skillLine = 129, skillName = "First Aid", target = 150 },
    { id = "aid225",   category = "Professions", group = "Secondary Professions", name = "Royal Physician",              desc = "Reach 225 skill in First Aid.", points = 5, icon = "Spell_Holy_SealOfSacrifice", kind = "skill", skillLine = 129, skillName = "First Aid", target = 225 },
    { id = "aid300",   category = "Professions", group = "Secondary Professions", name = "Hand of Mercy",                desc = "Reach 300 skill in First Aid.", points = 5, icon = "Spell_Holy_SealOfSacrifice", kind = "skill", skillLine = 129, skillName = "First Aid", target = 300 },

    -- Quests (the game's "Quests completed" statistic, so earlier quests count too).
    -- The zone achievements are added below the list.
    { id = "quest50",   category = "Quests", group = "Quests Completed", name = "Errand Runner",          desc = "Complete 50 quests.",    points = 5,  icon = "INV_Misc_Note_02", kind = "stat", stat = 98, target = 50 },
    { id = "quest100",  category = "Quests", group = "Quests Completed", name = "Helping Hand",           desc = "Complete 100 quests.",   points = 5,  icon = "INV_Misc_Note_01", kind = "stat", stat = 98, target = 100 },
    { id = "quest250",  category = "Quests", group = "Quests Completed", name = "Hero of the Realm",      desc = "Complete 250 quests.",   points = 10, icon = "INV_Misc_Book_08", kind = "stat", stat = 98, target = 250 },
    { id = "quest500",  category = "Quests", group = "Quests Completed", name = "Chronicler of Deeds",    desc = "Complete 500 quests.",   points = 15, icon = "INV_Misc_Book_11", kind = "stat", stat = 98, target = 500 },
    { id = "quest750",  category = "Quests", group = "Quests Completed", name = "Tireless Adventurer",    desc = "Complete 750 quests.",   points = 20, icon = "INV_Misc_Book_09", kind = "stat", stat = 98, target = 750 },
    { id = "quest1000", category = "Quests", group = "Quests Completed", name = "Keeper of a Thousand Tales", desc = "Complete 1,000 quests.", points = 25, icon = "INV_Misc_Book_07", kind = "stat", stat = 98, target = 1000 },
    { id = "quest1500", category = "Quests", group = "Quests Completed", name = "Living Legend",          desc = "Complete 1,500 quests.", points = 50, icon = "INV_Misc_Book_06", kind = "stat", stat = 98, target = 1500 },

    -- Adventure
    { id = "boss1",   category = "Adventure", name = "First Blood",     desc = "Defeat a dungeon or raid boss.",                         points = 5,  icon = "INV_Sword_27",             kind = "bosscount",  target = 1 },
    { id = "boss50",  category = "Adventure", name = "Monster Hunter",  desc = "Defeat 50 dungeon or raid bosses.",                      points = 10, icon = "INV_Sword_27",             kind = "bosscount",  target = 50 },
    { id = "boss250", category = "Adventure", name = "Blade of the Realm", desc = "Defeat 250 dungeon or raid bosses.",                     points = 20, icon = "INV_Sword_27",             kind = "bosscount",  target = 250 },
    { id = "party5",  category = "Adventure", name = "Guild Party",    desc = "Kill a boss in a group of 5 guild members.",             points = 10, icon = "INV_Misc_Gem_Amethyst_02", kind = "guildgroup", target = 5 },
    { id = "raid10",  category = "Adventure", name = "Guild Army",     desc = "Kill a boss with 10 or more guild members in the raid.", points = 15, icon = "INV_BannerPVP_01",         kind = "guildgroup", target = 10 },

    -- Raids
    { id = "hakkar",    category = "Raids", name = "Soulflayer's Bane",   desc = "Defeat Hakkar in Zul'Gurub.",                      points = 15, icon = "Spell_Shadow_ShadowWordPain", kind = "boss", boss = "Hakkar" },
    { id = "onyxia",    category = "Raids", name = "Dragonslayer",        desc = "Defeat Onyxia.",                                   points = 25, icon = "INV_Misc_Head_Dragon_01",     kind = "boss", boss = "Onyxia", stat = 1098 },
    { id = "wildking",  category = "Raids", name = "Crown of the Wilds",  desc = "Defeat The Wild King in Hyjal Summit.",            points = 25, icon = "Ability_Druid_Mangle",        kind = "boss", boss = "The Wild King", stat = 63580 },
    { id = "sonya",     category = "Raids", name = "Barrow Breaker",      desc = "Defeat Sonya Darkhallow in the Barrow Deeps.",     points = 25, icon = "Spell_Shadow_RaiseDead",      kind = "boss", boss = "Sonya Darkhallow", stat = 63581 },
    { id = "ragnaros",  category = "Raids", name = "Molten Kingslayer",   desc = "Defeat Ragnaros in Molten Core.",                  points = 25, icon = "Spell_Fire_LavaSpawn",        kind = "boss", boss = "Ragnaros" },
    { id = "nefarian",  category = "Raids", name = "Blackrock Usurper",   desc = "Defeat Nefarian in Blackwing Lair.",               points = 30, icon = "INV_Misc_Head_Dragon_Black",  kind = "boss", boss = "Nefarian" },
    { id = "cthun",     category = "Raids", name = "The Old God Falls",   desc = "Defeat C'Thun in Ahn'Qiraj.",                      points = 40, icon = "INV_Misc_Eye_01",             kind = "boss", boss = "C'Thun" },
    { id = "kelthuzad", category = "Raids", name = "Lich Breaker",        desc = "Defeat Kel'Thuzad in Naxxramas.",                  points = 50, icon = "Spell_Frost_FrostNova",       kind = "boss", boss = "Kel'Thuzad" },

    -- PvP
    { id = "hk1",      category = "PvP", group = "Honorable Kills", name = "Blooded",                desc = "Get an honorable kill.",        points = 5,  icon = "Ability_DualWield",          kind = "hk", target = 1 },
    { id = "hk100",    category = "PvP", group = "Honorable Kills", name = "Skirmisher",             desc = "Get 100 honorable kills.",      points = 5,  icon = "INV_Sword_23",               kind = "hk", target = 100 },
    { id = "hk500",    category = "PvP", group = "Honorable Kills", name = "Battle-Hardened",        desc = "Get 500 honorable kills.",      points = 10, icon = "INV_Sword_48",               kind = "hk", target = 500 },
    { id = "hk1000",   category = "PvP", group = "Honorable Kills", name = "Champion of the Field",  desc = "Get 1,000 honorable kills.",    points = 15, icon = "INV_Axe_09",                 kind = "hk", target = 1000 },
    { id = "hk5000",   category = "PvP", group = "Honorable Kills", name = "Scourge of the Enemy",   desc = "Get 5,000 honorable kills.",    points = 25, icon = "INV_Sword_62",               kind = "hk", target = 5000 },
    { id = "hk10000",  category = "PvP", group = "Honorable Kills", name = "Warlord of the Realm", desc = "Get 10,000 honorable kills.",   points = 40, icon = "INV_Sword_39",               kind = "hk", target = 10000 },
    { id = "hk25000",  category = "PvP", group = "Honorable Kills", name = "Terror of the Battlefield",      desc = "Get 25,000 honorable kills.",   points = 50, icon = "Spell_Shadow_ShadowWordPain", kind = "hk", target = 25000 },
    { id = "bg1",      category = "PvP", group = "Battlegrounds",   name = "First Victory",          desc = "Win a battleground.",           points = 5,  icon = "INV_BannerPVP_01",           kind = "stat", stat = 840, target = 1 },
    { id = "bg10",     category = "PvP", group = "Battlegrounds",   name = "Proven Soldier",         desc = "Win 10 battlegrounds.",         points = 10, icon = "INV_BannerPVP_02",           kind = "stat", stat = 840, target = 10 },
    { id = "bg50",     category = "PvP", group = "Battlegrounds",   name = "Veteran of the Field",   desc = "Win 50 battlegrounds.",         points = 15, icon = "INV_Misc_Rune_07",           kind = "stat", stat = 840, target = 50 },
    { id = "bg100",    category = "PvP", group = "Battlegrounds",   name = "Battlemaster",           desc = "Win 100 battlegrounds.",        points = 25, icon = "INV_Misc_Rune_08",           kind = "stat", stat = 840, target = 100 },
    { id = "bg250",    category = "PvP", group = "Battlegrounds",   name = "Grand Warmaster", desc = "Win 250 battlegrounds.",       points = 50, icon = "INV_Jewelry_Necklace_07",    kind = "stat", stat = 840, target = 250 },
    { id = "flag1",    category = "PvP", group = "Battlegrounds",   name = "Flag Runner",            desc = "Capture a flag in Warsong Gulch.",    points = 5,  icon = "INV_BannerPVP_01", kind = "stat", stat = 395, target = 1 },
    { id = "flag25",   category = "PvP", group = "Battlegrounds",   name = "Swift Banner",           desc = "Capture 25 flags in Warsong Gulch.",  points = 15, icon = "INV_BannerPVP_02", kind = "stat", stat = 395, target = 25 },
    { id = "duel10",   category = "PvP", group = "Duels",           name = "Challenger",             desc = "Win 10 duels.",                 points = 5,  icon = "INV_Sword_04",               kind = "stat", stat = 319, target = 10 },
    { id = "duel100",  category = "PvP", group = "Duels",           name = "Duelist of the Realm", desc = "Win 100 duels.",                points = 15, icon = "INV_Sword_36",               kind = "stat", stat = 319, target = 100 },

    -- Reputation (this character's standings, read from the reputation panel)
    { id = "rephon5",   category = "Reputation", group = "Standing",  name = "Well Liked",          desc = "Reach Honored with 5 factions.",  points = 5,  icon = "INV_Misc_Note_06",     kind = "repcount", standing = 6, target = 5 },
    { id = "reprev5",   category = "Reputation", group = "Standing",  name = "Revered Across the Land", desc = "Reach Revered with 5 factions.", points = 10, icon = "INV_Scroll_05",     kind = "repcount", standing = 7, target = 5 },
    { id = "repex1",    category = "Reputation", group = "Standing",  name = "Exalted",             desc = "Reach Exalted with a faction.",   points = 10, icon = "INV_Scroll_03",        kind = "repcount", standing = 8, target = 1 },
    { id = "repex5",    category = "Reputation", group = "Standing",  name = "Friend to Many",      desc = "Reach Exalted with 5 factions.",  points = 20, icon = "INV_Scroll_04",        kind = "repcount", standing = 8, target = 5 },
    { id = "repex10",   category = "Reputation", group = "Standing",  name = "Ambassador of the Realm", desc = "Reach Exalted with 10 factions.", points = 30, icon = "INV_Scroll_06",       kind = "repcount", standing = 8, target = 10 },
    { id = "repex15",   category = "Reputation", group = "Standing",  name = "Beloved of Azeroth",  desc = "Reach Exalted with 15 factions.", points = 50, icon = "INV_Misc_Gem_Pearl_04", kind = "repcount", standing = 8, target = 15 },
    { id = "repcities", category = "Reputation", group = "Factions",  name = "Champion of the Capitals", desc = "Reach Exalted with all four home cities of your faction.", points = 25, icon = "INV_BannerPVP_02", kind = "repall", standing = 8,
      factions = { Alliance = { 72, 47, 69, 54 }, Horde = { 76, 81, 68, 530 } } },
    { id = "repad",     category = "Reputation", group = "Factions",  name = "Champion of the Dawn",     desc = "Reach Exalted with the Argent Dawn.",           points = 15, icon = "INV_Jewelry_Talisman_07", kind = "repall", standing = 8, factions = { 529 } },
    { id = "reptm",     category = "Reputation", group = "Factions",  name = "Friend of the Furbolg",    desc = "Reach Exalted with Timbermaw Hold.",            points = 15, icon = "INV_Misc_Horn_01",        kind = "repall", standing = 8, factions = { 576 } },
    { id = "repcc",     category = "Reputation", group = "Factions",  name = "Keeper of the Circle",     desc = "Reach Exalted with the Cenarion Circle.",       points = 15, icon = "INV_Misc_Herb_07",        kind = "repall", standing = 8, factions = { 609 } },
    { id = "reptb",     category = "Reputation", group = "Factions",  name = "Brother in Thorium",       desc = "Reach Exalted with the Thorium Brotherhood.",   points = 15, icon = "INV_Ingot_Thorium",       kind = "repall", standing = 8, factions = { 59 } },
    { id = "rephw",     category = "Reputation", group = "Factions",  name = "Tide Caller",              desc = "Reach Exalted with the Hydraxian Waterlords.",  points = 15, icon = "Spell_Frost_SummonWaterElemental", kind = "repall", standing = 8, factions = { 749 } },
    { id = "repzt",     category = "Reputation", group = "Factions",  name = "Friend of Zandalar",       desc = "Reach Exalted with the Zandalar Tribe.",        points = 15, icon = "INV_Misc_Coin_08",        kind = "repall", standing = 8, factions = { 270 } },
    { id = "repbn",     category = "Reputation", group = "Factions",  name = "Timekeeper",               desc = "Reach Exalted with the Brood of Nozdormu.",     points = 25, icon = "INV_Misc_Head_Dragon_Bronze", kind = "repall", standing = 8, factions = { 910 } },
    { id = "repgoblin", category = "Reputation", group = "Factions",  name = "Friend of the Cartel",     desc = "Reach Exalted with Booty Bay, Gadgetzan, Ratchet and Everlook.", points = 20, icon = "INV_Misc_Coin_01", kind = "repall", standing = 8, factions = { 21, 369, 470, 577 } },
    { id = "repbloodsail", category = "Reputation", group = "Factions", name = "Yarr!",                  desc = "Reach Honored with the Bloodsail Buccaneers.",  points = 10, icon = "INV_Helmet_66",           kind = "repall", standing = 6, factions = { 87 } },

    -- Collections (this character's mounts and pets, as the game's statistics count them)
    { id = "mount10",  category = "Collections", group = "Mounts", name = "Stable Hand",            desc = "Collect 10 mounts.",  points = 5,  icon = "Ability_Mount_MountainRam",   kind = "mounts", target = 10 },
    { id = "mount25",  category = "Collections", group = "Mounts", name = "Royal Stablemaster",     desc = "Collect 25 mounts.",  points = 10, icon = "Ability_Mount_WhiteTiger",    kind = "mounts", target = 25 },
    { id = "mount50",  category = "Collections", group = "Mounts", name = "Royal Cavalry", desc = "Collect 50 mounts.",  points = 15, icon = "Ability_Mount_Raptor",        kind = "mounts", target = 50 },
    { id = "mount100", category = "Collections", group = "Mounts", name = "The Great Herd",        desc = "Collect 100 mounts.", points = 50, icon = "Ability_Mount_Dreadsteed",    kind = "mounts", target = 100 },
    { id = "pet10",    category = "Collections", group = "Pets",   name = "Critter Keeper",         desc = "Collect 10 pets.",    points = 5,  icon = "INV_Box_PetCarrier_01",       kind = "pets",   target = 10 },
    { id = "pet25",    category = "Collections", group = "Pets",   name = "Royal Menagerie",        desc = "Collect 25 pets.",    points = 10, icon = "INV_Box_Birdcage_01",         kind = "pets",   target = 25 },
    { id = "pet50",    category = "Collections", group = "Pets",   name = "Keeper of Small Things", desc = "Collect 50 pets.",    points = 15, icon = "Ability_Hunter_BeastCall",    kind = "pets",   target = 50 },
    { id = "pet100",   category = "Collections", group = "Pets",   name = "The Grand Zoo",      desc = "Collect 100 pets.",   points = 50, icon = "Ability_Hunter_BeastMastery", kind = "pets",   target = 100 },

    -- Raid attunements: the quests that open the way (the game remembers every quest done,
    -- so earlier attunements count). Ids for both factions where they differ.
    { id = "att_ony",  category = "Raids", group = "Attunements", name = "Drakefire Bearer",  desc = "Complete the attunement to Onyxia's Lair.",  points = 10, icon = "INV_Jewelry_Talisman_11", kind = "quest", quests = { Alliance = { 6502 }, Horde = { 6602 } } },
    { id = "att_mc",   category = "Raids", group = "Attunements", name = "Attuned to the Core", desc = "Complete the attunement to Molten Core.", points = 10, icon = "Spell_Fire_LavaSpawn",    kind = "quest", quests = { 7848 } },
    { id = "att_bwl",  category = "Raids", group = "Attunements", name = "Blackhand's Command", desc = "Complete the attunement to Blackwing Lair.", points = 10, icon = "INV_Misc_Head_Dragon_Black", kind = "quest", quests = { 7761 } },
    { id = "att_ubrs", category = "Raids", group = "Attunements", name = "Seal of Ascension",   desc = "Forge the Seal of Ascension (Upper Blackrock Spire).", points = 10, icon = "INV_Jewelry_Ring_01", kind = "quest", quests = { 4743 } },
    { id = "att_naxx", category = "Raids", group = "Attunements", name = "The Dread Citadel",  desc = "Complete the attunement to Naxxramas.",     points = 15, icon = "Spell_Shadow_RaiseDead",  kind = "quest", quests = { 9121, 9122, 9123 } },

    -- Loyalty: a secret, harmless rallying cry in guild chat.
    { id = "rally",    category = "Loyalty", name = "Rallying Cry", desc = "Said \"For the guild!\" in guild chat.", points = 5, icon = "Ability_Warrior_BattleShout", kind = "chat", phrase = "for the guild", secret = true },

    -- Feats & oddities: the game's own statistics, so everything before installing counts.
    { id = "fly10",     category = "Feats", group = "Travel", name = "Frequent Flyer",     desc = "Take 10 flight paths.",        points = 5,  icon = "INV_Misc_Map_01",        kind = "stat", stat = 349, target = 10 },
    { id = "fly100",    category = "Feats", group = "Travel", name = "Sky Courier",        desc = "Take 100 flight paths.",       points = 10, icon = "INV_Misc_Map02",         kind = "stat", stat = 349, target = 100 },
    { id = "fly500",    category = "Feats", group = "Travel", name = "Lord of the Skies",  desc = "Take 500 flight paths.",       points = 20, icon = "INV_Misc_Spyglass_03",   kind = "stat", stat = 349, target = 500 },
    { id = "hearth50",  category = "Feats", group = "Travel", name = "There and Back",     desc = "Use your hearthstone 50 times.",   points = 5,  icon = "INV_Misc_Rune_01",   kind = "stat", stat = 353, target = 50 },
    { id = "hearth250", category = "Feats", group = "Travel", name = "Home Is Where the Hearth Is", desc = "Use your hearthstone 250 times.", points = 10, icon = "INV_Misc_Rune_01", kind = "stat", stat = 353, target = 250 },
    { id = "summon10",  category = "Feats", group = "Travel", name = "Answering the Call", desc = "Accept 10 summons.",          points = 5,  icon = "Spell_Shadow_Twilight",  kind = "stat", stat = 2277, target = 10 },
    { id = "kill1k",    category = "Feats", group = "Combat", name = "Pest Control",       desc = "Kill 1,000 creatures.",        points = 5,  icon = "INV_Sword_04",           kind = "stat", stat = 107, target = 1000 },
    { id = "kill10k",   category = "Feats", group = "Combat", name = "Exterminator",       desc = "Kill 10,000 creatures.",       points = 15, icon = "INV_Sword_27",           kind = "stat", stat = 107, target = 10000 },
    { id = "kill50k",   category = "Feats", group = "Combat", name = "Bane of Beasts",     desc = "Kill 50,000 creatures.",       points = 30, icon = "INV_Sword_39",           kind = "stat", stat = 107, target = 50000 },
    { id = "auction10", category = "Feats", group = "Trade",  name = "Open for Business",  desc = "Post 10 auctions.",            points = 5,  icon = "INV_Scroll_03",          kind = "stat", stat = 329, target = 10 },
    { id = "auction500",category = "Feats", group = "Trade",  name = "Auction House Regular", desc = "Post 500 auctions.",        points = 15, icon = "INV_Scroll_05",          kind = "stat", stat = 329, target = 500 },
    { id = "respec5",   category = "Feats", group = "Trade",  name = "Second Thoughts",    desc = "Reset your talents 5 times.",  points = 5,  icon = "INV_Misc_Book_09",       kind = "stat", stat = 1149, target = 5 },

    -- Mishaps (secret: shown as ??? until they happen).
    { id = "fall10",    category = "Feats", group = "Mishaps", name = "Gravity Always Wins", desc = "Die from falling 10 times.",          points = 5, icon = "Spell_Magic_FeatherFall",     kind = "stat", stat = 114, target = 10, secret = true },
    { id = "hogger",    category = "Feats", group = "Mishaps", name = "Hogger's Revenge",    desc = "Be killed by Hogger.",                points = 5, icon = "Ability_Rogue_FeignDeath",    kind = "stat", stat = 594, target = 1, secret = true },
    { id = "dngdeath50",category = "Feats", group = "Mishaps", name = "Floor Inspector",     desc = "Die 50 times in dungeons and raids.", points = 5, icon = "INV_Misc_Bone_HumanSkull_01", kind = "stat", stat = 321, target = 50, secret = true },
    { id = "pvpdeath100",category = "Feats", group = "Mishaps", name = "Honorable Casualty", desc = "Be killed by other players 100 times.", points = 5, icon = "Ability_Rogue_Ambush",       kind = "stat", stat = 1501, target = 100, secret = true },
    { id = "death250",  category = "Feats", group = "Mishaps", name = "On First-Name Terms with the Spirit Healer", desc = "Die 250 times.", points = 5, icon = "Spell_Holy_Resurrection", kind = "stat", stat = 60, target = 250, secret = true },

    -- Survival: reach a level with few deaths (the game counts every death).
    { id = "surv20",    category = "Feats", group = "Survival", name = "Careful Climber", desc = "Reach level 20 having died no more than 5 times.",  points = 10, icon = "Spell_Holy_PowerWordShield",     kind = "survival", target = 20, maxDeaths = 5 },
    { id = "surv40",    category = "Feats", group = "Survival", name = "Steady Hand",     desc = "Reach level 40 having died no more than 20 times.", points = 15, icon = "Spell_Holy_SealOfProtection",    kind = "survival", target = 40, maxDeaths = 20 },
    { id = "surv60",    category = "Feats", group = "Survival", name = "Untouchable",     desc = "Reach level 60 having died no more than 50 times.", points = 25, icon = "Spell_Holy_DivineIntervention",  kind = "survival", target = 60, maxDeaths = 50 },

    -- Grand feats: made of other achievements (checked after them).
    { id = "meta_trades", category = "Feats", group = "Grand Feats", name = "Jack of All Trades", desc = "Reach 300 in Cooking, Fishing and First Aid.", points = 20, icon = "INV_Misc_Gem_Diamond_02", kind = "meta", ids = { "cook300", "fish300", "aid300" } },
    { id = "meta_raider", category = "Feats", group = "Grand Feats", name = "Scourge of Dragons", desc = "Defeat Onyxia, Ragnaros and Nefarian.",        points = 30, icon = "INV_Misc_Head_Dragon_01", kind = "meta", ids = { "onyxia", "ragnaros", "nefarian" } },
    { id = "meta_realm",  category = "Feats", group = "Grand Feats", name = "The Realm's Own",    desc = "Reach level 60, become Loremaster and World Explorer of Azeroth, and be Exalted with 10 factions.", points = 50, icon = "INV_Crown_01", kind = "meta", ids = { "lvl60", "lore_all", "explore_all", "repex10" } },

    -- Holidays: Feast of Winter Veil (mid-December to early January). Quest ids per faction;
    -- any one of a list counts (the game has several copies of "Greatfather Winter is Here!").
    { id = "wv_greatfather", category = "Holidays", group = "Feast of Winter Veil", name = "Greatfather Winter's Helper", desc = "Help Greatfather Winter during the Feast of Winter Veil.", points = 5, icon = "INV_Holiday_Christmas_Present_01", kind = "quest", quests = { Alliance = { 7022, 7023 }, Horde = { 7021, 7024, 6961 } } },
    { id = "wv_treats",      category = "Holidays", group = "Feast of Winter Veil", name = "Treats for Greatfather Winter", desc = "Bring Greatfather Winter his treats.", points = 5, icon = "INV_Misc_Food_15", kind = "quest", quests = { Alliance = { 7025 }, Horde = { 6962 } } },
    { id = "wv_metzen",      category = "Holidays", group = "Feast of Winter Veil", name = "Saviour of Metzen",  desc = "Free Metzen the Reindeer.",          points = 10, icon = "Ability_Mount_WhiteTiger", kind = "quest", quests = { Alliance = { 8762 }, Horde = { 8746 } } },
    { id = "wv_grinch",      category = "Holidays", group = "Feast of Winter Veil", name = "You're a Mean One...", desc = "Get the stolen treats back for Smokywood Pastures.", points = 10, icon = "INV_Misc_Bag_10", kind = "quest", quests = { Alliance = { 7043 }, Horde = { 6983 } } },
    { id = "wv_snowball",    category = "Holidays", group = "Feast of Winter Veil", name = "Snowball Fight!",    desc = "Throw 25 snowballs.",                points = 5,  icon = "INV_Ammo_Snowball", kind = "counter", counter = "snowball", target = 25 },
    { id = "wv_merry",       category = "Holidays", group = "Feast of Winter Veil", name = "Merrymaker",         desc = "Complete every Feast of Winter Veil achievement.", points = 20, icon = "INV_Holiday_Christmas_Present_01", kind = "meta", ids = { "wv_greatfather", "wv_treats", "wv_metzen", "wv_grinch", "wv_snowball" } },
}

-- Spells this character casts that count towards "counter" achievements: [spellID] = counter.
OA.SPELL_COUNTERS = {
    [21343] = "snowball",   -- Snowball (thrown)
}

-- Quest ids above that come from memory of the classic game rather than from WoW: Forever
-- itself; /oa debug looks their names up in Questie so they can be checked.
OA.CHECK_QUESTS = { 6502, 6602, 7848, 7761, 4743, 9121, 9122, 9123, 7022, 7023, 7021, 7024, 6961, 7025, 6962, 8762, 8746, 7043, 6983 }

-------------------------------------------------------------------------------
-- Zone quests: finish every quest in a zone. Which quests a zone has (for your faction,
-- race and class) and which you've done come from the Legacy Forever addon, which reads
-- Questie's quest database (see Zones.lua). Zones with no quests for you are hidden.
-- Map ids are the game's uiMapIDs; the newer WoW: Forever zones take their name from the game.
-------------------------------------------------------------------------------
OA.QUEST_ZONES = {
    { "ek", 1429, "Elwynn Forest" }, { "ek", 1426, "Dun Morogh" }, { "ek", 1420, "Tirisfal Glades" },
    { "ek", 1436, "Westfall" }, { "ek", 1432, "Loch Modan" }, { "ek", 1421, "Silverpine Forest" },
    { "ek", 1433, "Redridge Mountains" }, { "ek", 1431, "Duskwood" }, { "ek", 1437, "Wetlands" },
    { "ek", 1424, "Hillsbrad Foothills" }, { "ek", 1416, "Alterac Mountains" }, { "ek", 1417, "Arathi Highlands" },
    { "ek", 1434, "Stranglethorn Vale" }, { "ek", 1418, "Badlands" }, { "ek", 1435, "Swamp of Sorrows" },
    { "ek", 1425, "The Hinterlands" }, { "ek", 1427, "Searing Gorge" }, { "ek", 1419, "Blasted Lands" },
    { "ek", 1428, "Burning Steppes" }, { "ek", 1430, "Deadwind Pass" }, { "ek", 1422, "Western Plaguelands" },
    { "ek", 1423, "Eastern Plaguelands" },
    { "kal", 1411, "Durotar" }, { "kal", 1412, "Mulgore" }, { "kal", 1438, "Teldrassil" },
    { "kal", 1439, "Darkshore" }, { "kal", 1413, "The Barrens" }, { "kal", 1442, "Stonetalon Mountains" },
    { "kal", 1440, "Ashenvale" }, { "kal", 1441, "Thousand Needles" }, { "kal", 1443, "Desolace" },
    { "kal", 1445, "Dustwallow Marsh" }, { "kal", 1444, "Feralas" }, { "kal", 1446, "Tanaris" },
    { "kal", 1447, "Azshara" }, { "kal", 1448, "Felwood" }, { "kal", 1449, "Un'Goro Crater" },
    { "kal", 1450, "Moonglade" }, { "kal", 1451, "Silithus" }, { "kal", 1452, "Winterspring" },
    { "new", 2482 }, { "new", 2548 }, { "new", 2652 },
}
local CONTINENTS = {
    ek  = { group = "Eastern Kingdoms",       icon = "INV_Misc_Map_01" },
    kal = { group = "Kalimdor",               icon = "INV_Misc_Map02" },
    new = { group = "The Lands of WoW: Forever", icon = "INV_Misc_Map_01" },
}

local A = OA.ACHIEVEMENTS
local function Add(def) def.category = "Quests"; A[#A + 1] = def end

-- Totals across zones come first on the page, then each continent's zones.
Add({ id = "zones1",  group = "Loremaster", name = "Every Stone Turned", desc = "Complete every quest in a zone.",   points = 5,  icon = "INV_Misc_Map_01", kind = "zonecount", target = 1 })
Add({ id = "zones5",  group = "Loremaster", name = "Wayfinder",          desc = "Complete every quest in 5 zones.",  points = 10, icon = "INV_Misc_Map_01", kind = "zonecount", target = 5 })
Add({ id = "zones10", group = "Loremaster", name = "Pathmaker",          desc = "Complete every quest in 10 zones.", points = 15, icon = "INV_Misc_Map02",  kind = "zonecount", target = 10 })
Add({ id = "zones20", group = "Loremaster", name = "Cartographer Royal", desc = "Complete every quest in 20 zones.", points = 25, icon = "INV_Misc_Map02",  kind = "zonecount", target = 20 })
Add({ id = "lore_ek",  group = "Loremaster", name = "Loremaster of the Eastern Kingdoms", desc = "Complete every quest in every zone of the Eastern Kingdoms that has quests for you.", points = 25, icon = "INV_Misc_Book_07", kind = "lore", continents = { ek = true } })
Add({ id = "lore_kal", group = "Loremaster", name = "Loremaster of Kalimdor",             desc = "Complete every quest in every zone of Kalimdor that has quests for you.",           points = 25, icon = "INV_Misc_Book_07", kind = "lore", continents = { kal = true } })
Add({ id = "lore_all", group = "Loremaster", name = "Loremaster of Azeroth",          desc = "Complete every quest in every zone of Azeroth that has quests for you.",             points = 50, icon = "INV_Misc_Book_11", kind = "lore", continents = { ek = true, kal = true, new = true } })

local function ZoneName(z)
    local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(z[2])
    return (info and info.name and info.name ~= "" and info.name) or z[3] or ("Zone " .. z[2])
end

for _, z in ipairs(OA.QUEST_ZONES) do
    local cont, map, name = z[1], z[2], ZoneName(z)
    Add({ id = "zq" .. map, group = CONTINENTS[cont].group, name = "Tales of " .. name,
        desc = "Complete every quest in " .. name .. ".", points = 5, icon = CONTINENTS[cont].icon,
        kind = "zonequests", map = map, continent = cont })
end

-- Exploration: discover every area of a zone (the same zones; its map shows them uncovered).
local function AddX(def) def.category = "Exploration"; A[#A + 1] = def end
AddX({ id = "explore5",  group = "Explorer", name = "Wanderer",          desc = "Explore 5 zones fully.",  points = 10, icon = "INV_Misc_Spyglass_02", kind = "explorecount", target = 5 })
AddX({ id = "explore15", group = "Explorer", name = "Trailblazer",       desc = "Explore 15 zones fully.", points = 15, icon = "INV_Misc_Spyglass_02", kind = "explorecount", target = 15 })
AddX({ id = "explore30", group = "Explorer", name = "Seasoned Traveler", desc = "Explore 30 zones fully.", points = 25, icon = "INV_Misc_Spyglass_03", kind = "explorecount", target = 30 })
AddX({ id = "explore_ek",  group = "Explorer", name = "Explorer of the Eastern Kingdoms", desc = "Explore every zone of the Eastern Kingdoms.", points = 25, icon = "INV_Misc_Map_01", kind = "explorer", continents = { ek = true } })
AddX({ id = "explore_kal", group = "Explorer", name = "Explorer of Kalimdor",             desc = "Explore every zone of Kalimdor.",             points = 25, icon = "INV_Misc_Map02",  kind = "explorer", continents = { kal = true } })
AddX({ id = "explore_all", group = "Explorer", name = "World Explorer",                   desc = "Explore every zone of Azeroth.",              points = 50, icon = "INV_Misc_Spyglass_03", kind = "explorer", continents = { ek = true, kal = true, new = true } })

for _, z in ipairs(OA.QUEST_ZONES) do
    local cont, map, name = z[1], z[2], ZoneName(z)
    AddX({ id = "zx" .. map, group = CONTINENTS[cont].group, name = "Explore " .. name,
        desc = "Discover every area of " .. name .. ".", points = 5, icon = "INV_Misc_Spyglass_02",
        kind = "zoneexplore", map = map, continent = cont })
end