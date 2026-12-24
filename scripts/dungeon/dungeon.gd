extends Node2D
## Dungeon Cleaning phase.
##
## The layout and its advanced features are rolled fresh on every clean
## (see dungeon_generator.gd), or picked by the player for a custom dungeon,
## which is practice: no pay and no gear to keep. Mess left in public rooms costs three times as
## much as mess in private rooms.
##
## There's no time limit. The job ends when the dungeon is spotless, or when
## the player presses Q to leave with what's done. A spotless clean earns a
## speed bonus that shrinks as the clock runs.
##
## Controls: WASD move, click to swing the mop (bonk), hold the left mouse
## button (or Space) to scrub, E to interact (hold E on cranks, runes and
## launchers), Q to leave. The water bucket is carryable; scrub it to wash the mop.

signal finished(result: Dictionary)

const ItemDB = preload("res://scripts/data/item_db.gd")
const UI = preload("res://scripts/ui/ui.gd")
const Gen = preload("res://scripts/dungeon/dungeon_generator.gd")
const GoblinScript = preload("res://scripts/dungeon/goblin.gd")
const PuddleScript = preload("res://scripts/dungeon/features/puddle.gd")
const CorpseScript = preload("res://scripts/dungeon/features/corpse.gd")
const GearScript = preload("res://scripts/dungeon/features/gear.gd")
const SupplyScript = preload("res://scripts/dungeon/features/supply.gd")
const BucketScript = preload("res://scripts/dungeon/features/mop_bucket.gd")
const TripwireScript = preload("res://scripts/dungeon/features/tripwire.gd")
const RuneScript = preload("res://scripts/dungeon/features/rune.gd")
const PitScript = preload("res://scripts/dungeon/features/pit_trap.gd")
const DartScript = preload("res://scripts/dungeon/features/dart_trap.gd")
const TorchScript = preload("res://scripts/dungeon/features/torch.gd")
const MonsterScript = preload("res://scripts/dungeon/features/monster.gd")
const DisposalScript = preload("res://scripts/dungeon/features/disposal.gd")
const ArmorScript = preload("res://scripts/dungeon/features/armor.gd")
const TreasureScript = preload("res://scripts/dungeon/features/treasure.gd")

const PotScript = preload("res://scripts/dungeon/features/pot.gd")
const GolfHeadScript = preload("res://scripts/dungeon/features/golf_head.gd")
const CageScript = preload("res://scripts/dungeon/features/rat_cage.gd")
const FurnitureScript = preload("res://scripts/dungeon/features/furniture.gd")
const FlamethrowerScript = preload("res://scripts/dungeon/features/flamethrower.gd")
const SpiritScript = preload("res://scripts/dungeon/features/spirit.gd")
const TotemScript = preload("res://scripts/dungeon/features/totem.gd")

const PLAYER_RADIUS := 12.0
const SPEED := 230.0
const REACH := 36.0
const PUBLIC_WEIGHT := 3.0
const PRIVATE_WEIGHT := 1.0
const BRIBE_COST := 3
const MOP_MAX := 100.0
const FILTH_PER_SECOND := 28.0 / 3.0
const SCRUB_DELAY := 0.15
const TRAIL_SPACING := 48.0
## A dragged body bleeds less the further it goes, like footprints fading:
## drops shrink from TRAIL_START_RADIUS to TRAIL_END_RADIUS over
## TRAIL_LENGTH px of dragging, then stop. The distance stays with the body,
## so putting it down and picking it up again doesn't restart the trail.
const TRAIL_LENGTH := 360.0
const TRAIL_START_RADIUS := 13.0
const TRAIL_END_RADIUS := 5.0
## Sentient Mold: a new patch grows this often while any is left, up to a cap.
const MOLD_SPREAD_SECONDS := 3.0
const MAX_MOLD := 45
const GOLD_BY_SIZE := {"small": 10, "medium": 16, "large": 22}

var info := {}           # the World Map entry: name, overlord, size, mob
var layout := {}
var rooms: Array = []
var corridors: Array = []
var rng := RandomNumberGenerator.new()

var features: Array = []
## Everything in `features` except footprints. There's no limit on footprints,
## so anything that runs every frame loops over this instead.
var fixtures: Array = []
var traps: Array = []     # everything that reacts to creatures walking (pots too)
var puddles: Array = []  # everything moppable, footprints included
var wet: Array = []      # just the slippery ones
var _print_mess := 0.0   # running total of the mess left in footprints
var _print_count := 0
var monsters: Array = []
var total_weight := 0.0

var player: Node2D
var vel := Vector2.ZERO
var tool := {}            # {type, charges} plus node for the bucket, cages and totems
var disposal: Node2D      # the Disposal Room fixture
var last_motion := Vector2.ZERO  # how far the goblin moved this step
var golf = null           # the head being lined up while the mouse is held
var carry = null          # a corpse or armor piece being dragged
var mop_filth := 0.0
var stun := 0.0
var stun_kind := ""
var elapsed := 0.0       # seconds spent cleaning
var bonus_time := 120.0  # the speed bonus runs out after this many seconds
var running := false
var ended := false
var bribes := 0
var collected: Array = []
var recognitions: Array = []
var hold_target = null
var mop_held_time := 0.0
var swing := 0.0
var _tracks := {}         # instance id -> {timer, dist, color}
var _drag_dist := 0.0
var _filth_warned := 0.0
var _messages: Array = []
var _populated := false
var _reserved: Array = [] # spots to keep other features off (plates, furniture outlines)
var _mold_timer := 0.0
var _cheer_ttl := 0.0

var _camera: Camera2D
var _layer: CanvasLayer
var _hud_time: Label
var _hud_leave: Label
var _hud_clean: Label
var _hud_tool: Label
var _hud_hint: Label
var _hud_toast: Label
var _hud_cheer: Label
var _filth_bar: ProgressBar
var _minimap: Control
var _minimap_prints: Control
var _minimap_timer := 0.0
var _overlay: Control


## Call before adding to the tree. `forced_features` skips the random roll.
func setup(p_info: Dictionary, seed_value: int = -1, forced_features: Array = []) -> void:
	info = p_info
	if seed_value >= 0:
		rng.seed = seed_value
	else:
		rng.seed = Game.rng.randi()
	if is_custom():
		layout = Gen.generate_custom(info.custom.public_rooms, info.custom.features, rng)
		info.size = layout.size
	else:
		layout = Gen.generate(info.size, rng, forced_features)
	rooms = layout.rooms
	corridors = layout.corridors
	bonus_time = layout.bonus_time


func is_custom() -> bool:
	return info.has("custom")


func _ready() -> void:
	if layout.is_empty():
		setup({"name": "Test Dungeon", "overlord": "Nobody", "size": "small", "mob": "Gremlin"})
	_populate()
	_camera = Camera2D.new()
	_camera.limit_left = 0
	_camera.limit_top = -60
	_camera.limit_right = int(layout.world_size.x)
	_camera.limit_bottom = int(layout.world_size.y)
	_camera.position = player.position
	add_child(_camera)
	_camera.make_current()
	_build_hud()
	_show_intro()


# --- Population --------------------------------------------------------------

func rooms_of_kind(kind: String) -> Array:
	return rooms.filter(func(r): return r.kind == kind)


func public_rooms() -> Array:
	return rooms.filter(func(r): return r.public)


func room_named(kind: String) -> Dictionary:
	var list := rooms_of_kind(kind)
	return list[0] if not list.is_empty() else {}


func _populate() -> void:
	var feats: Array = layout.features
	var basics: Array = layout.basics
	var size_cfg: Dictionary = Gen.SIZES[info.size]
	var per: int = size_cfg.per_feature
	var pub := public_rooms()
	var maint := room_named("maintenance")
	var disposal_room := room_named("disposal")

	player = GoblinScript.new()
	player.position = maint.rect.get_center() + Vector2(0, 40)
	player.z_index = 5

	# Private room fixtures
	var disp := _spawn(DisposalScript.new(), disposal_room.rect.get_center())
	disposal = disp
	disp.kind = layout.disposal_type
	disp.room_rect = disposal_room.rect
	_spawn(BucketScript.new(), maint.rect.get_center() + Vector2(-70, -30))
	var maint_slots := [Vector2(70, -30), Vector2(0, -60), Vector2(75, 45)]
	if feats.has("torches"):
		_spawn_supply("torch", maint.rect.get_center() + maint_slots.pop_front())
	if feats.has("spilled_treasure"):
		_spawn_supply("sack", maint.rect.get_center() + maint_slots.pop_front())
	if feats.has("rats"):
		_spawn_supply("cage", maint.rect.get_center() + maint_slots.pop_front())
	var trap_room := room_named("trap")
	if not trap_room.is_empty():
		var x := -70.0
		for pair in [["tripwires", "wire"], ["runes", "chalk"], ["sleep_darts", "darts"]]:
			if feats.has(pair[0]):
				_spawn_supply(pair[1], trap_room.rect.get_center() + Vector2(x, 0))
				x += 70.0

	# Basic features: blood, footprints, corpses, gear (public rooms only)
	for r in pub if basics.has("blood") else []:
		for i in rng.randi_range(1, 2):
			spawn_puddle("blood", _free_point(r, 40, 30), rng.randf_range(16, 28))
	for i in rng.randi_range(1, 2) if basics.has("footprints") else 0:
		var r: Dictionary = pub[rng.randi_range(0, pub.size() - 1)]
		var p := _free_point(r, 50, 0)
		var dir := Vector2.from_angle(rng.randf() * TAU)
		for k in 5:
			var fp := spawn_puddle("footprint", p + dir * k * 22 + dir.orthogonal() * (5 if k % 2 == 0 else -5), 7)
			if fp != null:
				fp.print_dir = dir
				fp.print_color = Color(0.4, 0.12, 0.1)
	var nobody := ["Some Guy", "A Bard", "Gary", "Doug the Brave", "An Intern"]
	for i in maxi(1, pub.size() / 3) if basics.has("corpses") else 0:
		var c := _spawn_corpse(_free_point(pub[rng.randi_range(0, pub.size() - 1)], 50, 50), nobody[rng.randi_range(0, nobody.size() - 1)], false)
		c.items = [Game.make_item(ItemDB.random_loot_id(rng))]
	# Bodies of the player's own customers wait for a real job.
	for f in Game.fallen if not is_custom() else []:
		var c := _spawn_corpse(_free_point(pub[rng.randi_range(0, pub.size() - 1)], 50, 50), f.name, false)
		var loot: Array = []
		for it in f.items:
			loot.append(Game.make_item(it.id, f.name))
		for k in int(round(f.wealth)):
			loot.append(Game.make_item(ItemDB.random_loot_id(rng), f.name))
		c.items = loot
		recognitions.append("%s the %s is in here somewhere. Still wearing your handiwork." % [f.name, f.title])
	if not is_custom():
		Game.fallen.clear()
	for i in ceili(pub.size() / 2.0) if basics.has("broken_gear") else 0:
		var g := _spawn(GearScript.new(), _free_point(pub[rng.randi_range(0, pub.size() - 1)], 40, 40))
		g.item = Game.make_item(ItemDB.random_loot_id(rng))

	# Advanced features
	var spread := pub.duplicate()
	_shuffle(spread)
	var next_room := func(k: int) -> Dictionary: return spread[k % spread.size()]
	# Flamethrowers go first: their lever, plate and curtains have fixed spots.
	if feats.has("flamethrowers"):
		for k in mini(maxi(1, per - 1), spread.size()):
			var fl := _spawn(FlamethrowerScript.new(), Vector2.ZERO)
			fl.feature_id = "flamethrowers"
			fl.setup(next_room.call(k).rect, rng.randf() < 0.5, rng)
			_reserved.append(fl.plate)
	if feats.has("tripwires"):
		for k in per:
			var r: Dictionary = next_room.call(k)
			var t := _spawn(TripwireScript.new(), _free_point(r, 90, 60))
			t.feature_id = "tripwires"
			var half := rng.randf_range(55, 75)
			var horizontal := rng.randf() < 0.5
			t.a = Vector2(-half, 0) if horizontal else Vector2(0, -half * 0.8)
			t.b = -t.a
	if feats.has("runes"):
		for k in per:
			var ru := _spawn(RuneScript.new(), _free_point(next_room.call(k + 1), 60, 60))
			ru.feature_id = "runes"
	if feats.has("pit_trap"):
		for k in maxi(1, per - 1):
			var pt := _spawn(PitScript.new(), _free_point(next_room.call(k + 2), 85, 90))
			pt.feature_id = "pit_trap"
	if feats.has("torches"):
		for k in per + 2:
			var r: Dictionary = next_room.call(k)
			var tp := Vector2(rng.randf_range(r.rect.position.x + 40, r.rect.end.x - 40), r.rect.position.y + 22)
			var to := _spawn(TorchScript.new(), tp)
			to.feature_id = "torches"
	if feats.has("sleep_darts"):
		for k in per:
			var r: Dictionary = next_room.call(k + 3)
			var plate := _free_point(r, 70, 60)
			plate.y = maxf(plate.y, r.rect.position.y + 110)
			var dt := _spawn(DartScript.new(), plate)
			dt.feature_id = "sleep_darts"
			dt.launcher = Vector2(0, r.rect.position.y + 16 - plate.y)
	if feats.has("slimes"):
		for k in per:
			var r: Dictionary = next_room.call(k)
			var m := _spawn(MonsterScript.new(), _free_point(r, 50, 30))
			m.setup("slime", r.rect)
	if feats.has("mobs"):
		for k in per + 1:
			var r: Dictionary = next_room.call(k + 1)
			var m := _spawn(MonsterScript.new(), _free_point(r, 50, 30))
			m.setup("mob", r.rect, info.get("mob", "Gremlin"))
		for k in rng.randi_range(1, 2):
			_spawn_corpse(_free_point(next_room.call(k + 2), 50, 50), "a dead %s" % info.get("mob", "Gremlin").to_lower(), true)
	if feats.has("animated_armor"):
		var used: Array = []
		for s in (2 if info.size == "large" else 1):
			var stand_room: Dictionary = spread[(s * 2) % spread.size()]
			var stand := _spawn(ArmorScript.new(), _free_point(stand_room, 60, 60))
			stand.feature_id = "animated_armor"
			stand.suit = s
			var pieces: Array = ArmorScript.PIECES.duplicate()
			_shuffle(pieces)
			pieces = pieces.slice(0, 3)
			stand.needed = pieces
			var others: Array = rooms.filter(func(r): return r.id != stand_room.id and not used.has(r.id))
			_shuffle(others)
			for i in pieces.size():
				var pr: Dictionary = others[i % others.size()]
				used.append(pr.id)
				var piece := _spawn(ArmorScript.new(), _free_point(pr, 50, 40))
				piece.feature_id = "animated_armor"
				piece.is_stand = false
				piece.piece = pieces[i]
				piece.stand = stand
	if feats.has("spilled_treasure"):
		var tr_room: Dictionary = rooms.filter(func(r): return r.name == "Treasure Room")[0]
		var chest := _spawn(TreasureScript.new(), _free_point(tr_room, 60, 60))
		chest.feature_id = "spilled_treasure"
		var n: int = GOLD_BY_SIZE[info.size]
		chest.total = n
		for i in n:
			var gold := _spawn(TreasureScript.new(), _free_point(pub[i % pub.size()], 40, 20))
			gold.feature_id = "spilled_treasure"
			gold.is_chest = false
			gold.chest = chest

	if feats.has("furniture"):
		for k in per + 1:
			var r: Dictionary = next_room.call(k + 1)
			var fu := _spawn(FurnitureScript.new(), _free_point(r, 50, 50))
			fu.feature_id = "furniture"
			fu.kind = FurnitureScript.KINDS[k % FurnitureScript.KINDS.size()]
			fu.home = r.rect
			fu.target = _free_point(r, 48, 62)
			for attempt in 20:
				if fu.target.distance_to(fu.position) > 70.0:
					break
				fu.target = _free_point(r, 48, 62)
			_reserved.append(fu.target)
	if feats.has("breakable_pots"):
		for k in per * 2 + 2:
			var pot := _spawn(PotScript.new(), _free_point(next_room.call(k), 45, 45))
			pot.feature_id = "breakable_pots"
		# A few didn't survive the adventurers.
		for k in per:
			spawn_puddle("goo", _free_point(next_room.call(k + 1), 45, 40), rng.randf_range(17, 23))
	if feats.has("head_golf"):
		var head := _spawn(GolfHeadScript.new(), _free_point(next_room.call(0), 50, 45))
		head.feature_id = "head_golf"
		head.z_index = 2
	if feats.has("rats"):
		for k in per:
			var m := _spawn(MonsterScript.new(), _free_point(next_room.call(k + 2), 50, 30))
			m.setup("rat", Rect2())
	if feats.has("sentient_mold"):
		for k in maxi(1, per - 1):
			spawn_puddle("mold", _free_point(next_room.call(k + 1), 50, 40), 19.0)
		for k in per * 2:
			_spread_mold()
	if feats.has("unbound_spirits"):
		var colors: Array = SpiritScript.COLORS.keys()
		for k in mini(colors.size(), per - 1):
			var haunt: Dictionary = next_room.call(k)
			var sp := _spawn(SpiritScript.new(), _free_point(haunt, 50, 40))
			sp.feature_id = "unbound_spirits"
			sp.setup(colors[k], haunt.id)
			sp.z_index = 4
			var hiding: Array = rooms.filter(func(r): return r.id != haunt.id)
			var totem := _spawn(TotemScript.new(), _free_point(hiding[rng.randi_range(0, hiding.size() - 1)], 50, 50))
			totem.feature_id = "unbound_spirits"
			totem.color_name = colors[k]

	add_child(player)
	_populated = true
	for f in features:
		_register(f)
	_tracks[player.get_instance_id()] = {"timer": 0.0, "dist": 0.0, "color": Color.WHITE}


func _shuffle(arr: Array) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp


func _spawn(node: Node2D, pos: Vector2) -> Node2D:
	node.d = self
	node.position = pos
	node.z_index = 1  # above puddles (z 0), below monsters and the goblin
	add_child(node)
	features.append(node)
	fixtures.append(node)
	if node.get_script() in [TripwireScript, RuneScript, PitScript, DartScript, FlamethrowerScript]:
		node.tag = "trap"
		traps.append(node)
	if node.get_script() == PotScript:
		traps.append(node)
	if node.get_script() == MonsterScript:
		monsters.append(node)
		node.z_index = 3
	if _populated:
		_register(node)
	return node


func _register(node: Node2D) -> void:
	if node.has_meta("base_w"):
		return
	if node.counts():
		node.set_meta("base_w", _room_weight(node.anchor()) * node.mess_weight())
		total_weight += node.get_meta("base_w")
		if _is_print(node):
			_print_count += 1
			_print_mess += node.get_meta("base_w") * node.remaining()


func _is_print(f: Node2D) -> bool:
	return f.feature_id == "footprint"


func _spawn_supply(kind: String, pos: Vector2) -> void:
	var s := _spawn(SupplyScript.new(), pos)
	s.tool = kind


func _spawn_corpse(pos: Vector2, who: String, is_mob: bool) -> Node2D:
	var c := _spawn(CorpseScript.new(), pos)
	c.feature_id = "corpse"
	c.who = who
	c.is_mob = is_mob
	c.z_index = 2
	return c


func spawn_puddle(kind: String, pos: Vector2, radius: float) -> Node2D:
	var p := PuddleScript.new()
	p.setup(kind, radius, rng)
	p.d = self
	p.position = pos
	p.z_index = 0
	add_child(p)
	features.append(p)
	puddles.append(p)
	if kind != "footprint":
		fixtures.append(p)
	if p.is_puddle():
		wet.append(p)
	if _populated:
		_register(p)
	return p


func spawn_undead(pos: Vector2, who: String) -> void:
	var m := _spawn(MonsterScript.new(), pos)
	m.setup("undead", Rect2(), who)
	toast("%s lurches back out of the Reanimator!" % who)


## Grow one new patch of mold next to an existing one.
func _spread_mold() -> void:
	var patches := wet.filter(func(p): return p.kind == "mold")
	if patches.is_empty() or patches.size() >= MAX_MOLD:
		return
	for attempt in 8:
		var from = patches[rng.randi_range(0, patches.size() - 1)]
		var p: Vector2 = from.position + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(22, 30)
		if is_walkable(p, 12.0) and not patches.any(func(m): return m.position.distance_to(p) < 20.0):
			spawn_puddle("mold", p, rng.randf_range(15, 20))
			return


## A random spot inside a room, kept away from walls and other fixtures.
func _free_point(room: Dictionary, margin: float, spacing: float) -> Vector2:
	var r: Rect2 = room.rect.grow(-margin)
	if r.size.x <= 0 or r.size.y <= 0:
		r = Rect2(room.rect.get_center(), Vector2.ONE)
	var best := r.get_center()
	for attempt in 30:
		var p := Vector2(rng.randf_range(r.position.x, r.end.x), rng.randf_range(r.position.y, r.end.y))
		var ok := not _reserved.any(func(q): return q.distance_to(p) < spacing)
		for f in fixtures:
			if f.get_script() == PuddleScript:
				continue
			if f.position.distance_to(p) < spacing or f.anchor().distance_to(p) < spacing:
				ok = false
				break
		if ok and player != null and player.position.distance_to(p) < 40:
			ok = false
		if ok:
			return p
		best = p
	return best


# --- Geometry ----------------------------------------------------------------

func is_walkable(p: Vector2, radius: float = PLAYER_RADIUS) -> bool:
	for r in rooms:
		if r.rect.grow(-radius).has_point(p):
			return true
	for c in corridors:
		if c.rect.grow(-radius).has_point(p):
			return true
	return false


func room_at(p: Vector2) -> Dictionary:
	for r in rooms:
		if r.rect.has_point(p):
			return r
	for c in corridors:
		if c.rect.has_point(p):
			return c
	return rooms[0]


func _room_weight(p: Vector2) -> float:
	return PUBLIC_WEIGHT if room_at(p).public else PRIVATE_WEIGHT


## Move the goblin or a monster, sliding along walls. Returns false if the
## full move was blocked.
func move_creature(c: Node2D, motion: Vector2, radius: float) -> bool:
	var from := c.position
	var is_monster := c != player
	var ok := true
	var target := from + motion
	if not is_monster:
		target = _push_furniture(from, target, radius)
	if not _can_stand(c, target, radius, is_monster):
		ok = false
		target = from + Vector2(motion.x, 0)
		if not _can_stand(c, target, radius, is_monster):
			target = from + Vector2(0, motion.y)
			if not _can_stand(c, target, radius, is_monster):
				target = from
	c.position = target
	if target != from:
		_after_move(c, from, target)
	return ok


## Upright furniture is solid. Walking into a piece pushes it along; if it
## won't budge the goblin slides around it. Returns where the goblin ends up.
func _push_furniture(from: Vector2, target: Vector2, radius: float) -> Vector2:
	for f in fixtures:
		if f.get_script() != FurnitureScript or not f.upright:
			continue
		var gap: float = radius + f.RADIUS
		var before := from.distance_to(f.position)
		var dist := target.distance_to(f.position)
		if dist >= gap or dist >= before or dist < 0.01:
			continue
		var out: Vector2 = (target - f.position) / dist
		if f.placed or not f.shift(-out * (gap - dist)):
			target = f.position + out * minf(gap, before)
	return target


## A loose object rolled or slid to `p`: let pots and the like react.
func object_moved(p: Vector2, radius: float) -> void:
	for f in fixtures.duplicate():
		f.on_object_moved(p, radius)


func _can_stand(c: Node2D, p: Vector2, radius: float, is_monster: bool) -> bool:
	if not is_walkable(p, radius):
		return false
	if is_monster:
		var home: Rect2 = c.home
		if home.size != Vector2.ZERO and not home.grow(-radius).has_point(p):
			return false
		for t in traps:
			if t.blocks_monster(p):
				return false
	return true


func _after_move(c: Node2D, from: Vector2, to: Vector2) -> void:
	for t in traps.duplicate():
		t.on_creature_moved(c, from, to)
	# Footprints: anything that walks through a puddle tracks it around.
	if c != player and c.kind == "slime":
		return
	var id := c.get_instance_id()
	if not _tracks.has(id):
		_tracks[id] = {"timer": 0.0, "dist": 0.0, "color": Color.WHITE}
	var tr: Dictionary = _tracks[id]
	var pd = puddle_at(to)
	if pd != null:
		tr.timer = 2.0
		tr.color = PuddleScript.PRINT_COLORS[pd.kind]
		tr.dist = 0.0
	elif tr.timer > 0.0:
		tr.dist += from.distance_to(to)
		if tr.dist >= 24.0:
			tr.dist = 0.0
			var fp = spawn_puddle("footprint", to, 7)
			if fp != null:
				fp.print_dir = (to - from).normalized()
				fp.print_color = tr.color


## True if a new puddle of `radius` at `p` would overlap an existing one.
func overlaps_puddle(p: Vector2, radius: float) -> bool:
	for pd in wet:
		if pd.remaining() > 0.0 and pd.position.distance_to(p) < pd.radius + radius:
			return true
	return false


func puddle_at(p: Vector2):
	for pd in wet:
		if pd.covers(p):
			return pd
	return null


# --- Main loop ---------------------------------------------------------------

func _process(delta: float) -> void:
	queue_redraw()
	_tick_messages(delta)
	if _camera != null:
		_camera.position = player.position
	if _minimap != null:
		_minimap.queue_redraw()
	if not running:
		if not ended and _overlay != null and Input.is_action_just_pressed("scrub"):
			_start()
		return
	if Input.is_action_just_pressed("leave"):
		ask_to_leave()
		return
	var input := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var mop_down := Input.is_action_pressed("mop") or Input.is_action_pressed("scrub")
	step(delta, input, mop_down, Input.is_action_just_pressed("mop"), Input.is_action_just_pressed("interact"), Input.is_action_pressed("interact"))


## One simulation step, separated from input so tests can drive it.
func step(delta: float, input: Vector2, mop_down: bool, swing_pressed: bool, interact_pressed: bool, interact_held: bool) -> void:
	elapsed += delta
	stun = maxf(0.0, stun - delta)
	swing = maxf(0.0, swing - delta)
	_filth_warned = maxf(0.0, _filth_warned - delta)
	for id in _tracks:
		_tracks[id].timer = maxf(0.0, _tracks[id].timer - delta)

	var scrubbing := false
	last_motion = Vector2.ZERO
	if stun <= 0.0:
		var was_at := player.position
		_move_player(delta, input, mop_down)
		last_motion = player.position - was_at
		if swing_pressed:
			golf = _head_to_putt()
			if golf == null:
				_swing()
		_golf(delta, mop_down)
		mop_held_time = mop_held_time + delta if mop_down else 0.0
		if mop_down and (mop_held_time >= SCRUB_DELAY or not Input.is_action_pressed("mop")) and carry == null and golf == null:
			scrubbing = _scrub(delta)
		if interact_pressed:
			_interact()
		hold_target = null
		if interact_held and not interact_pressed:
			_hold(delta)
	else:
		vel = Vector2.ZERO
		hold_target = null
		_cancel_golf()

	for f in fixtures.duplicate():
		if is_instance_valid(f) and not f.is_queued_for_deletion():
			f.tick(delta)
	_mold_timer += delta
	if _mold_timer >= MOLD_SPREAD_SECONDS:
		_mold_timer = 0.0
		_spread_mold()

	player.scrubbing = scrubbing
	player.stunned = stun
	player.stun_kind = stun_kind
	player.carry_kind = "" if carry == null else ("corpse" if carry_is_corpse() else "armor")
	player.tool_color = SupplyScript.TOOLS[tool.type].color if tool.has("type") else Color(0, 0, 0, 0)
	player.has_bucket = tool.get("type", "") == "bucket"
	player.swing = swing
	_update_hud()
	if is_spotless():
		finish()


func _move_player(delta: float, input: Vector2, mop_down: bool) -> void:
	var speed := SPEED
	if carry != null:
		speed *= 0.6
	if tool.get("type", "") == "sack":
		speed *= lerpf(1.0, 0.3, float(tool.charges) / TreasureScript.SACK_CAPACITY)
	if mop_down and carry == null:
		speed *= 0.45
	var slippery := puddle_at(player.position) != null
	var accel := 2.5 if slippery else 16.0
	vel = vel.lerp(input.normalized() * speed, clampf(accel * delta, 0.0, 1.0))
	if input.length() > 0.0:
		player.facing = input
	if vel.length() > 1.0:
		var before := player.position
		move_creature(player, vel * delta, PLAYER_RADIUS)
		if carry != null and carry_is_corpse():
			_drag_dist += before.distance_to(player.position)
			carry.dragged += before.distance_to(player.position)
			if _drag_dist >= TRAIL_SPACING:
				_drag_dist = 0.0
				if carry.dragged < TRAIL_LENGTH:
					var r := lerpf(TRAIL_START_RADIUS, TRAIL_END_RADIUS, carry.dragged / TRAIL_LENGTH)
					spawn_puddle("blood", player.position - player.facing.normalized() * 20.0, r * rng.randf_range(0.9, 1.1))


func _mop_point() -> Vector2:
	return player.position + player.facing.normalized() * 16.0


func _scrub(delta: float) -> bool:
	var rate := 1.6 if Game.upgrades.get("mop", false) else 1.0
	var did := false
	var mp := _mop_point()
	var bucket = _ground_bucket()
	if bucket != null and mop_filth > 0.0 and bucket.position.distance_to(mp) <= REACH:
		bucket.rinse(delta)
		return true
	for pd in puddles.duplicate():
		if pd.position.distance_to(mp) > pd.radius + 22.0:
			continue
		if pd.is_puddle() and mop_filth >= MOP_MAX:
			if _filth_warned <= 0.0:
				toast("Your mop is filthy! Scrub the water bucket to wash it.")
				_filth_warned = 3.0
			continue
		did = true
		var before: float = pd.remaining()
		pd.progress += delta * rate / pd.work
		pd.queue_redraw()
		if _is_print(pd):
			_print_mess -= pd.get_meta("base_w") * (before - pd.remaining())
		if pd.is_puddle():
			mop_filth = minf(MOP_MAX, mop_filth + FILTH_PER_SECOND * delta)
		if pd.remaining() <= 0.0:
			remove_feature(pd)
	return did


func _ground_bucket():
	for f in fixtures:
		if is_instance_valid(f) and f.get_script() == BucketScript and not f.carried:
			return f
	return null


## Hold something that exists in the dungeon (bucket, rat cage, totem) rather
## than a supply. E sets it down again.
func hold_node(kind: String, node: Node2D) -> void:
	_drop_held()
	node.carried = true
	tool = {"type": kind, "charges": -1, "node": node}
	toast("Picked up the %s. E puts it down." % SupplyScript.TOOLS[kind].name.to_lower())


func _drop_held() -> void:
	if not tool.has("node"):
		return
	var n = tool.node
	n.carried = false
	n.position = player.position + player.facing.normalized() * 22.0
	if not is_walkable(n.position, 8.0):
		n.position = player.position
	tool = {}
	if n.has_method("put_down"):
		n.put_down()


# --- Head golf -----------------------------------------------------------------

func _head_to_putt():
	for f in fixtures:
		if f.get_script() == GolfHeadScript and f.can_putt():
			return f
	return null


## Charge while the mouse is held, putt when it's let go.
func _golf(delta: float, mop_down: bool) -> void:
	if golf == null:
		return
	if not golf.can_putt():
		_cancel_golf()
	elif mop_down:
		golf.charge(delta)
	else:
		golf.putt()
		golf = null
		swing = 0.2


func _cancel_golf() -> void:
	if golf != null:
		golf.power = 0.0
		golf = null


func _swing() -> void:
	swing = 0.2
	var best = null
	var best_d := 50.0
	for m in monsters:
		var dist: float = m.position.distance_to(_mop_point())
		if dist < best_d:
			best_d = dist
			best = m
	if best != null:
		best.bonk()


func _near_features() -> Array:
	var near := fixtures.filter(func(f): return is_instance_valid(f) and f.in_reach(player.position))
	near.sort_custom(func(a, b): return a.anchor().distance_to(player.position) < b.anchor().distance_to(player.position))
	return near


func _interact() -> void:
	for f in _near_features():
		if f.can_interact():
			f.interact()
			return
	if carry != null:
		_drop_carry()
	elif tool.has("node"):
		toast("Set the %s down." % SupplyScript.TOOLS[tool.type].name.to_lower())
		_drop_held()


func _hold(delta: float) -> void:
	for f in _near_features():
		if f.can_hold():
			hold_target = f
			f.hold(delta)
			return


func is_holding_on(f) -> bool:
	return hold_target == f


# --- Actions features call ---------------------------------------------------

func toast(text: String) -> void:
	_messages.append({"text": text, "ttl": 2.8})


func carry_is_corpse() -> bool:
	return carry != null and carry.get_script() == CorpseScript


## A big banner across the middle of the screen, for proud moments.
func cheer(text: String) -> void:
	_cheer_ttl = 2.6
	_hud_cheer.text = text


func take_tool(kind: String) -> void:
	if kind == "cage":
		hold_node("cage", _spawn(CageScript.new(), player.position))
		return
	_drop_held()
	var t: Dictionary = SupplyScript.TOOLS[kind]
	tool = {"type": kind, "charges": t.charges}
	var uses := "" if t.charges <= 0 else " (%d uses)" % t.charges
	toast("Took the %s%s." % [t.name, uses])


func use_tool_charge() -> void:
	if tool.get("charges", -1) > 0:
		tool.charges -= 1
		if tool.charges <= 0:
			toast("Used up the %s." % SupplyScript.TOOLS[tool.type].name)
			tool = {}


func pick_up_corpse(c: Node2D) -> void:
	c.carried = true
	carry = c
	_drag_dist = 0.0
	if c.items.size() > 0:
		for it in c.items:
			collected.append(it)
		toast("Looted %d piece(s) of gear off %s." % [c.items.size(), c.who])
		c.items = []


func _drop_carry() -> void:
	if carry == null:
		return
	carry.carried = false
	carry.position = player.position + Vector2(0, 18)
	carry = null


func dispose_carried() -> void:
	var c = carry
	carry = null
	if carry_is_corpse_node(c):
		c.disposed = true
	remove_feature(c)


func carry_is_corpse_node(n) -> bool:
	return n != null and n.get_script() == CorpseScript


func collect_gear(item: Dictionary) -> void:
	collected.append(item)
	toast("Found: %s" % item.name)
	var gear = _find_gear(item)
	features.erase(gear)
	fixtures.erase(gear)


func _find_gear(item: Dictionary):
	for f in features:
		if f.get_script() == GearScript and f.item == item:
			return f
	return null


func bribe(mob: Node2D) -> void:
	bribes += BRIBE_COST
	mob.bribed = true
	var barracks := room_named("barracks")
	if not barracks.is_empty():
		mob.home = barracks.rect
		mob.position = _free_point(barracks, 40, 20)
	toast("You slip the %s %d coin. It shuffles off to the Barracks." % [mob.label, BRIBE_COST])


## The goblin or a monster set off a trap.
func hit_creature(c: Node2D, kind: String, duration: float, origin = null) -> void:
	if c != player:
		c.sleep = maxf(c.sleep, duration)
		return
	stun = duration
	stun_kind = kind
	vel = Vector2.ZERO
	if carry != null:
		_drop_carry()
	match kind:
		"spikes":
			toast("YOWCH! Spikes!")
		"explosion":
			toast("KABOOM! You stepped on a rune.")
			if origin != null:
				var push: Vector2 = (player.position - origin).normalized() * 50.0
				move_creature(player, push, PLAYER_RADIUS)
		"pit":
			toast("Aaaaa! You fell in the pit. It takes a while to climb out.")
			if origin != null:
				player.position = origin + Vector2(0, 20)
		"dart":
			toast("A sleep dart! Zzzz...")
		"fire":
			toast("HOT HOT HOT! Wait for the gap in the flames.")


func remove_feature(f: Node2D) -> void:
	if _is_print(f) and features.has(f):
		_print_count -= 1
		# Snap to zero on the last one so rounding can't leave a speck behind.
		_print_mess = 0.0 if _print_count == 0 else _print_mess - f.get_meta("base_w") * f.remaining()
	features.erase(f)
	fixtures.erase(f)
	puddles.erase(f)
	wet.erase(f)
	traps.erase(f)
	monsters.erase(f)
	if hold_target == f:
		hold_target = null
	if golf == f:
		golf = null
	f.queue_free()


# --- Scoring -------------------------------------------------------------------

func mess_left() -> float:
	var left := _print_mess
	for f in fixtures:
		if is_instance_valid(f) and f.counts():
			left += _room_weight(f.anchor()) * f.mess_weight() * f.remaining()
	return left


func cleanliness() -> float:
	if total_weight <= 0.0:
		return 1.0
	return clampf(1.0 - mess_left() / total_weight, 0.0, 1.0)


func is_spotless() -> bool:
	return mess_left() <= 0.001


## Per-room count of things still left to do, for the results screen.
func leftovers() -> Dictionary:
	var pub := 0
	var priv := 0
	for f in features:
		if is_instance_valid(f) and f.counts() and f.remaining() > 0.0:
			if room_at(f.anchor()).public:
				pub += 1
			else:
				priv += 1
	return {"public": pub, "private": priv}


static func grade_for(score: float) -> String:
	if score >= 0.97:
		return "S"
	if score >= 0.85:
		return "A"
	if score >= 0.7:
		return "B"
	if score >= 0.5:
		return "C"
	return "D"


## Coin for how clean the dungeon is right now, before bonuses and bribes.
func pay_so_far() -> int:
	return int(round(layout.pay * cleanliness()))


## Coin for getting the dungeon spotless right now. Shrinks to 0 at bonus_time.
func speed_bonus() -> int:
	return int(maxf(0.0, bonus_time - elapsed) * Gen.SPEED_BONUS_PER_SECOND)


static func clock_text(seconds: float) -> String:
	return "%d:%02d" % [int(seconds) / 60, int(seconds) % 60]


## Pause and check that the player really wants to stop here.
func ask_to_leave() -> void:
	if ended or _overlay != null:
		return
	running = false
	_overlay = Control.new()
	_overlay.size = Vector2(1280, 720)
	_layer.add_child(_overlay)
	var v := UI.modal(_overlay, 560)
	v.add_child(UI.label("Leave the job unfinished?", 30, UI.GOLD))
	v.add_child(UI.label("The dungeon is %d%% clean." % int(cleanliness() * 100), 20))
	if is_custom():
		v.add_child(UI.label("Practice run: no pay either way.", 16, UI.MUTED, true))
	else:
		v.add_child(UI.label("You'd be paid %d coin, with no bonus. There's no time limit, so you can stay until it's spotless." % maxi(0, pay_so_far() - bribes), 16, UI.MUTED, true))
	v.add_child(UI.button("Keep cleaning (Space)", _start, 20))
	v.add_child(UI.button("Leave now", func():
		_close_overlay()
		finish(), 20))


func _close_overlay() -> void:
	if _overlay != null:
		_overlay.queue_free()
		_overlay = null


func finish() -> void:
	if ended:
		return
	ended = true
	running = false
	var score := cleanliness()
	var pay := pay_so_far()
	var spotless := is_spotless()
	var bonus := int(layout.pay * 0.2) if spotless else 0
	var speed := speed_bonus() if spotless else 0
	var net := maxi(0, pay + bonus + speed - bribes)
	if not is_custom():
		for it in collected:
			Game.add_item(it)
		Game.add_coin(net, "cleaning")
	var lo := leftovers()
	var result := {
		"score": score,
		"grade": grade_for(score),
		"pay": pay,
		"bonus": bonus,
		"speed_bonus": speed,
		"bribes": bribes,
		"net": net,
		"public_left": lo.public,
		"private_left": lo.private,
		"collected": collected.duplicate(),
		"time": elapsed,
	}
	_show_results(result)


# --- Drawing -------------------------------------------------------------------

func _draw() -> void:
	var font := ThemeDB.fallback_font
	var world: Vector2 = layout.world_size
	draw_rect(Rect2(Vector2(-400, -400), world + Vector2(800, 800)), Color(0.06, 0.05, 0.08))
	for c in corridors:
		draw_rect(c.rect, _floor_color(c.public))
	for r in rooms:
		draw_rect(r.rect.grow(6), Color(0.2, 0.18, 0.22))
	for c in corridors:
		draw_rect(c.rect.grow(-2), _floor_color(c.public))
	for r in rooms:
		draw_rect(r.rect, _floor_color(r.public))
		_draw_tiles(r.rect)
	for r in rooms:
		var tag := "PUBLIC" if r.public else "PRIVATE"
		var tag_col := Color(1, 0.8, 0.4, 0.9) if r.public else Color(0.6, 0.75, 1.0, 0.9)
		draw_string(font, r.rect.position + Vector2(10, 22), r.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 1, 1, 0.75))
		draw_string(font, r.rect.position + Vector2(10, 40), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, tag_col)
	# Carried things follow the goblin
	if carry != null:
		var col := Color(0.78, 0.64, 0.56) if carry_is_corpse() else Color(0.7, 0.72, 0.8)
		var behind: Vector2 = player.position - player.facing.normalized() * 26.0
		draw_line(player.position, behind, Color(0.4, 0.3, 0.2), 2)
		if carry_is_corpse():
			draw_rect(Rect2(behind - Vector2(18, 7), Vector2(36, 14)), col)
		else:
			draw_circle(behind, 10, col)
	# Mop swing
	if swing > 0.0:
		draw_arc(player.position, 26, player.facing.angle() - 1.0, player.facing.angle() + 1.0, 12, Color(1, 1, 1, swing * 4.0), 3)


func _floor_color(public: bool) -> Color:
	return Color(0.3, 0.3, 0.36) if public else Color(0.27, 0.22, 0.2)


func _draw_tiles(rect: Rect2) -> void:
	var c := Color(1, 1, 1, 0.04)
	var x := rect.position.x
	while x < rect.end.x:
		draw_line(Vector2(x, rect.position.y), Vector2(x, rect.end.y), c)
		x += 40
	var y := rect.position.y
	while y < rect.end.y:
		draw_line(Vector2(rect.position.x, y), Vector2(rect.end.x, y), c)
		y += 40


# --- HUD -----------------------------------------------------------------------

func _build_hud() -> void:
	_layer = CanvasLayer.new()
	add_child(_layer)
	var top := ColorRect.new()
	top.color = Color(0, 0, 0, 0.55)
	top.position = Vector2.ZERO
	top.size = Vector2(1280, 52)
	_layer.add_child(top)
	var bar := UI.hbox(28)
	bar.position = Vector2(16, 12)
	_layer.add_child(bar)
	bar.add_child(UI.label("%s (%s)" % [info.name, Gen.SIZES[info.size].label], 20, UI.MUTED))
	_hud_time = UI.label("", 20, UI.GOLD)
	_hud_clean = UI.label("", 20)
	_hud_tool = UI.label("", 18, UI.ACCENT)
	bar.add_child(_hud_time)
	bar.add_child(_hud_clean)
	bar.add_child(UI.label("Mop", 18, UI.MUTED))
	_filth_bar = ProgressBar.new()
	_filth_bar.max_value = MOP_MAX
	_filth_bar.custom_minimum_size = Vector2(100, 18)
	_filth_bar.show_percentage = false
	_filth_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_filth_bar.add_theme_stylebox_override("fill", UI.style(Color(0.45, 0.3, 0.15), 3, 0))
	_filth_bar.add_theme_stylebox_override("background", UI.style(Color(0.85, 0.85, 0.8), 3, 0))
	bar.add_child(_filth_bar)
	bar.add_child(_hud_tool)
	_hud_leave = UI.label("Q: leave job", 16, UI.MUTED)
	_hud_leave.position = Vector2(1050, 214)  # under the minimap
	_hud_leave.add_theme_color_override("font_outline_color", Color.BLACK)
	_hud_leave.add_theme_constant_override("outline_size", 6)
	_layer.add_child(_hud_leave)

	var bottom := ColorRect.new()
	bottom.color = Color(0, 0, 0, 0.55)
	bottom.position = Vector2(0, 684)
	bottom.size = Vector2(1280, 36)
	_layer.add_child(bottom)
	_hud_hint = UI.label("", 17, Color(1, 1, 1, 0.92))
	_hud_hint.position = Vector2(16, 690)
	_layer.add_child(_hud_hint)
	_hud_toast = UI.label("", 17, UI.GOLD)
	_hud_toast.position = Vector2(640, 690)
	_layer.add_child(_hud_toast)

	_hud_cheer = UI.label("", 44, UI.GOLD)
	_hud_cheer.position = Vector2(0, 170)
	_hud_cheer.size = Vector2(1280, 120)
	_hud_cheer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hud_cheer.add_theme_color_override("font_outline_color", Color.BLACK)
	_hud_cheer.add_theme_constant_override("outline_size", 10)
	_hud_cheer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_hud_cheer)

	_minimap = Control.new()
	_minimap.position = Vector2(1280 - 230, 62)
	_minimap.size = Vector2(220, 150)
	_minimap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_minimap.draw.connect(_draw_minimap)
	_layer.add_child(_minimap)
	# Footprints get their own layer, refreshed twice a second.
	_minimap_prints = Control.new()
	_minimap_prints.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_minimap_prints.draw.connect(_draw_minimap_prints)
	_minimap.add_child(_minimap_prints)
	_update_hud()


func _minimap_scale() -> float:
	var world: Vector2 = layout.world_size
	return minf(_minimap.size.x / world.x, _minimap.size.y / world.y)


func _draw_minimap_prints() -> void:
	var s := _minimap_scale()
	for p in puddles:
		if _is_print(p):
			_minimap_prints.draw_rect(Rect2(p.position * s - Vector2.ONE, Vector2(2, 2)), Color(1, 0.3, 0.3))


func _draw_minimap() -> void:
	var world: Vector2 = layout.world_size
	var s := _minimap_scale()
	_minimap.draw_rect(Rect2(Vector2.ZERO, world * s), Color(0, 0, 0, 0.6))
	for c in corridors:
		_minimap.draw_rect(Rect2(c.rect.position * s, c.rect.size * s), _floor_color(c.public).lightened(0.2))
	for r in rooms:
		_minimap.draw_rect(Rect2(r.rect.position * s, r.rect.size * s), _floor_color(r.public).lightened(0.2))
	for f in fixtures:
		if is_instance_valid(f) and f.counts() and f.remaining() > 0.0:
			_minimap.draw_circle(f.anchor() * s, 1.6, Color(1, 0.3, 0.3))
	_minimap.draw_circle(player.position * s, 3.0, Color(0.5, 1, 0.3))


func _update_hud() -> void:
	if _hud_time == null:
		return
	_hud_time.text = _time_text()
	_hud_clean.text = "Clean %d%%" % int(cleanliness() * 100)
	_filth_bar.value = mop_filth
	var t := ""
	if tool.has("type"):
		t = SupplyScript.TOOLS[tool.type].name
		if tool.type == "sack":
			t += " %d/%d" % [tool.charges, TreasureScript.SACK_CAPACITY]
		elif tool.charges > 0:
			t += " x%d" % tool.charges
		elif tool.type == "totem":
			t = "%s Totem" % tool.node.color_name.capitalize()
		elif tool.type == "cage" and tool.node.rat != null:
			t = "Caged Rat"
	_hud_tool.text = ("Holding: " + t) if t != "" else ""
	_hud_hint.text = _hint_text()


func _time_text() -> String:
	var text := "Time %s" % clock_text(elapsed)
	if not is_custom() and speed_bonus() > 0:
		text += "  (speed bonus %d)" % speed_bonus()
	return text


func _hint_text() -> String:
	if stun > 0.0:
		return "Ow..."
	for f in _near_features():
		var h: String = f.hint()
		if h != "":
			return h
	if carry != null:
		if carry_is_corpse():
			return "Drag the body to the Disposal Room. (E drops it.)"
		return "Bring the %s to its armor stand. (E drops it.)" % carry.piece
	if mop_filth >= MOP_MAX:
		return "Mop is full of gunk. Scrub the water bucket to wash it."
	if tool.get("type", "") == "bucket":
		return "Carrying the water bucket. E sets it down."
	if tool.get("type", "") == "cage":
		return "E sets the cage down." if tool.node.rat == null else "Take the caged rat to the Maintenance Room. E sets it down."
	if tool.get("type", "") == "totem":
		return "Catch the %s spirit and press E. E also sets the totem down." % tool.node.color_name
	return "WASD move | click swing mop | hold click or Space scrub | E interact"


func _tick_messages(delta: float) -> void:
	_minimap_timer -= delta
	if _minimap_prints != null and _minimap_timer <= 0.0:
		_minimap_timer = 0.5
		_minimap_prints.queue_redraw()
	for m in _messages:
		m.ttl -= delta
	_messages = _messages.filter(func(m): return m.ttl > 0.0)
	_cheer_ttl = maxf(0.0, _cheer_ttl - delta)
	if _hud_cheer != null:
		_hud_cheer.modulate.a = minf(1.0, _cheer_ttl * 1.5)
	if _hud_toast != null:
		_hud_toast.text = "" if _messages.is_empty() else _messages[-1].text


func _show_intro() -> void:
	_overlay = Control.new()
	_overlay.size = Vector2(1280, 720)
	_layer.add_child(_overlay)
	var v := UI.modal(_overlay, 760)
	v.add_child(UI.label(info.name, 30, UI.GOLD))
	v.add_child(UI.label("Overlord: %s   |   %s dungeon, %d rooms   |   No time limit" % [info.overlord, Gen.SIZES[info.size].label, rooms.size()], 16, UI.MUTED))
	if is_custom():
		v.add_child(UI.label("Custom dungeon: just for practice. No pay, no gear to keep, and it doesn't use up the day.", 16, UI.GOLD, true))
	else:
		v.add_child(UI.label("Speed bonus: up to %d coin for a spotless clean. It shrinks to nothing over %s." % [speed_bonus(), clock_text(bonus_time)], 16, UI.GOLD, true))
	var basics: Array = layout.basics.map(func(f): return Gen.BASIC_FEATURES[f].name.to_lower())
	v.add_child(UI.label("Basic: %s. PUBLIC rooms count 3x." % (", ".join(basics) if not basics.is_empty() else "none"), 16, Color.WHITE, true))
	v.add_child(UI.label("Advanced features in this clean:", 18, UI.ACCENT))
	if layout.features.is_empty():
		v.add_child(UI.label("None.", 15))
	elif layout.features.size() > 7:
		# Too many to describe one by one (custom dungeons only).
		v.add_child(UI.label(", ".join(layout.features.map(func(f): return Gen.FEATURES[f].name)), 15, Color.WHITE, true))
	else:
		for f in layout.features:
			var fi: Dictionary = Gen.FEATURES[f]
			var tag := (" (%s)" % fi.tag) if fi.tag != "" else ""
			v.add_child(UI.label("%s%s: %s" % [fi.name, tag, fi.desc], 15, Color.WHITE, true))
	for r in recognitions:
		v.add_child(UI.label(r, 15, Color(1, 0.7, 0.5), true))
	v.add_child(UI.label("WASD move | click to swing the mop | hold click (or Space) to scrub | E interact, hold E on cranks, runes and launchers. Carry the water bucket around and scrub it to wash the mop. Q leaves the job early", 14, UI.MUTED, true))
	v.add_child(UI.button("Start cleaning (Space)", _start, 20))


func _start() -> void:
	if running or ended:
		return
	running = true
	_close_overlay()


func _show_results(result: Dictionary) -> void:
	var holder := Control.new()
	holder.size = Vector2(1280, 720)
	_layer.add_child(holder)
	var v := UI.modal(holder, 560)
	v.add_child(UI.label("Contract complete: grade %s" % result.grade, 30, UI.GOLD))
	v.add_child(UI.label("Cleanliness: %d%%   Time: %s" % [int(result.score * 100), clock_text(result.time)], 20))
	v.add_child(UI.label("Jobs left in public rooms: %d   private rooms: %d" % [result.public_left, result.private_left], 16, UI.MUTED))
	if is_custom():
		v.add_child(UI.label("Practice run: no pay and no gear, but the overlords are watching. Probably.", 16, UI.GOLD, true))
		v.add_child(UI.button("Back to the World Map", func(): finished.emit(result), 20))
		return
	v.add_child(UI.label("Pay %d%s%s%s = %d coin" % [result.pay, ("  + %d spotless bonus" % result.bonus) if result.bonus > 0 else "", ("  + %d speed bonus" % result.speed_bonus) if result.speed_bonus > 0 else "", ("  - %d bribes" % result.bribes) if result.bribes > 0 else "", result.net], 18, UI.GOLD, true))
	v.add_child(UI.label("Broken gear collected: %d" % result.collected.size(), 18))
	v.add_child(UI.button("Haul it back to the Workshop", func(): finished.emit(result), 20))
