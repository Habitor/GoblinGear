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
const MenuScript = preload("res://scripts/flow/main_menu.gd")
const Settings = preload("res://scripts/settings.gd")
const MainScene = preload("res://scenes/main.tscn")
const IntroScript = preload("res://scripts/flow/intro_story.gd")
const TutorialScript = preload("res://scripts/tutorial/tutorial.gd")

const DT := 1.0 / 30.0
const CORE := ["tripwires", "runes", "pit_trap", "torches", "sleep_darts", "slimes", "mobs", "animated_armor", "spilled_treasure"]
const EXTRA := ["breakable_pots", "head_golf", "rats", "furniture", "flamethrowers", "sentient_mold", "unbound_spirits"]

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
	print("== Main menu")
	await test_main_menu()
	print("== Main scene and World Map")
	await test_main_and_map()
	print("== Tutorial")
	await test_tutorial(true)
	await test_tutorial(false)
	print("== Dungeon generator")
	test_generator()
	print("== Dungeon walkability")
	await test_walkable()
	print("== Feature mechanics")
	await test_mechanics()
	await test_new_features()
	print("== No time limit, speed bonus, no debt deadline")
	await test_speed_bonus()
	print("== Rat herding and head golf, played by simple bots")
	await test_rat_herding()
	await test_golf_course()
	print("== Custom dungeon")
	await test_custom()
	print("== Slime trail and mop filth")
	await test_slime_trail()
	print("== Bot cleans every size with every feature")
	for size in ["small", "medium", "large"]:
		await bot_clean(size, CORE + EXTRA + ["reanimator"], 11)
	await bot_clean("medium", CORE + ["gluttony_demon"], 12)
	print("== Random cleans (normal rolls)")
	for i in 9:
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


# --- Main menu -----------------------------------------------------------------

func _press(node: Node, text: String) -> void:
	for b in node.find_children("*", "Button", true, false):
		if b.text == text and b.is_visible_in_tree():
			b.pressed.emit()
			return
	check(false, "there is a visible '%s' button" % text)


func test_main_menu() -> void:
	# Keep the player's real settings out of the test.
	var real_path: String = Settings.path
	Settings.path = "user://test_settings.cfg"
	DirAccess.remove_absolute(Settings.path)
	Settings.apply()
	var menu := MenuScript.new()
	var got := []
	menu.start_pressed.connect(func(): got.append("new"))
	menu.skip_tutorial_pressed.connect(func(): got.append("skip"))
	menu.exit_pressed.connect(func(): got.append("exit"))
	add_child(menu)
	_press(menu, "New Game")
	_press(menu, "Skip Tutorial")
	_press(menu, "Exit Game")
	check(got == ["new", "skip", "exit"], "New Game, Skip Tutorial and Exit Game each send their signal")
	check(menu.volume_slider.value == 100, "volume starts at 100%")
	_press(menu, "Options")
	check(menu.volume_slider.is_visible_in_tree(), "Options shows the audio slider")
	menu.volume_slider.value = 50
	check(absf(db_to_linear(AudioServer.get_bus_volume_db(0)) - 0.5) < 0.01, "the slider changes the game volume")
	menu.volume_slider.value = 0
	check(AudioServer.is_bus_mute(0), "zero is silent")
	menu.volume_slider.value = 30
	check(not AudioServer.is_bus_mute(0), "raising it again unmutes")
	_press(menu, "Back")
	check(not menu.volume_slider.is_visible_in_tree(), "Back returns to the menu")
	menu.queue_free()
	var again := MenuScript.new()
	add_child(again)
	check(again.volume_slider.value == 30, "the volume is remembered")
	again.queue_free()
	DirAccess.remove_absolute(Settings.path)
	Settings.path = real_path
	Settings.apply()
	await get_tree().process_frame


# --- Map -----------------------------------------------------------------------

func test_main_and_map() -> void:
	var main = MainScene.instantiate()
	add_child(main)
	await get_tree().process_frame
	check(main.current.get_script() == MenuScript, "the game opens on the main menu")
	main.start_game()
	await get_tree().process_frame
	check(main.current.get_script() == IntroScript, "starting shows the story card")
	main.current.submit("Sir Testalot")
	for i in 80:
		if main.current.get_script() == TutorialScript:
			break
		await get_tree().create_timer(0.1).timeout
	check(main.current.get_script() == TutorialScript and Game.hero_name == "Sir Testalot", "naming the hero starts the tutorial")
	main.current.finished.emit({})
	await get_tree().process_frame
	check(main.current.get_script() == MapScript, "tutorial leads to the World Map")
	main.skip_tutorial()
	await get_tree().process_frame
	check(main.current.get_script() == MapScript, "Skip tutorial goes straight to the World Map")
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


# --- Tutorial ------------------------------------------------------------------

func _tick(t, n: int, inp: Dictionary = {}) -> void:
	var full := {"move": Vector2.ZERO, "attack": false, "mop_down": false, "interact_pressed": false, "interact_held": false}
	full.merge(inp, true)
	for i in n:
		t.tick(DT, full)


func _tut_tp(t, p: Vector2) -> void:
	t.player.position = p
	t.vel = Vector2.ZERO
	t.stun = 0.0


## Plays the whole tutorial, cleaning everything. `speedy` finishes inside the
## bonus time; otherwise the bonus runs out first and cleaning carries on.
func test_tutorial(speedy: bool) -> void:
	Game.new_game(7)
	var label := "fast" if speedy else "slow"
	var t = TutorialScript.new()
	t.setup_tutorial("Sir Testalot")
	add_child(t)
	await get_tree().process_frame
	check(t.state == "knight" and not t.player.visible, "%s: starts as the knight" % label)
	# Walk north out of the Entrance Hall into the Guard Room, in small
	# steps like a real frame rate (big steps can hop over a gap at a doorway).
	var full_up := {"move": Vector2.UP, "attack": false, "mop_down": false, "interact_pressed": false, "interact_held": false}
	for i in 600:
		t.tick(1.0 / 144.0, full_up)
	check(t.knight.position.y < t.ROOM_GUARD.end.y, "%s: knight walks into the Guard Room (%s)" % [label, str(t.knight.position)])
	# The portcullis keeps the knight out of the treasure hall for now.
	t.knight.position = Vector2(780, 760)
	_tick(t, 30, {"move": Vector2.LEFT})
	check(t.knight.position.x >= t.ROOM_GUARD.position.x, "%s: portcullis is shut while the skeleton stands" % label)
	# Fight the skeleton: three hits.
	t.knight.position = t.skeleton.position + Vector2(0, 40)
	t.knight.facing = Vector2.UP
	var hits := 0
	for i in 10:
		if not t.skeleton.alive:
			break
		_tick(t, 1, {"attack": true})
		hits += 1
		_tick(t, 15)
	check(not t.skeleton.alive and hits == 3, "%s: skeleton falls in 3 hits" % label)
	_tick(t, 60)
	check(t.knight.flash >= 0.0, "%s: knight survives the skeleton" % label)
	# Over to the chest.
	t.knight.position = Vector2(800, 760)
	var full_left := {"move": Vector2.LEFT, "attack": false, "mop_down": false, "interact_pressed": false, "interact_held": false}
	for i in 1200:
		t.tick(1.0 / 144.0, full_left)
	check(t.knight.position.x < t.ROOM_TREASURE.end.x, "%s: gate opens and the knight reaches the Treasure Room" % label)
	# The slow run opens the chest from its west side; the knight should
	# step round to the east before the trap springs.
	t.knight.position = t.CHEST_POS + (Vector2(50, 0) if speedy else Vector2(-40, 30))
	_tick(t, 5, {"interact_held": true})
	check(not t.chest_opened, "%s: chest needs a hold" % label)
	_tick(t, 40, {"interact_held": true})
	check(t.chest_opened and t.state in ["trap", "chase"], "%s: holding E opens the chest and springs the trap" % label)
	# Hands off: the boulder chases the knight down.
	for i in 600:
		if t.state != "knight" and t.state != "trap" and t.state != "chase":
			break
		_tick(t, 1, {"move": Vector2.LEFT, "interact_pressed": true})
	check(t.boulder.position.x < t.TRAP_START.x + 20.0 or t.corpse != null, "%s: boulder starts behind the knight" % label)
	check(t.corpse != null and absf(t.corpse.position.x - t.KILL_X) < 60.0, "%s: boulder catches the knight at the marked spot (x=%d)" % [label, int(t.corpse.position.x) if t.corpse != null else -1])
	check(t.corpse != null and t.corpse.who == "Sir Testalot", "%s: the body has the hero's name" % label)
	check(t.puddles.size() >= 8, "%s: blood sprays around the body" % label)
	for i in 600:
		if t.dialog != null:
			break
		_tick(t, 1)
	check(t.revealed and t.player.visible and t.boulder.position.x >= t.BOULDER_STOP_X - 1.0, "%s: boulder stops, secret door reveals the goblin" % label)
	check(t.dialog != null and t.state == "goblin_enter", "%s: Braggus speaks" % label)
	t.advance_dialog()
	check(t.dialog != null, "%s: Braggus has a second line" % label)
	t.advance_dialog()
	_tick(t, 1)
	check(t.dialog == null and t.state == "dispose", "%s: then it's the goblin's turn" % label)
	# Carry the body to the pit.
	_tut_tp(t, t.corpse.position + Vector2(0, -20))
	_tick(t, 1, {"interact_pressed": true})
	check(t.carry == t.corpse, "%s: goblin picks up the body" % label)
	_tut_tp(t, t.PIT_POS + Vector2(0, 50))
	_tick(t, 1, {"interact_pressed": true})
	check(t.corpse.disposed and t.dialog != null, "%s: body goes down the pit and Braggus chimes in" % label)
	t.advance_dialog()
	_tick(t, 1)
	check(t.state == "clean", "%s: free cleaning, no timer yet" % label)
	# Mop one puddle, then wash the mop.
	var pd = null
	for p in t.puddles:
		if p.is_puddle():
			pd = p
			break
	_tut_tp(t, pd.position - Vector2(16, 0))
	t.player.facing = Vector2.RIGHT
	_tick(t, 20, {"mop_down": true})
	check(t.mop_filth > 0.0 and t.state == "clean", "%s: mopping dirties the mop" % label)
	var bucket = null
	for f in t.features:
		if is_instance_valid(f) and f.get_script() == t.BucketScript:
			bucket = f
	_tut_tp(t, bucket.position - Vector2(16, 0))
	t.player.facing = Vector2.RIGHT
	for i in 120:
		if t.dialog != null:
			break
		_tick(t, 1, {"mop_down": true})
	check(t.dialog != null and t.mop_filth <= 0.0, "%s: washing the mop makes Braggus start the clock" % label)
	t.advance_dialog()
	_tick(t, 1)
	check(t.state == "timed" and t.elapsed < 0.1 and t.speed_bonus() == 5 and t._hud_time.visible, "%s: 60 second bonus clock shows" % label)
	var coin_before: int = Game.coin
	if not speedy:
		_tick(t, int(t.TIMER / DT) + 5)
		check(not t.ended and t.dialog == null and t.speed_bonus() == 0, "%s: the bonus runs out but the job carries on" % label)
		t.ask_to_leave()
		var paused_at: float = t.elapsed
		_tick(t, 10)
		check(t._overlay != null and t.elapsed == paused_at, "%s: asking to leave pauses the clock" % label)
		t._start()
	for guard in 4000:
		if t.ended:
			break
		if t.mop_filth >= t.MOP_MAX - 1.0:
			_tut_tp(t, bucket.position - Vector2(16, 0))
			t.player.facing = Vector2.RIGHT
			_tick(t, 2, {"mop_down": true})
			continue
		var target = null
		for p in t.puddles:
			if is_instance_valid(p) and p.remaining() > 0.0:
				target = p
				break
		if target == null:
			_tick(t, 1)
			continue
		_tut_tp(t, target.position - Vector2(16, 0))
		t.player.facing = Vector2.RIGHT
		if speedy:
			t.elapsed = 0.0
		_tick(t, 2, {"mop_down": true})
	check(t.ended and t.dialog != null, "%s: Braggus has a parting line" % label)
	check(t.success == speedy, "%s: outcome is %s" % [label, "in time" if speedy else "too slow for the bonus"])
	t.advance_dialog()
	_tick(t, 1)
	check(t.state == "results", "%s: results screen shows" % label)
	check(Game.coin - coin_before == (15 if speedy else 10), "%s: pays %d coin (got %d)" % [label, 15 if speedy else 10, Game.coin - coin_before])
	check(Game.inventory.size() == 3, "%s: the knight's gear goes to the inventory" % label)
	t.queue_free()
	await get_tree().process_frame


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
			var kinds = L.rooms.map(func(r): return r.kind)
			var problems = []
			if L.rooms.size() < s.rooms[0] or L.rooms.size() > s.rooms[1]:
				problems.append("room count %d" % L.rooms.size())
			if f.size() < s.advanced[0] or f.size() > s.advanced[1]:
				problems.append("feature count %d" % f.size())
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
	var missing = Gen.FEATURES.keys().filter(func(x): return not seen.has(x))
	check(missing.is_empty(), "every advanced feature shows up across rolls %s" % str(missing))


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
	var d = await _make_dungeon("large", 7, CORE)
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

	# No limit on footprints, however many there are already.
	for i in 400:
		d.spawn_puddle("footprint", blood.position + Vector2(300 + i, 0), 7)
	var many: int = d.puddles.filter(func(p): return p.kind == "footprint").size()
	blood.progress = 0.0
	_walk(d, blood.position, blood.position + Vector2(4, 0))
	for i in 6:
		d.move_creature(d.player, Vector2(26, 0), 0.0)
	check(d.puddles.filter(func(p): return p.kind == "footprint").size() > many, "footprints still appear with %d already down" % many)
	var slow_sum := 0.0
	for f in d.features:
		if f.counts():
			slow_sum += d._room_weight(f.anchor()) * f.mess_weight() * f.remaining()
	check(absf(slow_sum - d.mess_left()) < 0.01, "running footprint score matches a full count")
	for p in d.puddles.duplicate():
		if p.kind == "footprint":
			d.remove_feature(p)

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
	var trail: Array = d.puddles.slice(n_blood).filter(func(p): return p.kind == "blood")
	check(trail.size() >= 2 and trail[-1].radius < trail[0].radius, "the trail's drops get smaller (%.1f -> %.1f)" % [trail[0].radius if trail.size() > 0 else 0.0, trail[-1].radius if trail.size() > 0 else 0.0])
	corpse.dragged = d.TRAIL_LENGTH
	var n_dry = d.puddles.filter(func(p): return p.kind == "blood").size()
	for i in 30:
		d.step(DT, Vector2(1, 0), false, false, false, false)
		d.step(DT, Vector2(-1, 0), false, false, false, false)
	check(d.puddles.filter(func(p): return p.kind == "blood").size() == n_dry, "after a long drag the body stops bleeding")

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


## Drop everything and stand still somewhere.
func _calm(d) -> void:
	for m in d.monsters:
		m.sleep = 100000.0


func _steps(d, n: int, mop := false, press := false, hold := false) -> void:
	for i in n:
		d.step(DT, Vector2.ZERO, mop, press and i == 0, false, hold)


## Finish a small dungeon after `seconds`, spotless or not. Returns the coin earned.
func _paid_after(seconds: float, spotless: bool) -> int:
	var d = await _make_dungeon("small", 21, [])
	_calm(d)
	d.elapsed = seconds
	if spotless:
		for f in d.features.duplicate():
			if is_instance_valid(f) and f.counts():
				d.features.erase(f)
				d.fixtures.erase(f)
				d.puddles.erase(f)
				f.queue_free()
		d._print_mess = 0.0
	var before: int = Game.coin
	d.finish()
	var paid: int = Game.coin - before
	d.queue_free()
	await get_tree().process_frame
	return paid


func test_speed_bonus() -> void:
	Game.new_game(42)
	var d = await _make_dungeon("small", 21, [])
	_calm(d)
	d.elapsed = 5000.0
	_steps(d, 5)
	check(not d.ended and d.running, "a slow clean never times out")
	check(d.speed_bonus() == 0, "the speed bonus is gone by then")
	d.ask_to_leave()
	check(not d.running and not d.ended and d._overlay != null, "Q pauses and asks before leaving")
	d._start()
	check(d.running and d._overlay == null, "...and you can keep cleaning")
	d.ask_to_leave()
	var before: int = Game.coin
	var due: int = maxi(0, d.pay_so_far() - d.bribes)
	d._close_overlay()
	d.finish()
	check(d.ended and Game.coin - before == due, "leaving early pays for what's clean (%d coin)" % due)
	d.queue_free()
	await get_tree().process_frame
	# Small dungeon: 60 pay + 12 spotless + up to 45 for speed.
	check(await _paid_after(0.0, true) == 117, "an instant spotless clean earns the full 45 coin speed bonus")
	check(await _paid_after(100.0, true) == 92, "a spotless clean at 1:40 earns 20 of it")
	check(await _paid_after(500.0, true) == 72, "a slow spotless clean still gets full pay")
	check(await _paid_after(0.0, false) < 60, "leaving at once earns no bonus")
	# The debt has no deadline.
	Game.new_game(42)
	Game.day = 200
	var main = MainScene.instantiate()
	add_child(main)
	await get_tree().process_frame
	main.show_map()
	check(main.current.get_script() == MapScript and Game.debt == Game.DEBT_TOTAL, "day 200 with the debt unpaid is not game over")
	Game.debt = 0
	main.show_map()
	check(main.current.get_script() != MapScript, "paying off the debt still wins")
	main.queue_free()
	await get_tree().process_frame
	Game.new_game(42)


func test_new_features() -> void:
	# Pots
	var d = await _make_dungeon("medium", 21, ["breakable_pots", "slimes"])
	_calm(d)
	var pot = _first(d, "pot.gd")
	var goo = func(): return d.puddles.filter(func(p): return p.kind == "goo").size()
	var n0: int = goo.call()
	check(n0 > 0, "some pots are already smashed")
	_walk(d, pot.position + Vector2(40, 0), pot.position + Vector2(18, 0))
	check(goo.call() == n0 + 1 and not d.features.has(pot), "walking into a pot leaves goo")
	pot = _first(d, "pot.gd")
	var slime = d.monsters[0]
	slime.home = Rect2()
	slime.position = pot.position + Vector2(30, 0)
	d.move_creature(slime, Vector2(-15, 0), 1.0)
	check(goo.call() == n0 + 2, "monsters break pots too")
	pot = _first(d, "pot.gd")
	d.object_moved(pot.position, 9.0)
	check(goo.call() == n0 + 3, "so do rolling objects")
	d.queue_free()
	await get_tree().process_frame

	# Flamethrowers
	d = await _make_dungeon("medium", 22, ["flamethrowers"])
	_calm(d)
	var fl = _first(d, "flamethrower.gd")
	var states := {}
	var both_off := false
	for i in 90:
		states[[fl.is_lit(0), fl.is_lit(1)]] = true
		both_off = both_off or not (fl.is_lit(0) or fl.is_lit(1))
		_steps(d, 1)
	check(states.size() >= 3 and both_off, "flames cycle on and off")
	while not fl.is_lit(0):
		_steps(d, 1)
	_tp(d, fl.curtain_rect(0).get_center())
	_steps(d, 1)
	check(d.stun > 0.0 and d.stun_kind == "fire" and not fl.curtain_rect(0).has_point(d.player.position), "flames burn and shove the goblin out")
	_tp(d, fl.position)
	d._interact()
	check(fl.remaining() == 0.0 and not fl.is_lit(0), "the lever shuts them off")
	_walk(d, fl.plate + Vector2(0, 40), fl.plate)
	check(fl.burning, "the pressure plate starts them again")
	d.queue_free()
	await get_tree().process_frame

	# Furniture: lift, push onto the outline, pull out of a corner
	d = await _make_dungeon("medium", 23, ["furniture"])
	_calm(d)
	var fu = _first(d, "furniture.gd")
	_tp(d, fu.position + Vector2(20, 0))
	_steps(d, 40, false, false, true)
	check(fu.upright and fu.remaining() == 0.5, "holding E sets furniture upright")
	fu.position = fu.target + Vector2(60, 0)
	_tp(d, fu.position + Vector2(32, 0))
	for i in 60:
		if fu.placed:
			break
		d.step(DT, Vector2.LEFT, false, false, false, false)
	check(fu.placed and fu.remaining() == 0.0, "pushing it onto its outline puts it back")
	var stuck = _first(d, "furniture.gd", func(f): return not f.placed)
	stuck.upright = true
	stuck.position = stuck.home.position + Vector2(17, 17)
	_tp(d, stuck.position + Vector2(30, 0))
	for i in 20:
		d.step(DT, Vector2.RIGHT, false, false, false, true)
	check(stuck.position.x > stuck.home.position.x + 60, "holding E pulls it out of a corner")
	d.queue_free()
	await get_tree().process_frame

	# Mold
	d = await _make_dungeon("small", 24, ["sentient_mold"])
	_calm(d)
	var mold = func(): return d.puddles.filter(func(p): return p.kind == "mold")
	var m0: int = mold.call().size()
	_steps(d, int(30.0 / DT))
	check(mold.call().size() > m0 + 5, "mold spreads (%d -> %d in 30 s)" % [m0, mold.call().size()])
	_steps(d, int(300.0 / DT))
	check(mold.call().size() <= d.MAX_MOLD, "...up to a cap (%d)" % mold.call().size())
	var patch = mold.call()[0]
	patch.progress = 0.5
	_steps(d, 60)
	check(patch.progress < 0.5, "half-mopped mold grows back")
	for p in mold.call():
		d.remove_feature(p)
	_steps(d, int(10.0 / DT))
	check(mold.call().is_empty(), "fully mopped mold stays gone")
	d.queue_free()
	await get_tree().process_frame

	# Spirits
	d = await _make_dungeon("large", 25, ["unbound_spirits"])
	_calm(d)
	var spirits = d.features.filter(func(f): return f.get_script() == d.SpiritScript)
	check(spirits.size() == 3 and spirits.map(func(s): return s.color_name) == ["cyan", "magenta", "lime"], "a large dungeon has three spirits, one of each color")
	var visited := {}
	var off_floor := 0
	for i in int(60.0 / DT):
		_steps(d, 1)
		visited[spirits[0].room_id] = true
		if spirits.any(func(s): return not d.is_walkable(s.position, 5.0)):
			off_floor += 1
	check(visited.size() >= 3 and off_floor == 0, "spirits drift between rooms and stay reachable (%d rooms)" % visited.size())
	check(d.puddles.any(func(p): return p.kind == "ectoplasm"), "they drip ectoplasm")
	var wrong = _first(d, "totem.gd", func(t): return t.color_name == "lime")
	_tp(d, wrong.position)
	wrong.interact()
	check(not spirits[0].can_interact(), "the wrong totem does nothing")
	var right = _first(d, "totem.gd", func(t): return t.color_name == "cyan")
	_tp(d, right.position)
	right.interact()
	check(d.tool.node == right and not wrong.carried, "picking up another totem sets the first one down")
	# Chase it on foot from across its room.
	_tp(d, d.rooms[spirits[0].room_id].rect.get_center())
	var caught := false
	for i in int(20.0 / DT):
		if spirits[0].in_reach(d.player.position):
			spirits[0].interact()
			caught = true
			break
		d.step(DT, spirits[0].position - d.player.position, false, false, false, false)
	check(caught and d.tool.is_empty() and not d.features.has(spirits[0]) and not d.features.has(right), "the matching totem binds the spirit after a chase")
	d.queue_free()
	await get_tree().process_frame


## Walk the goblin around like a player would: get behind the rat, drive it
## towards a cage in the middle of the room.
func test_rat_herding() -> void:
	for s in 8:
		var d = await _make_dungeon("small", 40 + s, ["rats"])
		for m in d.monsters.slice(1):
			d.remove_feature(m)
		var rat = d.monsters[0]
		_tp(d, _supply(d, "cage").position)
		d._interact()
		var cage = d.tool.node
		var t := 0.0
		while cage.rat == null and t < 90.0:
			t += DT
			var room: Dictionary = d.room_at(rat.position)
			if d.tool.has("node"):
				# Carry the cage to wherever the rat is and set it down.
				_tp(d, room.rect.get_center())
				d._drop_held()
			elif cage.position.distance_to(rat.position) > 260.0:
				_tp(d, cage.position)
				cage.interact()
			var behind: Vector2 = rat.position + (rat.position - cage.position).normalized() * 45.0
			d.step(DT, behind - d.player.position, false, false, false, false)
		if cage.rat != null:
			_tp(d, cage.position)
			cage.interact()
			var maint = d.room_named("maintenance").rect
			_tp(d, maint.position + Vector2(40, maint.size.y - 40))
			d.player.facing = Vector2.UP
			d._drop_held()
			check(not d.features.has(rat) and d.monsters.is_empty(), "rat %d herded in %.1f s and delivered" % [s, t])
		else:
			check(false, "rat %d never got caught" % s)
		d.queue_free()
		await get_tree().process_frame


## Putt the head room by room with real charge-and-release strokes.
func test_golf_course() -> void:
	for s in 4:
		var d = await _make_dungeon(["small", "medium"][s % 2], 60 + s, ["head_golf"])
		_calm(d)
		var head = _first(d, "golf_head.gd")
		var strokes := 0
		while d.features.has(head) and strokes < 80:
			var goal := _next_waypoint(d, head.position)
			var away: Vector2 = (goal - head.position).normalized()
			_tp(d, head.position - away * 25.0)
			strokes += 1
			d.step(DT, Vector2.ZERO, true, true, false, false)
			var hold: float = clampf((head.position.distance_to(goal) - 80.0) / 500.0, 0.05, 1.0)
			_steps(d, int(hold * head.CHARGE_TIME / DT), true)
			_steps(d, 1)
			_tp(d, Vector2(-500, -500))
			for i in 300:
				if not d.features.has(head) or head.vel == Vector2.ZERO:
					break
				_steps(d, 1)
		check(not d.features.has(head) and d._cheer_ttl > 0.0, "head sunk in %d strokes, with a cheer" % strokes)
		d.queue_free()
		await get_tree().process_frame


## Next point on the way to the disposal fixture: the far end of the doorway
## that leads there, or the fixture itself.
func _next_waypoint(d, p: Vector2) -> Vector2:
	var goal: int = d.room_named("disposal").id
	var here := -1
	for r in d.rooms:
		if r.rect.has_point(p):
			here = r.id
	if here < 0:
		var c: Dictionary = d.room_at(p)
		here = c.a if _hops(d, c.a, goal) < _hops(d, c.b, goal) else c.b
		return d.disposal.position if here == goal else d.rooms[here].rect.get_center()
	if here == goal:
		return d.disposal.position
	for c in d.corridors:
		for pair in [[c.a, c.b], [c.b, c.a]]:
			if pair[0] == here and _hops(d, pair[1], goal) < _hops(d, here, goal):
				var mouth: Vector2 = c.rect.intersection(d.rooms[here].rect).get_center()
				var exit: Vector2 = c.rect.intersection(d.rooms[pair[1]].rect).get_center()
				return mouth if p.distance_to(mouth) > 45.0 else exit
	return p


func _hops(d, from: int, to: int) -> int:
	var dist := {from: 0}
	var queue := [from]
	while not queue.is_empty():
		var a: int = queue.pop_front()
		if a == to:
			return dist[a]
		for c in d.corridors:
			for pair in [[c.a, c.b], [c.b, c.a]]:
				if pair[0] == a and not dist.has(pair[1]):
					dist[pair[1]] = dist[a] + 1
					queue.append(pair[1])
	return 999


# --- Custom dungeon ----------------------------------------------------------------

func test_custom() -> void:
	var rng = RandomNumberGenerator.new()
	var everything: Array = Gen.BASIC_FEATURES.keys() + Gen.FEATURES.keys()
	var bad := []
	for n in range(Gen.CUSTOM_MIN_PUBLIC, Gen.CUSTOM_MAX_PUBLIC + 1):
		for i in 20:
			rng.seed = n * 100 + i
			var on: Array = everything.filter(func(_f): return rng.randf() < 0.5)
			var L = Gen.generate_custom(n, on, rng)
			if L.rooms.filter(func(r): return r.public).size() != n:
				bad.append("%d public rooms wanted" % n)
			if not _graph_connected(L) or not _public_connected(L):
				bad.append("%d rooms not connected" % n)
			var got: Array = L.basics + L.features
			if got.size() != on.size() or on.any(func(f): return not got.has(f)):
				bad.append("features differ")
	check(bad.is_empty(), "custom layouts have exactly the chosen rooms and features %s" % str(bad.slice(0, 3)))

	# The panel on the map
	Game.new_game(5)
	var main = MainScene.instantiate()
	add_child(main)
	await get_tree().process_frame
	main.skip_tutorial()
	var map = main.current
	map.select("custom")
	check(map._checks.size() == everything.size(), "the checklist lists all %d features" % everything.size())
	map.set_all_custom(false)
	check(map._custom_start.disabled, "can't start with nothing to clean")
	map._checks["broken_gear"].button_pressed = true
	check(map._custom_start.disabled, "...or with only gear lying around")
	map._checks["reanimator"].button_pressed = true
	map._checks["gluttony_demon"].button_pressed = true
	check(not map._checks["reanimator"].button_pressed, "only one Disposal Room variant at a time")
	map.set_all_custom(false)
	map._checks["rats"].button_pressed = true
	map.set_custom_rooms(6)
	check(not map._custom_start.disabled, "ready with rats switched on")
	var day = Game.day
	var coin = Game.coin
	Game.fallen = [{"name": "Sir Later", "title": "Knight", "wealth": 1.0, "items": []}]
	map.custom_chosen.emit()
	await get_tree().process_frame
	var d = main.current
	check(d.get_script() == DungeonScript and d.public_rooms().size() == 6 and d.layout.features == ["rats"] and d.layout.basics == [], "starts the dungeon that was picked")
	check(d.features.all(func(f): return f.get_script() in [d.MonsterScript, d.SupplyScript, d.BucketScript, d.DisposalScript]), "nothing in it but rats and fixtures")
	d.finish()
	check(Game.day == day and Game.coin == coin and Game.fallen.size() == 1 and Game.inventory.is_empty(), "practice costs no day, pays nothing, keeps nothing")
	d.finished.emit({})
	await get_tree().process_frame
	check(main.current.get_script() == MapScript and main.current.selected == "custom" and Game.custom_dungeon.public_rooms == 6, "back to the map with the settings kept")
	main.queue_free()
	await get_tree().process_frame

	# Every single feature on its own starts dirty and can be finished.
	for f in everything:
		if Gen.NO_MESS_ALONE.has(f):
			continue
		await bot_clean("small", [], 300, {"public_rooms": 2, "features": [f]})
	await bot_clean("large", [], 301, {"public_rooms": 14, "features": everything.filter(func(f): return f != "reanimator")})
	Game.new_game(42)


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


func bot_clean(size: String, forced: Array, seed_value: int, custom := {}) -> void:
	var d
	if custom.is_empty():
		d = await _make_dungeon(size, seed_value, forced)
	else:
		d = DungeonScript.new()
		d.setup({"name": "Custom", "overlord": "You", "mob": "Gremlin", "custom": custom}, seed_value)
		add_child(d)
		await get_tree().process_frame
		d._start()
		check(not d.is_spotless(), "custom %s starts dirty" % str(custom.features))
	var label = "%s %s" % [size, str(d.layout.basics.size()) + " basic + " + str(d.layout.features)]
	var guard = 0
	while not d.ended and guard < 6000:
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
					target.interact()
				elif target.kind == "rat":
					if target.cage == null:
						# Cage first, then the rat walks into it.
						_tp(d, _supply(d, "cage").position)
						_supply(d, "cage").interact()
						var cage = d.tool.node
						d._drop_held()
						_tp(d, Vector2(-500, -500))
						target.position = cage.position
						target.sleep = 5.0
						_steps(d, 25)
					else:
						target.cage.interact()
						_tp(d, d.room_named("maintenance").rect.get_center())
						d._drop_held()
				else:
					d._swing()
			"tripwire.gd":
				_ensure_tool(d, "wire")
				_tp(d, target.post(0))
				d._interact()
				_tp(d, target.post(1))
				d._interact()
			"golf_head.gd":
				var around := Vector2.from_angle(guard * 0.7)
				target.position = d.disposal.position + around * 70.0
				_tp(d, target.position + around * 25.0)
				d.step(DT, Vector2.ZERO, true, true, false, false)
				_steps(d, 60)
			"furniture.gd":
				if not target.upright:
					_hold_until(d, target, func(): return target.upright)
				else:
					target.shift((target.target - target.position).limit_length(8.0))
			"flamethrower.gd":
				_tp(d, target.position)
				target.interact()
			"spirit.gd":
				if d.tool.get("type", "") != "totem" or d.tool.node.color_name != target.color_name:
					_first(d, "totem.gd", func(t): return t.color_name == target.color_name).interact()
				_tp(d, target.position)
				target.interact()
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
	check(Gen.SIZES.small.bonus_time == 180.0 and Gen.SIZES.medium.bonus_time == 300.0 and Gen.SIZES.large.bonus_time == 480.0, "speed bonus runs out after 3, 5 and 8 minutes")
	check(absf(DungeonScript.MOP_MAX / DungeonScript.FILTH_PER_SECOND - 10.7) < 0.1, "mop takes ~10.7s of scrubbing to fill")
