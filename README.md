# TrepGathering

Fishing, Herbalism, Mining and Skinning companion for **WoW Forever** (Interface 16001). Fishing is built in (one-key fishing, lures, food, session and lifetime catches, where to fish); it switches itself off if the standalone TrepAngler addon is loaded.

Install **TrepDB** alongside it for the farming places.

- **Find a resource**: pick any herb, ore, leather or hide and see where to farm it, ranked by estimated amount per hour, with alternate zones and sub-areas. Start a route with one click.
- **Routes**: numbered points and lines on the world map, nearby points on the minimap, and a HUD arrow with the distance to the next point. It moves to the next point automatically when you get close. TomTom is used too if it's installed.
- **Skill tooltips**: herb and ore nodes and beast corpses show the profession in its difficulty color (red, orange, yellow, green, grey), your skill, and the skill the node or beast needs.
- **HUD**: start or end a session by hand (it also starts on your first gather), totals for each profession you know, value and gold per hour, and a scrollable log of every gather with its value.
- **Tracking**: turns Find Herbs or Find Minerals on automatically (pick one; the whole feature can be switched off).
- **Sessions**: gathers, value (Goldwright, TSM, Auctionator or vendor) and gold per hour, plus a lifetime total. Your own rate on a route replaces the estimate after 20 minutes.

Commands: `/tg` (window), `/tg find <item>`, `/tg hud`, `/tg next`, `/tg stop`, `/tg end`, `/tg config`, `/tg fish` (card), `/tg fish find`, `/tg fish key`.

## How the estimate works
Nodes: `nodes/hr = 3600 × nodes up at once / (max(loop time, respawn) + gather time × nodes up)`, then × the average items per node.
Skinning: `skins/hr = min(3600 / (kill time + walk per beast), beasts × 3600 / respawn)`, then × that beast's items per skin (the Forever count, else CMaNGOS).
Real respawn timers and competition from other players aren't published anywhere, so treat the numbers as a ranking, not a promise.

## Data and credits (see NOTICE)
Farming places come from the **TrepDB** addon (optional dependency; install it alongside). Without it, TrepGathering
still loads: fishing, the HUD, sessions and skill tooltips work, and Find a resource says TrepDB is missing. TrepDB's
README lists its sources: **Data from ForeverDB.net (https://foreverdb.net)**, Polestar (GPL-3.0), Drop Tables contributors
(https://github.com/valcheffnet/DropTables, CC BY-SA 4.0) via forever-db (GPL-3.0), and CMaNGOS classic-db (GPL-3.0).
`Data_Fallback.lua` keeps a copy of TrepDB's skill thresholds and zone names. Fishing zone data is Polestar's
fishing-waters (GPL-3.0). Skill thresholds: warcraft.wiki.gg Forever herbalism and mining pages (CC BY-SA 4.0).

License: GPL-3.0. World of Warcraft is a trademark of Blizzard Entertainment.
