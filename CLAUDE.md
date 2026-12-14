# OpenAchievement: notes for Claude

A retail-style guild achievement addon for **WoW: Forever** (classic-era client, Interface 16001 =
game version 1.60.1, Lua 5.1). Player names are "First Surname". Public on GitHub and CurseForge.

## Releasing (important)
- Push commits to GitHub freely.
- **Only create or push a `v*` tag when the owner says "release X".** A tag triggers
  `.github/workflows/release.yml`, which uploads to CurseForge (project 1861576) and makes a GitHub Release.
- To release X.Y.Z: set `## Version: X.Y.Z` in `OpenAchievement/OpenAchievement.toc`, rename the
  CHANGELOG section `## X.Y.Z (unreleased)` to `## X.Y.Z (YYYY-MM-DD)`, commit, push, then
  `git tag vX.Y.Z` and `git push origin vX.Y.Z`. The workflow checks that the tag matches the toc.
- Never force-push or move a tag. If a release run fails because of the workflow, fix the
  workflow on main and re-run it by hand: Actions > Release > Run workflow, with input `tag`.
- Hand-built zips must contain folder entries (CurseForge rejects them otherwise with "no toc").
  Use `tar -a -c -f OpenAchievement-X.Y.Z.zip OpenAchievement`.
- Add every user-visible change to the top `## X.Y.Z (unreleased)` section of CHANGELOG.md.

## Design rules (set by the owner; keep to them)
- Achievements are only earned by playing: no officer grants or revokes, no "guild firsts".
- Nothing may double up with another achievement or a WoW: Forever Legacy challenge.
- Progress from before installing counts, but unlocks quietly: `old`/`dated` records stay out of
  toasts, guild chat, the feed and the weekly goal.
- Data is per guild ("GuildName - Faction"), shared only on the GUILD addon channel (prefix `OPENACH`).
- No guild-specific or personal names in the public code, docs or screenshots.
- Keep the SKTools "clean dark" look, with the logo's gold accent `{1.00, 0.78, 0.22}` (`|cffffc738`).
  Legacy content stays blue.
- Anything received from other players must never cause a Lua error (validate it; handlers run
  under pcall).

## Layout
- `OpenAchievement/`: the addon. Load order is in the .toc: Achievements, Core, Legacy, Zones,
  Recruitment, Guild, UI, ChatLinks, MinimapButton, Options.
- `Achievements.lua`: achievement definitions. Kinds are implemented in Core.lua's `progress`
  table (plus Zones.lua).
- `tests/`: `luacompile.py`, `luasmoke.py` (loads every file and draws every page with stub
  frames), `test_rules.py` (behaviour tests) and `test_events.py` (login and game events, end to
  end). They need Python with `lupa` (`.tools/venv/Scripts/python.exe` has it):
  `python -I tests/luasmoke.py OpenAchievement`, and the same for `test_rules.py` and
  `test_events.py`; `luacompile.py` takes the .lua files. Run all four before committing.
- `bug-reports/`: **internal only**, git-ignored. The owner drops tester screenshots and notes here; read them, never commit or quote names from them.
- `branding/`: logo, icon, banner, social preview, screenshots. `IDEAS.md`: the feature backlog. **Internal only**: it is git-ignored and must never be committed or quoted in public docs, issues or release notes.
- `.claude/agents/`: two project agents. `addon-auditor` does a read-only full audit (bugs,
  latency, redundancy, oversights, design rules, docs drift). `addon-visionary` generates ideas
  and keeps the mission and theme true; it may only edit `IDEAS.md`, and only when asked.

## Current state (2026-12-10)
- 0.1.3 is released on CurseForge and GitHub (resizable window, alt-safe Legacy, Characters
  page, pet items counted, rename fixes). 0.1.2 was confirmed running in game.
- Not yet confirmed in game: pet items being classID 15 / subclass 2 on 1.60.1 (`/oa verify`
  prints a "Pets:" line), and the Characters page with alts in another guild.
- The repo is public. The README screenshots are current (0.1.2 UI).
- Owner to-dos: upload `branding/social/OpenAchievement-social-1280x640.png` as the GitHub social
  preview, and add the screenshots to CurseForge's Images.

## Open items
- Game ids: checked against Wowhead Classic on 2026-12-09 (quests, spell 21343, all faction
  ids, stats 319/328/334/338/588 match; Horde treats fixed to 6962). Still to confirm in game:
  stat 339 (mounts), the boss statistics, maps 2482/2548/2652. `/oa verify` checks them all in
  game and also reports what GetAchievementInfo says about who finished a Legacy challenge
  (earnedByMe / earnedBy).
- Dungeon Legacy challenges are account-wide and the game can't say which character ran them,
  so since 0.1.4 they're not achievements of ours: they're on the Legacy page (renamed from
  "Challenges") with the game's own completion. Saved `dng`/`dngall` records are removed at
  login. Only per-character groups (Tradeskills, from the character's own skill) may go in
  `legacyCategories`.
- Full localization is deferred: the UI text would need to be pulled into a locale table first.
- Anything that needs the game itself (testing, screenshots, saved data) has to be done by the owner.
