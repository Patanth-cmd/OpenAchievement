<p align="center">
  <img src="branding/logo/OpenAchievement-logo-512.png" alt="OpenAchievement" width="512">
</p>

# OpenAchievement

A retail-style achievement system for **WoW: Forever**, shared with your guild. Every character earns
achievements by playing, and guildmates running the addon see each other's progress, a live guild feed
and a leaderboard.

> **Status:** early release. Bug reports and ideas are very welcome in [Issues](https://github.com/Patanth-cmd/OpenAchievement/issues).

<p align="center">
  <img src="branding/screenshots/1-summary.png" alt="Summary page" width="49%">
  <img src="branding/screenshots/2-leveling.png" alt="Leveling category" width="49%">
</p>
<p align="center">
  <img src="branding/screenshots/3-collections.png" alt="Collections category" width="49%">
  <img src="branding/screenshots/4-professions.png" alt="Professions category" width="49%">
</p>
<p align="center">
  <img src="branding/screenshots/5-legacy.png" alt="Legacy page" width="49%">
  <img src="branding/screenshots/6-unlock.png" alt="Unlock pop-up with its Share button" width="49%">
</p>

## Install
1. Download the latest release (or this repository) and copy the `OpenAchievement` folder (the one
   containing `OpenAchievement.toc`) into:
   `World of Warcraft\_forever_\Interface\AddOns\`
2. Fully restart WoW (a `/reload` is not enough the first time).
3. Type `/oa` or click the minimap button.

Everyone in the guild who wants to take part needs the addon, and everyone should run the same version.

### Optional
- **Legacy Forever** and **Questie**: needed for the per-zone quest ("Tales of &lt;zone&gt;") and
  exploration achievements. In Legacy Forever, tick **Quests** and **Areas** under "What counts".

## What's in it
- **Over 220 achievements** across Leveling, Loyalty, Wealth, Professions, Quests, Adventure, Raids,
  PvP, Reputation, Collections, Exploration, Feats and Holidays: raid attunements, low-death
  survival runs, secret mishaps, Grand Feats made of other achievements, and the Feast of Winter Veil.
- **Legacy**: WoW: Forever's own Legacy challenges (dungeons included), folded in without doubling up.
  Challenges the addon already covers link to the matching category.
- **Progress you already have counts.** Levels, gold, kills, quests and explored areas from before you
  installed are picked up, but unlock quietly, so they don't flood the guild feed.
- **Guild Feed** (an IRC-style chat window), **Leaderboard**, **Statistics** and **Recruitment** pages.
- **Characters**: every character on your account, with what each has earned (even alts in another
  guild). Read from your own saved data, so an alt only needs to have logged in once.
- **Guild extras**: a weekly guild goal, "Almost There" (your closest achievements), who in the guild
  still needs a raid or attunement, what you have in common with a guildmate, titles by points, and
  guildmates' points in their unit tooltips.
- **Version check**: you're told when a guildmate has a newer version.
- **Achievement tracker** on screen (up to 5), search and filters, unlock pop-ups and guild chat
  announcements (can be turned off).
- **Chat links**: `[OA: Achievement Name]` turns into a clickable link for guildmates with the addon.
- A clean dark window you can drag to any size by its corner (the pages rearrange to fit), and
  scale from 70% to 140% with Shift+drag or the slider in the options. Size, scale and
  position are remembered.

Achievements are only ever earned by playing: there are no officer grants and no "guild firsts".
Each guild's data is kept separate and only shared over the guild addon channel. Renamed
characters keep their achievements; a renamed guild starts fresh (its data is filed under the name).

## Commands
| Command | What it does |
|---|---|
| `/oa` | Open or close the achievement window |
| `/oa feed` | Show or hide the guild feed window |
| `/oa recruit [name]` | Open the recruitment page, or log a recruit |
| `/oa list` | List every achievement and its id |
| `/oa debug` | Show what the addon reads for you |
| `/oa options` | Open the options (also under Esc > Options > AddOns) |
| `/oa report [channel]` | Post your points and latest achievement (guild by default) |
| `/oa version` | Your version, and how many guildmates have the addon |
| `/oa quests` | List the attunement and holiday quest ids with their names |
| `/oa verify` | Check every game id the addon uses, in the game (for bug reports) |
| `/oa unrecruit <name>` | (Officers) remove a recruit from the log |
| `/oa announce` / `toast` / `screenshot` / `minimap` | Toggle guild announcements, pop-ups, screenshots, the minimap button |
| `/oa sync` | Ask online guildmates for their achievements |

## For guild leaders
Settings such as officer ranks and the monthly recruiting goal are at the top of
`OpenAchievement/Achievements.lua` (`OA.CONFIG`). If you change them, share the whole folder so everyone
runs the same files.

## Repository layout
- `OpenAchievement/`: the addon itself (this is what goes in `Interface\AddOns`)
- `branding/`: logo, icon, banner and social-preview images
- `tests/`: Lua 5.1 compile, load, page-drawing and behaviour tests (need Python with `lupa`)

## License
[MIT](LICENSE)
