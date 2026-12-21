extends Node
## Headless smoke test. Run with:
##   godot --headless --path . res://tests/smoke_test.tscn
## Checks the dungeon generator over many seeds, every trap and feature
## mechanic, a bot that cleans dungeons of every size to spotless with every
## feature turned on, and one pass through the World Map, Workshop and Market.

const Gen = preload("res://scripts/dungeon/dungeon_generator.gd")
const DungeonScript = preload("res://scripts/dungeon/dungeon.gd")
const WorkshopScript = preload("res://scripts/workshop/workshop.gd")
const MarketScript = preload("res://scripts/market/market.gd")
const MapScript = preload("res://scripts/world/world_map.gd")
const SewingScript = preload("res://scripts/workshop/sewing_minigame.gd")
const ItemDB = preload("res://scripts/data/item_db.gd")
const MainScene = preload("res://scenes/main.tscn")

const DT := 1.0 / 30.0
const ALL_COMMON := ["tripwires", "runes", "pit_trap", "torches", "sleep_darts", "slimes", "mobs"]

var failures = 0


func check(cond: bool, what: String) -> void:
	if cond:
		print("  ok   ", what)
	else:
		failures += 1
		print("  FAIL ", what)


func _ready() -> void:
	await get_tree().process_frame
	Game.new_game(42)
	print("== Main scene and World Map")
	await test_main_and_map()
	print("== Dungeon generator")
	test_generator()
	print("== Dungeon walkability")
	await test_walkable()
	print("== Feature mechanics")
	await test_mechanics()
	print("== Slime trail and mop filth")
	await test_slime_trail()
	print("== Bot cleans every size with every feature")
	for size in ["small", "medium", "large"]:
		await bot_clean(size, ALL_COMMON + ["animated_armor", "spilled_treasure", "reanimator"], 11)
	await bot_clean("medium", ALL_COMMON + ["gluttony_demon"], 12)
	print("== Random cleans (normal rolls)")
	for i in 6:
		await bot_clean(["small", "medium", "large"][i % 3], [], 100 + i)
	print("== Workshop")
	await test_workshop()
	print("== Market")
	await test_market()
	print("== Sabotage payoff")
	await test_fallen()
	print("== Sewing scoring")
	await test_sewing_scores()
	print("")
	print("RESULT: %s (%d failure(s))" % ["PASS" if failures == 0 else "FAIL", failures])
	get_tree().quit(1 if failures > 0 else 0)


# --- Map -----------------------------------------------------------------------

func test_main_and_map() -> void:
	var main = MainScene.instantiate()
	add_child(main)
	await get_tree().process_frame
	check(main.current != null, "title screen shows")
	main.start_game()
	await get_tree().process_frame
	check(main.current.get_script() == MapScript, "starting goes to the World Map")
	check(Game.dungeons.size() == 3, "one dungeon of each size")
	var sizes = Game.dungeons.map(func(dg): return dg.size)
	check(sizes.has("small") and sizes.has("medium") and sizes.has("large"), "sizes are small, medium, large")
	var dg: Dictionary = Game.dungeons[0]
	var day = Game.day
	main.start_dungeon(dg)
	await get_tree().process_frame
	check(Game.day == day + 1, "taking a job uses the day")
	check(not Game.is_dungeon_open(dg), "a cleaned dungeon is closed for now")
	check(main.current.get_script() == DungeonScript, "job opens the dungeon")
	main.current.finish()
	main.current.finished.emit({})
	await get_tree().process_frame
	check(main.current.get_script() == WorkshopScript, "dungeon leads to the Workshop")
	main.current.finished.emit()
	await get_tree().process_frame
	check(main.current.get_script() == MapScript, "Workshop goes back to the map")
	main.current._wait()
	check(Game.is_dungeon_open(dg), "dungeon reopens after a day")
	day = Game.day
	main.start_market()
	await get_tree().process_frame
	check(Game.day == day + 1 and main.current.get_script() == MarketScript, "market uses the day")
	main.queue_free()
	await get_tree().process_frame
	Game.new_game(42)


# --- Generator -----------------------------------------------------------------

func test_generator() -> void:
	var rng = RandomNumberGenerator.new()
	var seen = {}
	var bad = []
	for size in ["small", "medium", "large"]:
		var s: Dictionary = Gen.SIZES[size]
		for i in 150:
			rng.seed = i * 31 + size.length()
			var L = Gen.generate(size, rng)
			var f: Array = L.features
			for x in f:
				seen[x] = true
			var rare = f.filter(func(x): return Gen.is_rare(x)).size()
			var kinds = L.rooms.map(func(r): return r.kind)
			var problems = []
			if L.rooms.size() < s.rooms[0] or L.rooms.size() > s.rooms[1]:
				problems.append("room count %d" % L.rooms.size())
			if f.size() < s.advanced[0] or f.size() > s.advanced[1]:
				problems.append("feature count %d" % f.size())
			if rare > s.max_rare:
				problems.append("too many rare %d" % rare)
			if f.has("reanimator") and f.has("gluttony_demon"):
				problems.append("two disposal variants")
			for k in ["maintenance", "disposal", "trap", "barracks"]:
				if kinds.count(k) > 1:
					problems.append("duplicate %s" % k)
			if kinds.count("maintenance") != 1 or kinds.count("disposal") != 1:
				problems.append("missing maintenance/disposal")
			var needs_trap = f.has("tripwires") or f.has("runes") or f.has("sleep_darts")
			if (kinds.count("trap") == 1) != needs_trap:
				problems.append("trap room mismatch")
			if (kinds.count("barracks") == 1) != f.has("mobs"):
				problems.append("barracks mismatch")
			if L.rooms.filter(func(r): return r.public).size() < 3:
				problems.append("fewer than 3 public rooms")
			if not _graph_connected(L):
				problems.append("not connected")
			if not _public_connected(L):
				problems.append("public rooms not connected through public rooms")
			if not problems.is_empty():
				bad.append("%s #%d: %s" % [size, i, ", ".join(problems)])
	check(bad.is_empty(), "450 layouts obey the size/feature/private-room rules")
	for b in bad.slice(0, 5):
		print("    ", b)
	var missing = (Gen.COMMON + Gen.RARE).filter(func(x): return not seen.has(x))
	check(missing.is_empty(), "every common and rare feature shows up across rolls %s" % str(missing))


func _graph_connected(L: Dictionary) -> bool:
	var n: int = L.rooms.size()
	var seen = {0: true}
	var stack = [0]
	while not stack.is_empty():
		var a: int = stack.pop_back()
		for e in L.edges:
			for pair in [[e[0], e[1]], [e[1], e[0]]]:
				if pair[0] == a and not seen.has(pair[1]):
					seen[pair[1]] = true
					stack.append(pair[1])
	return seen.size() == n


func _public_connected(L: Dictionary) -> bool:
	var pub = {}
	for r in L.rooms:
		if r.public:
			pub[r.id] = true
	var seen = {0: true}
	var stack = [0]
	while not stack.is_empty():
		var a: int = stack.pop_back()
		for e in L.edges:
			for pair in [[e[0], e[1]], [e[1], e[0]]]:
				if pair[0] == a and pub.has(pair[1]) and not seen.has(pair[1]):
					seen[pair[1]] = true
					stack.append(pair[1])
	return seen.size() == pub.size()


func _make_dungeon(size: String, seed_value: int, forced: Array) -> Node2D:
	var d = DungeonScript.new()
	d.setup({"name": "Test", "overlord": "Test Lord", "size": size, "mob": "Gremlin"}, seed_value, forced)
	add_child(d)
	await get_tree().process_frame
	d._start()
	return d


func test_walkable() -> void:
	var bad = 0
	for i in 9:
		var d = await _make_dungeon(["small", "medium", "large"][i % 3], 500 + i, [])
		var step = 12
		var start = Vector2i(d.player.position / step)
		var seen = {start: true}
		var queue = [start]
		while not queue.is_empty():
			var p: Vector2i = queue.pop_back()
			for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q: Vector2i = p + o
				if not seen.has(q) and d.is_walkable(Vector2(q * step), d.PLAYER_RADIUS):
					seen[q] = true
					queue.append(q)
		for r in d.rooms:
			if not seen.has(Vector2i(r.rect.get_center() / step)):
				bad += 1
				print("    unreachable room ", r.name)
		d.queue_free()
	check(bad == 0, "every room reachable on foot (9 dungeons)")


# --- Mechanics -------------------------------------------------------------------

func _first(d, script_name: String, pred: Callable = func(_f): return true):
	for f in d.features:
		if is_instance_valid(f) and f.get_script().resource_path.get_file() == script_name and pred.call(f):
			return f
	return null


func _supply(d, kind: String):
	return _first(d, "supply.gd", func(f): return f.tool == kind)


func _walk(d, from: Vector2, to: Vector2) -> void:
	d.player.position = from
	d.stun = 0.0
	d.move_creature(d.player, to - from, 0.0)


func test_mechanics() -> void:
	var d = await _make_dungeon("large", 7, ALL_COMMON + ["animated_armor", "spilled_treasure"])
	var start_clean: float = d.cleanliness()
	check(start_clean < 0.05, "starts dirty (%.2f)" % start_clean)

	# Tripwire: needs wire, two posts, crossing it fires spikes.
	var tw = _first(d, "tripwire.gd")
	check(not tw.can_interact(), "tripwire needs wire")
	d.player.position = _supply(d, "wire").position
	d._interact()
	check(d.tool.get("type") == "wire" and d.tool.charges == 2, "took wire from the Trap Room")
	d.player.position = tw.post(0)
	d._interact()
	d.player.position = tw.post(1)
	d._interact()
	check(tw.armed and d.tool.charges == 1, "tripwire restrung, one wire used")
	var mid: Vector2 = (tw.post(0) + tw.post(1)) / 2.0
	var across: Vector2 = (tw.post(1) - tw.post(0)).orthogonal().normalized() * 30.0
	_walk(d, mid - across, mid + across)
	check(not tw.armed and d.stun > 0.0 and d.stun_kind == "spikes", "walking through it fires spikes")

	# Rune
	var ru = _first(d, "rune.gd")
	d.stun = 0.0
	d.player.position = _supply(d, "chalk").position
	d._interact()
	d.player.position = ru.position
	for i in 60:
		d.step(DT, Vector2.ZERO, false, false, false, true)
	check(ru.armed, "rune redrawn by holding E with chalk")
	_walk(d, ru.position + Vector2(80, 0), ru.position)
	check(not ru.armed and d.stun_kind == "explosion", "stepping on it explodes")
	check(_first(d, "puddle.gd", func(p): return p.kind == "scorch") != null, "explosion leaves a scorch mark")

	# Pit
	var pit = _first(d, "pit_trap.gd")
	d.stun = 0.0
	d.tool = {}  # so a nearby smudged rune doesn't grab the held E instead
	for m in d.monsters:
		m.sleep = 100.0  # a wandering monster would spring the pit again
	d.player.position = pit.anchor()
	for i in 60:
		d.step(DT, Vector2.ZERO, false, false, false, true)
	check(pit.armed, "pit closed with the crank")
	_walk(d, pit.position + Vector2(-80, 0), pit.position)
	check(d.stun_kind == "pit" and d.stun >= 2.0 and not pit.armed, "walking onto a set pit still drops you in")
	check(not d.is_walkable(pit.position) or pit.blocks_monster(pit.position), "monsters won't walk over pits")

	# Darts
	var dt = _first(d, "dart_trap.gd")
	d.stun = 0.0
	d.player.position = _supply(d, "darts").position
	d._interact()
	d.player.position = dt.anchor()
	for i in 45:
		d.step(DT, Vector2.ZERO, false, false, false, true)
	check(dt.armed, "dart launcher reloaded")
	_walk(d, dt.position + Vector2(60, 0), dt.position)
	check(d.stun_kind == "dart" and not dt.armed, "pressure plate puts you to sleep")

	# Torch
	var torch = _first(d, "torch.gd")
	d.stun = 0.0
	d.player.position = _supply(d, "torch").position
	d._interact()
	d.player.position = torch.position
	d._interact()
	check(torch.lit, "torch relit")

	# Puddles: slippery, footprints, filth
	var blood = _first(d, "puddle.gd", func(p): return p.kind == "blood")
	var prints_before = d.puddles.filter(func(p): return is_instance_valid(p) and p.kind == "footprint").size()
	d.tool = {}
	_walk(d, blood.position, blood.position + Vector2(4, 0))
	for i in 6:
		d.move_creature(d.player, Vector2(26, 0), 0.0)
	var prints_after = d.puddles.filter(func(p): return is_instance_valid(p) and p.kind == "footprint").size()
	check(prints_after > prints_before, "walking out of blood leaves footprints (%d -> %d)" % [prints_before, prints_after])
	d.player.position = blood.position
	d.vel = Vector2.ZERO
	d.mop_filth = d.MOP_MAX
	var before: float = blood.progress
	d.step(DT, Vector2.ZERO, true, false, false, false)
	check(is_instance_valid(blood) and blood.progress == before, "a filthy mop won't clean puddles")
	var bucket = _first(d, "mop_bucket.gd")
	d.player.position = bucket.position
	d._interact()
	check(bucket.carried and d.tool.get("type") == "bucket", "picked up the water bucket")
	d.player.position = blood.position + Vector2(200, 0)
	d.player.facing = Vector2.RIGHT
	d._interact()
	check(not bucket.carried and d.tool.is_empty(), "E sets the bucket down when nothing else is near")
	d.player.position = bucket.position - Vector2(16, 0)
	for i in 45:
		d.step(DT, Vector2.ZERO, true, false, false, false)
	check(d.mop_filth == 0.0, "scrubbing the bucket washes the mop")
	d.player.position = bucket.position
	d._interact()
	d.player.position = _supply(d, "wire").position
	d._interact()
	check(d.tool.get("type") == "wire" and not bucket.carried, "another nearby interactable wins over setting the bucket down")

	# Corpse drag leaves blood
	var corpse = _first(d, "corpse.gd", func(c): return not c.is_mob)
	d.player.position = corpse.position
	d._interact()
	check(d.carry == corpse, "picked up a corpse")
	var n_blood = d.puddles.size()
	for i in 30:
		d.step(DT, Vector2(1, 0), false, false, false, false)
		d.step(DT, Vector2(-1, 0), false, false, false, false)
	check(d.puddles.size() > n_blood, "dragging a body leaves a blood trail")

	# Mobs: bribe
	var mob = _first(d, "monster.gd", func(m): return m.kind == "mob")
	d._drop_carry()
	d.player.position = mob.position
	d._interact()
	check(mob.bribed and d.room_at(mob.position).kind == "barracks" and d.bribes == d.BRIBE_COST, "bribed mob goes to the Barracks")

	# Slime: three bonks
	var slime = _first(d, "monster.gd", func(m): return m.kind == "slime")
	for i in 3:
		if is_instance_valid(slime):
			slime.sleep = 5.0
			d.player.position = slime.position - d.player.facing.normalized() * 16.0
			d._swing()
	check(not is_instance_valid(slime) or slime.hp <= 0, "slime pops after three bonks")

	# Treasure sack slows the goblin
	d.player.position = _supply(d, "sack").position
	d._interact()
	d.tool.charges = 8
	d.vel = Vector2.ZERO
	var p0: Vector2 = d.player.position
	for i in 20:
		d._move_player(DT, Vector2(0, 1), false)
	var slow: float = d.player.position.distance_to(p0)
	d.tool.charges = 0
	d.vel = Vector2.ZERO
	d.player.position = p0
	for i in 20:
		d._move_player(DT, Vector2(0, 1), false)
	var fast: float = d.player.position.distance_to(p0)
	check(slow < fast * 0.5, "full sack slows you down (%.0f vs %.0f px)" % [slow, fast])
	d.queue_free()
	await get_tree().process_frame

	# Disposal variants
	for kind in ["reanimator", "gluttony_demon"]:
		var dd = await _make_dungeon("small", 3, ["slimes", kind])
		var disp = _first(dd, "disposal.gd")
		var c = _first(dd, "corpse.gd")
		dd.player.position = c.position
		dd._interact()
		dd.player.position = disp.position
		var blood_before = dd.puddles.size()
		dd._interact()
		check(not is_instance_valid(c) or c.disposed, "%s takes the body" % kind)
		if kind == "reanimator":
			for i in 60:
				dd.step(DT, Vector2.ZERO, false, false, false, false)
			check(_first(dd, "monster.gd", func(m): return m.kind == "undead") != null, "the Reanimator raises undead")
		else:
			check(dd.puddles.size() >= blood_before + 4, "the Gluttony Demon sprays blood")
		dd.queue_free()
		await get_tree().process_frame


# --- Bot -------------------------------------------------------------------------

func _tp(d, p: Vector2) -> void:
	d.player.position = p
	d.vel = Vector2.ZERO
	d.stun = 0.0


func _ensure_tool(d, kind: String) -> void:
	if d.tool.get("type", "") == kind and (d.tool.charges != 0 or kind == "torch" or kind == "sack"):
		return
	var s = _supply(d, kind)
	_tp(d, s.position)
	d._interact()


func _hold_until(d, f, done: Callable) -> void:
	for i in 120:
		if done.call():
			return
		_tp(d, f.anchor())
		d.step(DT, Vector2.ZERO, false, false, false, true)


func bot_clean(size: String, forced: Array, seed_value: int) -> void:
	var d = await _make_dungeon(size, seed_value, forced)
	var label = "%s %s" % [size, str(d.layout.features)]
	d.time_left = 100000.0
	var guard = 0
	while not d.ended and guard < 4000:
		guard += 1
		if d.carry != null:
			if d.carry_is_corpse():
				_tp(d, _first(d, "disposal.gd").position)
			else:
				_tp(d, d.carry.stand.position)
			d._interact()
			continue
		if d.mop_filth >= d.MOP_MAX - 1.0:
			var b = _first(d, "mop_bucket.gd")
			for i in 60:
				if d.mop_filth <= 0.0:
					break
				_tp(d, b.position - d.player.facing.normalized() * 16.0)
				d.step(DT, Vector2.ZERO, true, false, false, false)
			continue
		var target = null
		for f in d.features:
			if is_instance_valid(f) and f.counts() and f.remaining() > 0.0:
				if target == null or (f.tag == "monster" and target.tag != "monster"):
					target = f
		if target == null:
			d.step(DT, Vector2.ZERO, false, false, false, false)
			continue
		match target.get_script().resource_path.get_file():
			"puddle.gd":
				_tp(d, target.position)
				d.step(DT, Vector2.ZERO, true, false, false, false)
			"corpse.gd", "torch.gd":
				if target.get_script().resource_path.get_file() == "torch.gd":
					_ensure_tool(d, "torch")
				_tp(d, target.anchor())
				d._interact()
			"monster.gd":
				_tp(d, target.position - d.player.facing.normalized() * 16.0)
				target.sleep = 1.0
				if target.kind == "mob":
					d._interact()
				else:
					d._swing()
			"tripwire.gd":
				_ensure_tool(d, "wire")
				_tp(d, target.post(0))
				d._interact()
				_tp(d, target.post(1))
				d._interact()
			"rune.gd":
				_ensure_tool(d, "chalk")
				_hold_until(d, target, func(): return target.armed)
			"pit_trap.gd":
				_hold_until(d, target, func(): return target.armed)
			"dart_trap.gd":
				_ensure_tool(d, "darts")
				_hold_until(d, target, func(): return target.armed)
			"armor.gd":
				var piece = _first(d, "armor.gd", func(p): return not p.is_stand and p.stand == target and not p.carried)
				if piece != null:
					_tp(d, piece.position)
					d._interact()
			"treasure.gd":
				_ensure_tool(d, "sack")
				for g in d.features.duplicate():
					if d.tool.charges >= 8:
						break
					if is_instance_valid(g) and g.get_script() == target.get_script() and not g.is_chest and g.chest == target:
						_tp(d, g.position)
						d.step(DT, Vector2.ZERO, false, false, false, false)
				_tp(d, target.position)
				d._interact()
	var spotless: bool = d.ended and d.cleanliness() >= 0.999
	check(spotless, "%s cleaned to spotless (%d rooms, %d bot steps)" % [label, d.rooms.size(), guard])
	if not spotless:
		for f in d.features:
			if is_instance_valid(f) and f.counts() and f.remaining() > 0.0:
				print("    left: ", f.feature_id, " ", f.get_script().resource_path.get_file(), " at ", f.anchor())
	d.queue_free()
	await get_tree().process_frame


# --- Workshop / market ---------------------------------------------------------------

func test_workshop() -> void:
	Game.new_game(42)
	for id in ["cloak", "boots", "backpack", "gloves", "quiver", "bedroll", "sword"]:
		Game.add_item(Game.make_item(id))
	var w = WorkshopScript.new()
	add_child(w)
	await get_tree().process_frame
	var sewn = 0
	for item in Game.items_in_state("broken"):
		if not ItemDB.can_repair(item, Game.stations):
			continue
		w.start_sewing(item)
		var mg = w._minigame
		await get_tree().process_frame
		for s in mg.stitch_points:
			mg.trace_to(s.pos)
		w._on_sewn(item, mg.result_score)
		sewn += 1
	check(sewn == 6, "sewed 6 items")
	var good = Game.items_in_state("repaired")
	check(good.all(func(it): return it.quality >= 0.9), "clean traces give Masterwork quality")
	w.sabotage(good[0])
	check(good[0].sabotaged, "sabotage marks the item")
	var coin_before = Game.coin
	w._scrap_all_broken()
	check(Game.items_in_state("broken").is_empty() and Game.coin > coin_before, "unrepairable gear scrapped for coin")
	w.queue_free()
	await get_tree().process_frame


func test_market() -> void:
	var m = MarketScript.new()
	add_child(m)
	await get_tree().process_frame
	m.auto_arrange()
	check(m.grid.placed.size() > 0, "auto-arrange placed items")
	var exact = {"needs": ["footwear"], "kind": "Quest"}
	check(m.evaluate(exact, [{"category": "footwear"}]).verdict == "exact", "exact match")
	check(m.evaluate(exact, [{"category": "footwear"}, {"category": "clothing"}]).verdict == "partial", "extra item is a mismatch")
	var coin_before = Game.coin
	m.enter_sales()
	var guard = 0
	while m.stage == m.Stage.SALES and guard < 20:
		guard += 1
		var picks: Array = []
		var needs: Array = m.current.needs.duplicate()
		for it in m.grid.items():
			if needs.has(it.category):
				needs.erase(it.category)
				picks.append(it)
		for it in picks:
			m.grid.toggle_selected(it)
		if picks.is_empty():
			m.turn_away()
		else:
			m.recommend_selected()
			if not m.haggle_offer.is_empty():
				m.accept_haggle()
	check(m.stage == m.Stage.SHOP, "sales end in the shop")
	check(Game.coin > coin_before, "made sales (%d -> %d)" % [coin_before, Game.coin])
	m.queue_free()
	await get_tree().process_frame


func test_fallen() -> void:
	var it = Game.make_item("cloak")
	it.state = "repaired"
	it.quality = 0.1
	it.sabotaged = true
	Game.fallen = [{"name": "Sir Testalot", "title": "Rookie Knight", "wealth": 1.0, "items": [it]}]
	var d = await _make_dungeon("small", 9, [])
	var found = d.features.filter(func(f): return f.get_script().resource_path.get_file() == "corpse.gd" and f.who == "Sir Testalot")
	check(found.size() == 1, "a fallen buyer's body is in the next dungeon")
	check(found.size() == 1 and found[0].items.any(func(x): return x.id == "cloak" and x.origin == "Sir Testalot"), "...carrying the gear you sold them")
	d.queue_free()
	await get_tree().process_frame


func test_sewing_scores() -> void:
	var mg = SewingScript.new()
	mg.setup(Game.make_item("tunic"), 3)
	add_child(mg)
	await get_tree().process_frame
	for i in 40:
		mg.trace_to(Vector2(300 + i * 10, 200))
	for i in mg.stitch_points.size() / 3:
		mg.trace_to(mg.stitch_points[i].pos)
	mg.finish()
	check(mg.result_score < SewingScript.FAIL_SCORE, "sloppy sewing fails (%.2f)" % mg.result_score)
	mg.queue_free()


func test_slime_trail() -> void:
	var d = await _make_dungeon("small", 4, ["slimes"])
	var slime = _first(d, "monster.gd", func(m): return m.kind == "slime")
	var blood = _first(d, "puddle.gd", func(p): return p.kind == "blood")
	# Park the slime on a blood stain and make it "travel" far enough to drip.
	slime.position = blood.position
	slime.home = Rect2()
	var before = d.puddles.size()
	slime.trail_dist = 1000.0
	slime.sleep = 0.0
	slime.dir = Vector2.ZERO
	slime.speed = 0.0
	slime.tick(DT)
	check(d.puddles.size() == before, "slimes don't drop slime on an existing puddle")
	d.queue_free()
	await get_tree().process_frame
	# Filth rate: about 10.7 seconds of scrubbing puddles to fill the mop.
	check(Gen.SIZES.small.time == 300.0 and Gen.SIZES.medium.time == 480.0 and Gen.SIZES.large.time == 600.0, "time limits are 5, 8 and 10 minutes")
	check(absf(DungeonScript.MOP_MAX / DungeonScript.FILTH_PER_SECOND - 10.7) < 0.1, "mop takes ~10.7s of scrubbing to fill")
