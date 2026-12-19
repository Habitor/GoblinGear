# Goblin Gear

You are a goblin contracted by comically evil overlords to clean up their dungeons after adventurers fail. Mop up the mess, mend the broken gear you find, then put on a cloak and Groucho glasses and sell it back to the next batch of heroes. Sabotage some of it, and those heroes (and their wallets) end up back in your dungeon.

Design notes live in Notion: [Goblin Gear](https://app.notion.com/p/Goblin-Gear-43b3fd1b50068004851ad54a10a4b46d).

## Running it

1. Install [Godot 4.7](https://godotengine.org/download) (standard build, no .NET needed).
2. In the Project Manager choose **Import**, pick this folder's `project.godot`, then press **Run** (F5).

All art is placeholder shapes drawn in code, so there are no assets to import.

## The vertical slice

One day is one full loop. You owe **Overlord Grimbald the Moderately Terrible 600 coin by day 7**.

| Phase | What you do | Controls |
| --- | --- | --- |
| **Dungeon cleaning** | 90 second timer. Scrub blood and slime, bonk slimes (they leave puddles), reset tripped traps, carry bodies to the chute, grab loose gear. Mess in **public** rooms costs 3x as much as mess in **private** rooms. Pay is up to 80 coin plus a spotless bonus. | WASD / arrows move, hold Space to scrub, E to interact (hold E on traps) |
| **Workshop** | Sew torn gear (cloth and leather) with the tracing minigame. Metal and wood gear needs stations you don't own yet, so it can only be scrapped. Mended gear can be **sabotaged**. | Mouse: hold the left button and trace the tear |
| **Market: preparation** | Place gear on a 6x4 display grid. Items of the same material (cloth, leather) touching each other sell for +10% per neighbour, up to +30%. | Click item, click cell. R rotates. Right-click takes an item back. "Auto-arrange" does it for you. |
| **Market: sales** | 4 or more customers (more with reputation) from 4 types: Rookie Knight, Grizzled Ranger, Shifty Rogue, Pampered Paladin. They tell you what they need; click items to recommend them. | Click items, then "Recommend selected" |
| **Market: shopping** | One upgrade per phase: Industrial Mop, Silver Needle, Folding Table Extension. | Click "Buy" |
| **End of day** | Pay the overlord, read the gossip about who survived. | |

## Design decisions made for the slice

These fill gaps in the design notes so the loop could be built. All are easy to change, and most live as constants at the top of a script.

- **Time structure:** one day per loop, a 600 coin debt, a day 7 deadline. Missing it, or getting run out of town, ends the run. (`scripts/autoload/game.gd`)
- **Sabotage payoff:** when a buyer of sabotaged gear falls, their body appears in the next dungeon, named, carrying the gear you sold them plus extra loot based on how rich they were. The dungeon intro calls them out. The end-of-day gossip says who didn't come back.
- **Survival odds:** 15% base for a Quest, 30% for a Delve, plus up to 20% for poor quality, plus 55% if anything was sabotaged.
- **Quest vs Delve:** Quest customers care more about quality when paying (0.3x to 1.3x of base value). Delvers pay a flatter 0.5x to 1.1x but are twice as likely to die.
- **Suspicion:** a visible meter at the market. Each customer who spots sabotage adds 30 and walks off without buying. It cools by 10 overnight. At 100 you are run out of town. Each customer type has its own chance to spot it, from 10% (Paladin) to 60% (Rogue).
- **Sales mismatch:** an exact match pays full price. A partial match (extra item or missing item) leads to a haggle at 70% for the matching items if the customer is patient enough, otherwise they leave. No matching items at all and they leave.
- **Repair quality:** sewing quality is coverage squared, times accuracy, plus a small speed bonus. Under 35% the item is ruined and scrapped. Quality tiers: Shoddy, Decent (50%), Fine (70%), Masterwork (90%).

## Project layout

```
scenes/main.tscn            Entry scene, runs the day loop (scripts/main.gd)
scripts/autoload/game.gd    Run state: coin, debt, inventory, suspicion, pricing, survival rolls
scripts/data/               Item and customer catalogues
scripts/dungeon/            Cleaning phase (level, goblin, slimes, mess tasks)
scripts/workshop/           Repair list and the sewing minigame
scripts/market/             Stall grid, sales and the upgrade shop
scripts/flow/               Title, end-of-day summary, end screens
tests/smoke_test.tscn       Headless test that plays a full day
tests/screenshots.tscn      Renders each screen to PNG (needs a display)
```

## Tests

```
godot --headless --path . --import
godot --headless --path . res://tests/smoke_test.tscn
```

The smoke test drives every phase through its public functions: it cleans the whole dungeon, checks every room is reachable, sews every item, sells to every customer, and checks that a sabotaged buyer turns up dead in the next dungeon. It prints `RESULT: PASS` and exits with code 0.

## Screenshots

| | |
| --- | --- |
| ![Dungeon](docs/screenshots/2_dungeon_play.png) | ![Sewing](docs/screenshots/6_sewing_result.png) |
| ![Workshop](docs/screenshots/7_workshop_after.png) | ![Market](docs/screenshots/9_market_sales.png) |
