# TrepGathering

**Fishing, Herbalism, Mining and Skinning companion for WoW Forever.** Find where to farm any resource, follow a route to it, see at a glance which nodes you can gather, and track what each session is worth. Fishing is built in.

> **Install TrepDB alongside it** for the farming places. Without TrepDB, TrepGathering still loads: fishing, the HUD, sessions and skill tooltips all work, and Find a resource tells you TrepDB is missing.

## Features

### Profession cards
Your Herbalism, Mining, Skinning and Fishing skill sit along the top of the window as cards with a progress bar. Hover a card to see what your next rank needs and the nearest trainers for your faction, with zone and coordinates. Click it for an arrow to the nearest one.

### Find a resource
Pick any herb, ore, leather or hide and see where to farm it, ranked by estimated amount per hour, with alternate zones and sub-areas. Start a route with one click.

A **skill** column shows the skill range for each item and place, from the skill you can start gathering at to the skill where it turns grey (for example `100-200`), colored by how it is for you right now.

### Routes
- Numbered points and lines on the world map, and nearby points on the minimap.
- A HUD arrow with the distance to the next point. It moves on to the next point automatically when you get close.
- A popup arrow to the next point appears when a route starts. If TomTom is loaded, TomTom's own arrow is used instead (you can pick TrepGathering's arrow or none in Settings).

### Skill tooltips
Herb and ore nodes and beast corpses show the profession in its difficulty color, your skill, and the four skill steps as colored numbers, for example `210 | 235 | 275 | 310`. The first number is red until you can gather it, then orange; the others are yellow, green and grey.

### HUD and sessions
- Start or end a session by hand, or let it start on your first gather (you can turn that off in Settings).
- A **floating gathering button** (just right of the middle of your screen to start with): left-click shows or hides the gathering HUD, right-click starts or ends a session. It glows while a session runs. With TrepArmory 0.2.0 or newer it can sit on the Armory Bar instead.
- Lock the gathering HUD, the Fishing HUD and the floating button in place, from their title bars or in Settings. You can also stop the HUD popping up by itself.
- Totals for each profession you know, the session's value and gold per hour, plus a lifetime total.
- A scrollable log of every gather with its value.
- Prices come from Goldwright, TradeSkillMaster or Auctionator, whichever you have, otherwise the vendor price.
- After 20 minutes on a route, your own rate replaces the estimate.
- **Your spots** lists where your gathering sessions started, most sessions first, with the top three marked.

### Tracking
Turns Find Herbs or Find Minerals on automatically. Pick one, or switch the feature off.

### Fishing
- One-key fishing, plus keys for lures, food and switching back to your weapons.
- A loud splash alert so you don't miss a bite.
- A Fishing HUD with your fishing buttons and session. It shows while a fishing pole is equipped and hides when you put your weapons back on (the session carries on until its idle timeout). Open it by hand from the bottom of the TrepGathering window and it stays until you close it.
- Fishing sessions, session and lifetime catches, your own spots, and where to fish (under the guide, next to Find a resource).
- If the standalone TrepAngler addon is enabled, the fishing module switches itself off so the two don't clash.

### Settings
Gathering, Fishing and General tabs.

## Commands

| Command | What it does |
| --- | --- |
| `/tg` | Open or close the window |
| `/tg find <item>` | Find where to farm an item |
| `/tg hud` | Show or hide the HUD |
| `/tg next` | Skip to the next route point |
| `/tg stop` | Stop the route |
| `/tg end` | End the gathering session |
| `/tg config` | Open settings |
| `/tg fish` | Open or close the Fishing HUD |
| `/tg fish find` | Where to fish |
| `/tg fish key` | Set your fishing key |
| `/tg fish loud` | Turn the loud splash alert on or off |
| `/tg fish end` | End the fishing session |
| `/tg fish config` | Fishing settings |

`/trepgathering` works in place of `/tg`. Key bindings for the window, HUD, next point and the fishing keys are under **Key Bindings → AddOns**.

## How the estimate works
- **Nodes:** nodes per hour = 3600 × nodes up at once ÷ (the longer of loop time and respawn time + gather time × nodes up), then × the average items per node.
- **Skinning:** skins per hour = the smaller of 3600 ÷ (kill time + walk time per beast) and beasts × 3600 ÷ respawn time, then × that beast's items per skin (the Forever count, else CMaNGOS).

Real respawn timers and competition from other players aren't published anywhere, so treat the numbers as a ranking, not a promise. You can change the travel speed, gather time and kill time in Settings.

## Optional addons
- **TrepDB**: farming places (strongly recommended).
- **TomTom**: its arrow guides you along routes.
- **TrepArmory** (0.2.0 or newer): the gathering button can sit on its Armory Bar.
- **Goldwright**, **TradeSkillMaster** or **Auctionator**: item prices.

## Data and credits
- Farming places come from the **TrepDB** addon, which lists its own sources: Data from ForeverDB.net (https://foreverdb.net), Polestar (GPL-3.0), Drop Tables contributors (https://github.com/valcheffnet/DropTables, CC BY-SA 4.0) via forever-db (GPL-3.0), and CMaNGOS classic-db (GPL-3.0).
- A copy of TrepDB's skill thresholds and zone names is built in as a fallback.
- Fishing zone data: Polestar fishing-waters (GPL-3.0).
- Herbalism and mining skill thresholds: warcraft.wiki.gg Forever herbalism and mining pages (CC BY-SA 4.0).
- Trainer locations: Warcraft Tavern's WoW Forever profession trainer guide (facts only).

## License
GPL-3.0. Source code: https://github.com/TrepGaming/TrepGathering

World of Warcraft is a trademark of Blizzard Entertainment, Inc. TrepGathering is not affiliated with or endorsed by Blizzard Entertainment, ForeverDB.net or the other projects above.
