# Changelog

## 0.1.5 (unreleased)
- **Characters without a guild earn achievements too.** Everything that isn't about a guild
  (levels, quests, professions, bosses, reputations...) is tracked and unlocked as usual; the
  guild ones (Loyalty days, recruits, guild groups) wait until you join one. On joining, what
  you earned meanwhile comes along quietly, like any progress from before.
- Fixed: gold put in the guild bank counted as gold spent. Gold moved to or from a guild or
  account bank no longer counts as spent or acquired. (Deposits made before this version can't
  be told apart from purchases, so they stay in the totals.)
- Fixed: looking at another player's profession window could give you a profession achievement
  for their skill level.
- Fixed: unlearning a profession could remove a Legacy profession achievement earned with it.
- Fixed: an alt could be credited with a Legacy challenge another of your characters had
  already finished.
- Much less guild traffic at login: your achievements are no longer all sent to everyone every
  time you log in. A short summary goes out instead, and only guildmates whose copy is out of
  date ask for the rest (one asks for everyone).
- Smoother while the window is open just after login: the Legacy list is no longer looked for
  on every redraw while the game is still loading it.
## 0.1.4 (2026-12-10)
- **Sharing to guild chat works again.** The game only lets addons post there from a click, so
  the unlock pop-up now has a **Share** button (available while the pop-up is showing).
- **Dungeons moved to the Legacy page.** The game can't tell which character ran a dungeon, so
  alts were credited with their main's runs. Dungeon achievements already earned are removed
  and no longer count towards points. Guildmates still on 0.1.3 will show different totals
  until they update.
- The "Challenges" page is now called **Legacy**, and its groups open and close (all closed at
  first, with "Expand all").
- Much less guild traffic at login, and smoother play: checks wait until a fight is over and
  only look at what changed.
- Fixes: Recruitment rows acting like Characters rows; tracked profession challenges dropped
  at login; the scale sticking to the mouse after closing mid-drag; a search staying on after
  picking a page.
## 0.1.3 (2026-12-10)
- Fixed: pet achievements didn't count vanity pets kept as items. Pet items in your bags now
  count (each kind once), and so do the ones in your bank once you've opened it. `/oa verify`
  shows where the pet count comes from.
- New: a Characters page lists every character on your account (level, guild, points) and
  opens any of them to see what they've earned, even alts in another guild. It reads only
  your own saved data, so an alt just needs to have logged in once. Right-click to hide one.
- The main window has no set size any more: drag its corner to make it any size, smaller or
  larger, and the pages rearrange to fit. In a narrow window the side list shows icons only
  (names in tooltips); in a short one it scrolls. Shift+drag the corner (or use the new slider
  in the options) to scale it. Its size, scale and position are remembered; double-click the
  corner or use "Reset window size" in the options to go back to normal. The chat window can
  be made as large as you like too.
- Fixed: alts were credited with their main's Legacy challenges (for example Journeyman
  Alchemist on a character without Alchemy). Professions now count only the character's own
  skill, and dungeon steps the character's own kills of that dungeon's final boss (or a step
  done while playing that character). Alts that already got one by mistake give it back
  automatically, and their guildmates' lists are corrected too.
- Fixed: the Horde "Treats for Great-father Winter" quest id (6962), and every copy of the
  game's "Greatfather Winter is Here!" quest now counts.
- A renamed character is only recognised once the old name has really left the guild roster
  (no false "X is now called Y" right after logging in).
- New: /oa verify checks every game id the addon uses, in the game itself, for bug reports.
- A guildmate restoring your history after a reinstall can only give back achievements your own
  game data agrees with (level, statistics, quests...), and only if they're in the guild roster.
- The guild feed and the weekly goal only count achievements seen happening, not catch-ups from
  before the addon (even ones the game has a date for).
- "Log in on N days as a member of the guild" counts per guild: joining another guild starts again.
- A renamed character keeps their achievements (matched by the game's character id).
- No more resets when the game briefly reports you as guildless (loading screens); moving
  straight to another guild now switches over properly.
- The feed always redraws when something changes, and secret achievements stay secret in it.
- Lighter: full checks at most every 8 seconds while grinding, zone data re-read at most once
  a minute while questing, and pages only redraw when the guild roster really changed.
- The minimap icon no longer shifts by a pixel after the first click.
- Smoother, especially in big guilds:
  - Zone achievements no longer keep asking Legacy Forever while Questie is loading (or Quests
    isn't ticked), and zones are refreshed a few at a time in the background instead of all
    at once, so questing doesn't hitch every few minutes.
  - The leaderboard only draws the rows in view, so it opens and scrolls quickly even with
    hundreds of members, and isn't re-sorted when someone just logs on or off.
  - The guild feed keeps only its newest 150 lines, and the feed window adds new lines at
    the bottom instead of redrawing everything (your scroll position stays put).
  - The Summary page keeps the weekly goal and "Almost There" between changes, and Legacy
    progress is read at most every 10 seconds while fighting.
  - Search waits for a pause in typing before searching.
- Achievement pop-ups fade and slide in instead of appearing abruptly.

## 0.1.2 (2026-12-08)
- 35 new achievements: a Feats page (travel, combat, trade, secret mishaps, low-death
  survival runs, and Grand Feats made of other achievements), raid attunements, a Feast of
  Winter Veil holiday page, and one secret guild-chat rallying cry.
- Guild features: guildmates' points and title in their unit tooltips; "Almost There" (your
  three closest achievements) and the guild's weekly goal on the Summary; raids and
  attunements list who in the guild still needs them; another member's page shows what you
  have in common, and their achievement tooltips say whether you have it; titles by points
  (Initiate to Paragon) on the Summary and leaderboard.
- An options panel (Esc > Options > AddOns, or `/oa options`), an optional screenshot on each
  new achievement, `/oa report` to post your points and latest achievement in chat,
  `/oa version`, and a launcher for Titan Panel and other data-broker bars.
- The Statistics page shows the next achievement each statistic leads to (click to open it).
- A welcome card on first run, with how many guildmates already have the addon.
- `/oa quests` lists the attunement and holiday quest ids with their names, to check them.
- Version check: you're told once when a guildmate has a newer OpenAchievement, and the addon
  remembers which guildmates have it.
- Achievement rows: the progress bar no longer covers the description.
- Side menu: "Legacy Challenges" is now "Challenges" (under the Legacy heading), and long labels
  no longer run into the status dot. Cleaner logo nameplate.
- Zone quest and exploration count achievements finished before installing no longer get
  announced as new when Questie or Legacy Forever finish loading after login.
- Much less addon traffic: new unlocks are sent packed together, sending is paced safely by
  size (through ChatThrottleLib when another addon has it), and messages the game turns away
  as too fast are retried instead of lost. A first login sends about a tenth of the messages.
- Saved data only keeps real achievement ids and real dates from guildmates, and a malformed
  message from another player can no longer cause a Lua error.
- Recruitment: members can log only their own recruits, only players who are in the guild,
  and can't override another member's entry or one an officer removed. `/oa recruit` with an
  empty name no longer causes a Lua error.

## 0.1.1 (2026-12-08)
- Fixed the download package so CurseForge and addon managers find the addon's .toc file.

## 0.1.0 (2026-12-08)
First build, renamed the addon to OpenAchievement addon.

- About 190 achievements in 12 categories, plus WoW: Forever's Legacy challenges.
- Guild Feed, Leaderboard, Statistics and Recruitment pages; on-screen tracker; chat links.
- Progress from before installing counts, and unlocks quietly.
- OpenAchievement branding: gold-on-dark theme, logo nameplate, round badge icon.
- Commands are `/oa` and `/openachievement`; chat links are `[OA: Name]`.
