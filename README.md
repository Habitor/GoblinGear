# Goblin Gear

You are a goblin contracted by comically evil overlords to clean up their dungeons after adventurers fail. Mop up the mess, mend the broken gear you find, then put on a cloak and Groucho glasses and sell it back to the next batch of heroes. Sabotage some of it, and those heroes (and their wallets) end up back in your dungeon.

Design notes live in Notion: [Goblin Gear](https://app.notion.com/p/Goblin-Gear-43b3fd1b50068004851ad54a10a4b46d).

## Running it

1. Install [Godot 4.7](https://godotengine.org/download) (standard build, no .NET needed).
2. In the Project Manager choose **Import**, pick this folder's `project.godot`, then press **Run** (F5).

All art is placeholder shapes drawn in code, so there are no assets to import.

## Tutorial

A new game opens with the story card: you name your "character" (a humble hedge knight), then play them through a small dungeon. Walk in (WASD), beat the skeleton (three clicks; it swings back but can't hurt you), then hold E on the treasure chest. Click. Rumble. Boulder. Splat.

A secret door opens, the goblin steps out, and Braggus the Gremlin King talks you through the job: drag the knight's body to the Bottomless Pit (a dotted line shows the way), then mop up. Once you've mopped some blood and washed the mop in the Maintenance Room bucket, Braggus starts a 60 second timer. Pay is 10 coin, plus 5 if the dungeon is spotless before the timer runs out. Then it's on to the World Map. The knight's gear goes into your inventory.

The title screen has a **Skip tutorial** button for testing; it goes straight to the World Map.

Sounds (rumble, click, splat, clang) are placeholders synthesised in code (`scripts/audio/sfx.gd`).

## How a run works

The **World Map** is the hub. You owe **Overlord Grimbald the Moderately Terrible 600 coin by day 14**.

- **Dungeons** (one Small, one Medium, one Large): take a cleaning job. It uses the day, and afterwards you go straight to the Workshop. A cleaned dungeon reopens the day after.
- **Puddleby Market**: work your stall. It uses the day.
- **Your Workshop**: repair, sabotage and scrap gear. Free, any time.
- **Wait a day**, or pay the overlord, from the map.

## Dungeon Cleaning

Every clean builds a new random dungeon for that size, and rolls its advanced features fresh (testing mode; later dungeons will have fixed features).

| Size | Rooms | Advanced features | Rare cap | Time | Reward |
| --- | --- | --- | --- | --- | --- |
| Small | 5 to 7 | 1 to 2 | 1 | 3 min | up to 60 |
| Medium | 8 to 12 | 2 to 3 | 1 | 5 min | up to 100 |
| Large | 13 to 16 | 3 to 4 | 2 | 8 min | up to 150 |

Each advanced-feature pick has a 30% chance to be rare while the cap allows. Every public room can be reached through other public rooms. Mess in **public** rooms counts 3x; **private** rooms 1x. A spotless clean earns a bonus.

**Private rooms:** every dungeon has a Maintenance Room (water bucket, lit torch, treasure sack) and exactly one Disposal Room (Bottomless Pit unless a rare variant rolled). A Trap Room (wire, chalk, darts) appears when Tripwires, Runes or Sleep Darts are present, and Barracks when there are Mobs.

**Basic features (always):** blood stains (puddles), footprints, corpses (dragging one leaves a blood trail), broken gear.

**Puddles** are slippery, make you track footprints when you walk out of them, and dirty the mop (about 11 seconds of scrubbing fills it). A full mop has to be washed by scrubbing the water bucket, which starts in the Maintenance Room. You can carry the bucket as equipment (E to pick up, E to set it down when nothing else is nearby to interact with). Slimes drip slime every ~110 px they travel, but never onto an existing puddle.

**Common features:** Tripwires, Runes, Pit Trap, Torches, Sleep Darts, Slimes (three bonks), Mobs (bribe for 3 coin, taken from your pay).
**Rare features:** Reanimator, Gluttony Demon, Animated Armor, Spilled Treasure.
Monsters wander, track footprints through puddles and set off traps. Undead from the Reanimator roam the whole dungeon and don't count as mess themselves.

**Controls:** WASD move, click to swing the mop, hold click (or Space) to scrub, E to interact. Hold E on pit cranks, runes and dart launchers.

Overlords only name the dungeons and their Mobs for now.

## Workshop and Market

Unchanged from the first slice: the sewing minigame, sabotage and scrap in the Workshop; the display grid, four customer types, haggling, suspicion and the upgrade shop at the market.

## Project layout

```
scenes/main.tscn            Entry scene, runs the day loop (scripts/main.gd)
scripts/autoload/game.gd    Run state: coin, debt, inventory, suspicion, pricing, survival rolls
scripts/data/               Item and customer catalogues
scripts/world/world_map.gd  World Map hub
scripts/dungeon/            Cleaning phase: generator, runtime, goblin
scripts/dungeon/features/   One script per dungeon feature (puddles, traps, monsters, ...)
scripts/workshop/           Repair list and the sewing minigame
scripts/market/             Stall grid, sales and the upgrade shop
scripts/flow/               Title, story/name card and end screens
scripts/tutorial/           The tutorial dungeon and Braggus's dialog box
scripts/audio/sfx.gd        Placeholder sound effects made in code
tests/smoke_test.tscn       Headless test that plays a full day
tests/screenshots.tscn      Renders each screen to PNG (needs a display)
```

## Tests

```
godot --headless --path . --import
godot --headless --path . res://tests/smoke_test.tscn
```

The smoke test checks 450 generated layouts against the size, feature and private-room rules, checks every room is reachable, exercises each trap and feature, and runs a bot that cleans dungeons of every size to spotless with every feature turned on. It also plays the tutorial twice (finishing in time and running out of time) and runs the World Map flow, Workshop and Market. It prints `RESULT: PASS` and exits with code 0.

## Screenshots

| | |
| --- | --- |
| ![World Map](docs/screenshots/world_map.png) | ![Dungeon intro](docs/screenshots/dungeon_intro.png) |
| ![Tutorial name](docs/screenshots/tutorial_name.png) | ![Boulder](docs/screenshots/tutorial_boulder.png) |
| ![Braggus](docs/screenshots/tutorial_braggus.png) | ![Path to the pit](docs/screenshots/tutorial_pit_path.png) |
| ![Medium dungeon](docs/screenshots/dungeon_medium.png) | ![Large dungeon](docs/screenshots/dungeon_large.png) |
