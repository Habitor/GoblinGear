extends RefCounted
## Builds a random dungeon layout for a size (small, medium, large).
##
## Rooms sit on a grid of slots and are joined by corridors along a random
## spanning tree, plus a few extra loops. The Gate House (entrance) is public.
## Private rooms are added as needed: Maintenance Room and Disposal Room
## always, Trap Room when a feature needs trap parts, Barracks when there
## are Mobs. Advanced features are re-rolled on every clean for now.

const SIZES := {
	"small": {"label": "Small", "rooms": [5, 7], "advanced": [1, 2], "time": 180.0, "pay": 60, "grid": Vector2i(4, 3), "per_feature": 2},
	"medium": {"label": "Medium", "rooms": [8, 12], "advanced": [2, 3], "time": 300.0, "pay": 100, "grid": Vector2i(5, 4), "per_feature": 3},
	"large": {"label": "Large", "rooms": [13, 16], "advanced": [3, 4], "time": 480.0, "pay": 150, "grid": Vector2i(6, 4), "per_feature": 4},
}

## Found in every dungeon (a custom dungeon can switch them off).
const BASIC_FEATURES := {
	"blood": {"name": "Blood Stains", "tag": "Puddle", "desc": "Mop them up."},
	"footprints": {"name": "Footprints", "tag": "", "desc": "A quick scrub."},
	"corpses": {"name": "Corpses", "tag": "", "desc": "Drag them to the Disposal Room."},
	"broken_gear": {"name": "Broken Gear", "tag": "", "desc": "Walk over it to collect it."},
}

## Advanced features, all equally likely to be rolled.
const FEATURES := {
	"tripwires": {"name": "Tripwires", "tag": "Trap", "desc": "Restring wire between two posts. Fresh wire is in the Trap Room."},
	"runes": {"name": "Runes", "tag": "Trap", "desc": "Redraw smudged runes with ritual chalk from the Trap Room. Don't step on them."},
	"pit_trap": {"name": "Pit Trap", "tag": "Trap", "desc": "Crank the pit cover closed. Walking onto a pit drops you in, set or not."},
	"torches": {"name": "Torches", "tag": "", "desc": "Relight torches with the lit torch from the Maintenance Room."},
	"sleep_darts": {"name": "Sleep Darts", "tag": "Trap", "desc": "Reload dart launchers with darts from the Trap Room. Mind the pressure plate."},
	"slimes": {"name": "Slimes", "tag": "Monster", "desc": "Harmless, but they leave slippery trails. Three bonks with the mop."},
	"mobs": {"name": "Mobs", "tag": "Monster", "desc": "The Overlord's minions. Bribe them (E) to wait in the Barracks."},
	"reanimator": {"name": "Reanimator", "tag": "Disposal/Monster", "desc": "Bodies you dispose of get back up and wander around, tracking mess."},
	"gluttony_demon": {"name": "Gluttony Demon", "tag": "Disposal", "desc": "Eats the bodies. Sprays blood all over the Disposal Room while it does."},
	"animated_armor": {"name": "Animated Armor", "tag": "", "desc": "Find the scattered armor pieces and put the suit back on its stand."},
	"spilled_treasure": {"name": "Spilled Treasure", "tag": "", "desc": "Grab the sack from the Maintenance Room, scoop up the gold, refill the chest."},
	"breakable_pots": {"name": "Breakable Pots", "tag": "", "desc": "Anything that touches a pot smashes it, and the dark goo inside needs mopping."},
	"head_golf": {"name": "Head Golf", "tag": "", "desc": "Hold click next to the head to charge, let go to putt it into the Disposal Room."},
	"rats": {"name": "Rats", "tag": "Monster", "desc": "Set down cages from the Maintenance Room, herd the rats in, bring them back."},
	"furniture": {"name": "Furniture", "tag": "", "desc": "Hold E to set it upright, then push it back onto its outline."},
	"flamethrowers": {"name": "Flamethrowers", "tag": "Trap", "desc": "Time your way through the flames and pull the lever. Mind the pressure plate."},
	"sentient_mold": {"name": "Sentient Mold", "tag": "Puddle", "desc": "Keeps spreading until every last bit is mopped up."},
	"unbound_spirits": {"name": "Unbound Spirits", "tag": "Monster", "desc": "Find the totem of the same color, then chase the spirit down and press E."},
}

## There's only one Disposal Room, so only one of these at a time.
const DISPOSAL_VARIANTS := ["reanimator", "gluttony_demon"]
## Features that leave nothing to clean when they're the only ones switched on.
const NO_MESS_ALONE := ["broken_gear", "reanimator", "gluttony_demon"]

const CUSTOM_MIN_PUBLIC := 2
const CUSTOM_MAX_PUBLIC := 14
## Extra seconds for each advanced feature beyond what the size normally has.
const CUSTOM_EXTRA_TIME := 30.0

const TRAP_ROOM_FEATURES := ["tripwires", "runes", "sleep_darts"]

const SLOT := Vector2(400, 330)
const MARGIN := Vector2(80, 80)
const CORRIDOR_WIDTH := 72.0
const CORRIDOR_OVERLAP := 30.0

const PUBLIC_NAMES := [
	"Treasure Room", "Hallway", "Sacrificial Chamber", "Catacombs", "Throne Room", "Armory",
	"Crypt", "Torture Chamber", "Great Hall", "Library of Doom", "Guard Post", "Feasting Hall",
	"Ossuary", "Idol Chamber", "Hall of Mirrors", "Collapsed Hallway", "Vault",
]

const PRIVATE_ROOMS := {
	"maintenance": "Maintenance Room",
	"disposal": "Disposal Room",
	"trap": "Trap Room",
	"barracks": "Barracks",
}

const DIRS := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]


## Pick the advanced features for one clean.
static func roll_features(size_id: String, rng: RandomNumberGenerator) -> Array:
	var s: Dictionary = SIZES[size_id]
	var count := rng.randi_range(s.advanced[0], s.advanced[1])
	var pool: Array = FEATURES.keys()
	var picked: Array = []
	while picked.size() < count:
		var f: String = pool[rng.randi_range(0, pool.size() - 1)]
		pool.erase(f)
		if DISPOSAL_VARIANTS.has(f):
			for v in DISPOSAL_VARIANTS:
				pool.erase(v)
		picked.append(f)
	return picked


static func private_rooms_for(features: Array) -> Array:
	var out := ["maintenance", "disposal"]
	for f in TRAP_ROOM_FEATURES:
		if features.has(f):
			out.append("trap")
			break
	if features.has("mobs"):
		out.append("barracks")
	return out


## Returns {size, rooms, corridors, edges, features, basics, disposal_type,
## world_size, entrance, time, pay}. Pass `forced_features` to skip the roll
## (tests).
static func generate(size_id: String, rng: RandomNumberGenerator, forced_features: Array = []) -> Dictionary:
	var s: Dictionary = SIZES[size_id]
	var features: Array = forced_features.duplicate() if not forced_features.is_empty() else roll_features(size_id, rng)
	var n_rooms := rng.randi_range(s.rooms[0], s.rooms[1])
	# Keep at least three public rooms to make a mess in.
	n_rooms = clampi(maxi(n_rooms, private_rooms_for(features).size() + 3), s.rooms[0], s.rooms[1])
	return _build(size_id, rng, features, BASIC_FEATURES.keys(), n_rooms)


## A dungeon with exactly `public_rooms` public rooms and exactly the
## `enabled` features (basic and advanced). Private rooms come on top.
static func generate_custom(public_rooms: int, enabled: Array, rng: RandomNumberGenerator) -> Dictionary:
	var size_id := size_for_public_rooms(public_rooms)
	var features: Array = FEATURES.keys().filter(func(f): return enabled.has(f))
	var basics: Array = BASIC_FEATURES.keys().filter(func(f): return enabled.has(f))
	var out := _build(size_id, rng, features, basics, public_rooms + private_rooms_for(features).size())
	out.time = custom_time(public_rooms, enabled)
	return out


## Which size's time limit and feature counts a custom dungeon borrows.
static func size_for_public_rooms(n: int) -> String:
	if n <= 4:
		return "small"
	return "medium" if n <= 9 else "large"


static func custom_time(public_rooms: int, enabled: Array) -> float:
	var s: Dictionary = SIZES[size_for_public_rooms(public_rooms)]
	var n := FEATURES.keys().filter(func(f): return enabled.has(f)).size()
	return s.time + maxi(0, n - s.advanced[1]) * CUSTOM_EXTRA_TIME


static func _build(size_id: String, rng: RandomNumberGenerator, features: Array, basics: Array, n_rooms: int) -> Dictionary:
	var s: Dictionary = SIZES[size_id]
	var privates := private_rooms_for(features)
	var grid: Vector2i = s.grid

	# Grow a random tree over the grid.
	var start := Vector2i(rng.randi_range(0, grid.x - 1), rng.randi_range(0, grid.y - 1))
	var cells: Array = [start]
	var edges: Array = []
	var guard := 0
	while cells.size() < n_rooms and guard < 5000:
		guard += 1
		var from: Vector2i = cells[rng.randi_range(0, cells.size() - 1)]
		var dir: Vector2i = DIRS[rng.randi_range(0, 3)]
		var to: Vector2i = from + dir
		if to.x < 0 or to.y < 0 or to.x >= grid.x or to.y >= grid.y or cells.has(to):
			continue
		cells.append(to)
		edges.append([cells.find(from), cells.size() - 1])
	# A few loops so the goblin has shortcuts.
	for i in cells.size():
		for j in range(i + 1, cells.size()):
			var a: Vector2i = cells[i]
			var b: Vector2i = cells[j]
			if absi(a.x - b.x) + absi(a.y - b.y) == 1 and not _has_edge(edges, i, j) and rng.randf() < 0.2:
				edges.append([i, j])

	# Room rectangles
	var rooms: Array = []
	for i in cells.size():
		var c: Vector2i = cells[i]
		var w := rng.randf_range(240, 320)
		var h := rng.randf_range(200, 250)
		var center := MARGIN + Vector2(c) * SLOT + SLOT / 2.0 + Vector2(rng.randf_range(-15, 15), rng.randf_range(-12, 12))
		rooms.append({"id": i, "cell": c, "rect": Rect2(center - Vector2(w, h) / 2.0, Vector2(w, h)), "public": true, "kind": "public", "name": ""})

	# Entrance and private rooms. Every public room must be reachable through
	# other public rooms, so private rooms are always peeled off as leaves of
	# the spanning tree of rooms that are still public.
	rooms[0].name = "Gate House"
	rooms[0].kind = "entrance"
	var tree: Array = edges.slice(0, cells.size() - 1)
	var public_ids: Array = range(cells.size())
	for p in privates:
		var leaves: Array = []
		for id in public_ids:
			if id == 0:
				continue
			var deg := 0
			for e in tree:
				if (e[0] == id and public_ids.has(e[1])) or (e[1] == id and public_ids.has(e[0])):
					deg += 1
			if deg <= 1:
				leaves.append(id)
		var idx: int = leaves[rng.randi_range(0, leaves.size() - 1)]
		public_ids.erase(idx)
		rooms[idx].public = false
		rooms[idx].kind = p
		rooms[idx].name = PRIVATE_ROOMS[p]
	var names: Array = PUBLIC_NAMES.duplicate()
	for i in range(names.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = names[i]
		names[i] = names[j]
		names[j] = tmp
	for r in rooms:
		if r.name == "":
			r.name = names.pop_front()
	# Spilled treasure wants a Treasure Room to put the chest in.
	if features.has("spilled_treasure"):
		var has_treasure := rooms.any(func(r): return r.name == "Treasure Room")
		if not has_treasure:
			for r in rooms:
				if r.kind == "public":
					r.name = "Treasure Room"
					break

	# Corridors
	var corridors: Array = []
	for e in edges:
		var a: Dictionary = rooms[e[0]]
		var b: Dictionary = rooms[e[1]]
		corridors.append({"rect": _corridor(a.rect, b.rect), "public": a.public and b.public, "a": e[0], "b": e[1]})

	var disposal_type := "pit"
	if features.has("reanimator"):
		disposal_type = "reanimator"
	elif features.has("gluttony_demon"):
		disposal_type = "gluttony_demon"

	var world := MARGIN * 2.0 + Vector2(grid) * SLOT
	return {
		"size": size_id,
		"rooms": rooms,
		"corridors": corridors,
		"edges": edges,
		"features": features,
		"basics": basics,
		"disposal_type": disposal_type,
		"world_size": world,
		"entrance": 0,
		"time": s.time,
		"pay": s.pay,
	}


static func _has_edge(edges: Array, i: int, j: int) -> bool:
	for e in edges:
		if (e[0] == i and e[1] == j) or (e[0] == j and e[1] == i):
			return true
	return false


static func _corridor(a: Rect2, b: Rect2) -> Rect2:
	var ca := a.get_center()
	var cb := b.get_center()
	if absf(ca.x - cb.x) > absf(ca.y - cb.y):
		var left := a if ca.x < cb.x else b
		var right := b if ca.x < cb.x else a
		var y0 := maxf(left.position.y, right.position.y)
		var y1 := minf(left.end.y, right.end.y)
		var y := (y0 + y1) / 2.0
		var x0 := left.end.x - CORRIDOR_OVERLAP
		var x1 := right.position.x + CORRIDOR_OVERLAP
		return Rect2(x0, y - CORRIDOR_WIDTH / 2.0, x1 - x0, CORRIDOR_WIDTH)
	var top := a if ca.y < cb.y else b
	var bottom := b if ca.y < cb.y else a
	var x0 := maxf(top.position.x, bottom.position.x)
	var x1 := minf(top.end.x, bottom.end.x)
	var x := (x0 + x1) / 2.0
	var y0 := top.end.y - CORRIDOR_OVERLAP
	var y1 := bottom.position.y + CORRIDOR_OVERLAP
	return Rect2(x - CORRIDOR_WIDTH / 2.0, y0, CORRIDOR_WIDTH, y1 - y0)
