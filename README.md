# Goblin Gear

You are a goblin contracted by comically evil overlords to clean up their dungeons after adventurers fail. Mop up the mess, mend the broken gear you find, then put on a cloak and Groucho glasses and sell it back to the next batch of heroes. Sabotage some of it, and those heroes (and their wallets) end up back in your dungeon.

Design notes live in Notion: [Goblin Gear](https://app.notion.com/p/Goblin-Gear-43b3fd1b50068004851ad54a10a4b46d).

## Running it

1. Install [Godot 4.7](https://godotengine.org/download) (standard build, no .NET needed).
2. In the Project Manager choose **Import**, pick this folder's `project.godot`, then press **Run** (F5).

All art is placeholder shapes drawn in code; the only imported asset is the title font.

## Main menu

**New Game** starts the story and tutorial, **Skip Tutorial** goes straight to the World Map, **Options** has the audio volume slider (remembered between sessions), and **Exit Game** quits.

The title font is [New Rocker](https://fonts.google.com/specimen/New+Rocker), under the SIL Open Font License (`assets/fonts/new_rocker_OFL.txt`).

## Tutorial

A new game opens with the story card: you name your "character" (a humble hedge knight), then play them through a small dungeon. Walk in (WASD), beat the skeleton (three clicks; it swings back but can't hurt you), then hold E on the treasure chest. Click. Rumble. Boulder. Splat.

A secret door opens, the goblin steps out, and Braggus the Gremlin King talks you through the job: drag the knight's body to the Bottomless Pit (a dotted line shows the way), then mop up. Once you've mopped some blood and washed the mop in the Maintenance Room bucket, Braggus starts the clock. Pay is 10 coin, plus 5 if the dungeon is spotless within 60 seconds; after that you can take as long as you like. Then it's on to the World Map. The knight's gear goes into your inventory.

The main menu has a **Skip Tutorial** button for testing; it goes straight to the World Map.

Sounds (rumble, click, splat, clang) are placeholders synthesised in code (`scripts/audio/sfx.gd`).

## How a run works

The **World Map** is the hub. You owe **Overlord Grimbald the Moderately Terrible 600 coin**. There's no deadline.

- **Dungeons** (one Small, one Medium, one Large): take a cleaning job. It uses the day, and afterwards you go straight to the Workshop. A cleaned dungeon reopens the day after.
- **Puddleby Market**: work your stall. It uses the day.
- **Your Workshop**: repair, sabotage and scrap gear. Free, any time.
- **Custom Dungeon**: practice in a dungeon you set up yourself. Free, any time.
- **Wait a day**, or pay the overlord, from the map.

## Dungeon Cleaning

Every clean builds a new random dungeon for that size, and rolls its advanced features fresh (testing mode; later dungeons will have fixed features).

| Size | Rooms | Advanced features | Reward | Speed bonus |
| --- | --- | --- | --- | --- |
| Small | 5 to 7 | 1 to 2 | up to 60 | up to 45, gone after 3 min |
| Medium | 8 to 12 | 2 to 3 | up to 100 | up to 75, gone after 5 min |
| Large | 13 to 16 | 3 to 4 | up to 150 | up to 120, gone after 8 min |

Every advanced feature is equally likely to be picked. Every public room can be reached through other public rooms. Mess in **public** rooms counts 3x; **private** rooms 1x.

There's no time limit. The job ends when the dungeon is spotless, or when you press Q and choose to leave with what's done. A spotless clean earns 20% extra, plus the speed bonus: 1 coin for every 4 seconds left on the bonus clock. Leaving early pays for what's clean, with no bonus.

**Private rooms:** every dungeon has a Maintenance Room (water bucket, lit torch, treasure sack, rat cages) and exactly one Disposal Room (Bottomless Pit unless the Reanimator or Gluttony Demon rolled). A Trap Room (wire, chalk, darts) appears when Tripwires, Runes or Sleep Darts are present, and Barracks when there are Mobs.

**Basic features (always):** blood stains (puddles), footprints, corpses (dragging one leaves a blood trail), broken gear.

**Puddles** are slippery, make you track footprints when you walk out of them, and dirty the mop (about 11 seconds of scrubbing fills it). A full mop has to be washed by scrubbing the water bucket, which starts in the Maintenance Room. You can carry the bucket as equipment (E to pick up, E to set it down when nothing else is nearby to interact with). Slimes drip slime every ~110 px they travel, but never onto an existing puddle.

**Advanced features:**

| Feature | What to do |
| --- | --- |
| Tripwires, Runes, Pit Trap, Sleep Darts | Reset the trap (wire, chalk and darts are in the Trap Room), then don't set it off again |
| Flamethrowers | Two curtains of fire flick on and off. Slip through, pull the lever, keep off the pressure plate |
| Torches | Relight them with the lit torch |
| Slimes | Three bonks |
| Mobs | Bribe for 3 coin, taken from your pay |
| Rats | They run from you. Set down a cage, herd one in, bring the cage back to the Maintenance Room |
| Unbound Spirits | Up to three (cyan, magenta, lime). Find the matching totem, chase the spirit, press E. They drip ectoplasm |
| Sentient Mold | A puddle that keeps spreading (one patch every 3 seconds, 45 at most) until it's all mopped up |
| Breakable Pots | Anything that touches one smashes it into dark goo. Whole pots aren't mess; a few start out smashed |
| Head Golf | Hold click next to the head to charge, let go to putt it away from you, into the Disposal Room fixture |
| Furniture | Hold E to set it upright, then push it onto its outline. Holding E while backing away pulls it |
| Animated Armor | Carry the scattered pieces back to the stand |
| Spilled Treasure | Scoop up the gold with the sack and refill the chest |
| Reanimator, Gluttony Demon | Replace the Bottomless Pit (one or the other) |

Monsters wander, track footprints through puddles and set off traps. Undead from the Reanimator roam the whole dungeon and don't count as mess themselves.

**Controls:** WASD move, click to swing the mop, hold click (or Space) to scrub, E to interact, Q to leave. Hold E on pit cranks, runes and dart launchers.

### Custom Dungeon

Pick it on the World Map, set the number of public rooms (2 to 14) with the slider, and tick any mix of basic and advanced features. Private rooms are added to fit. It's practice: it doesn't use a day, pays nothing and keeps no gear, and your settings stay for the next try. There's no time limit.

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
scripts/settings.gd         Player settings (audio volume)
scripts/flow/               Main menu, story/name card and end screens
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

The smoke test checks 450 generated layouts against the size, feature and private-room rules, checks every room is reachable, exercises each trap and feature, and runs a bot that cleans dungeons of every size to spotless with every feature turned on, plus a custom dungeon for each feature on its own. It also plays the tutorial twice (with and without the speed bonus) and runs the World Map flow, Workshop and Market. It prints `RESULT: PASS` and exits with code 0.

## Screenshots

| | |
| --- | --- |
| ![Main menu](docs/screenshots/main_menu.png) | ![Options](docs/screenshots/options.png) |
| ![World Map](docs/screenshots/world_map.png) | ![Dungeon intro](docs/screenshots/dungeon_intro.png) |
| ![Tutorial name](docs/screenshots/tutorial_name.png) | ![Boulder](docs/screenshots/tutorial_boulder.png) |
| ![Braggus](docs/screenshots/tutorial_braggus.png) | ![Path to the pit](docs/screenshots/tutorial_pit_path.png) |
| ![Custom dungeon](docs/screenshots/custom_dungeon.png) | ![New features](docs/screenshots/new_features.png) |
| ![Medium dungeon](docs/screenshots/dungeon_medium.png) | ![Large dungeon](docs/screenshots/dungeon_large.png) |
