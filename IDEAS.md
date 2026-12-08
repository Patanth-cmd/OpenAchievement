# Ideas and improvements

Brainstormed 2026-12-08. Effort: S = an afternoon or less, M = a day or two, L = bigger.
Every idea keeps to the design rules (earned only by playing, no duplicates with Legacy, past progress
unlocks quietly, per-guild, lightweight) unless a note says otherwise.

## Top picks (recommended order)
1. **Version handshake + sync throttling** (S). Put the addon version in the sync hello, tell players once
   when a guildmate has a newer version, cap message floods. Do it before the user base grows: every
   new achievement otherwise makes mixed-version guilds quietly disagree.
2. **CurseForge page + first-run onboarding** (S). Fix the achievement count (page says ~190; players see
   243 with Legacy), add screenshots, say up front that Questie + Legacy Forever unlock the zone
   achievements. One-time welcome card: "X unlocked quietly from your past - guildmates need the addon
   too - track up to 5", plus "guildmates with the addon: n / online".
3. **Winter Veil achievements** (M, timely - it's December). Snowballs thrown, Greatfather Winter /
   Metzen quests, holiday treats. A "Holidays" category shown only during the event. Adds reusable
   `quest` and `spellcount` kinds for later holidays and attunements. Check the quest/spell ids on Forever.
4. **"Feats & Oddities" + secret funny deaths** (S). About 20 achievements from statistics the addon already
   reads but nothing uses: flight paths, hearthstone uses, summons accepted, creatures killed, killing
   blows, auctions posted, gold looted/from quests, respecs; secret ones for falling deaths, Hogger,
   dungeon deaths. Check none is already a Legacy challenge.
5. **Player tooltip + "Almost there"** (S). Hovering a guildmate shows their OA points and latest unlock;
   the Summary page lists your 3-5 closest unearned achievements with a Track button.

## New achievements
- **Survival**: reach 60 with fewer than N deaths (deaths statistic; needs a "less than" check; only fair
  retroactively if the stat counted since character creation).
- **Quest-based kind**: attunements (Onyxia, Molten Core), class quests, famous chains - earlier
  completions detectable, so they unlock quietly. Check Legacy "Dungeons" doesn't already cover them.
- **Raid boss statistics** not already covered by Legacy.
- **Meta-achievements**, e.g. Royal Champion + Loremaster of Azeroth + World Explorer + Exalted x10.
- **Use the finished `chat` kind**: one harmless secret (e.g. say "For the guild!" in guild chat).

## Guild and social
- **Compare with a guildmate**: two columns from the Leaderboard click (M).
- **Weekly guild goals**: guild-wide unlocks this week, computed from synced data, no new messages;
  count only non-"old" unlocks (M).
- **Who still needs it**: on an achievement, list online guildmates who haven't got it - forms groups (S).
- **Cosmetic titles** shown only in OA links, tooltips and the leaderboard (M).

## UI and quality of life
- **Settings panel** in Interface Options for announce, toast, minimap, feed, scale, tracker,
  screenshot-on-unlock (S/M; check which options API the 1.60.1 client has).
- **Screenshot on unlock** option (S).
- **Statistics page links to the next achievement** each stat feeds (S).
- **Localization prep**: strings in one table; match raid bosses by encounter id, not English name (M).

## Release and growth
- **/oa report**: copyable block (version, client, guildmates with the addon, debug info) for bug reports;
  link GitHub Issues once the repo is public (S).
- **Compatibility pass**: ElvUI/pfUI skins, Prat/Chattynator (chat links), Questie, Leatrix; an LDB
  launcher for Titan Panel/ChocolateBar users (S/M).

## Notes from the review of the code
- Leaderboard "n / total" uses a total that includes Legacy-generated achievements, which can differ per
  player, so totals aren't comparable across guildmates.
