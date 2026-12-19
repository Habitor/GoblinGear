extends Node2D
## Phase 1: Dungeon Cleaning.
##
## A timed top-down level. Public rooms are what adventurers see, so mess left
## there costs three times as much as mess left in private rooms.
## Controls: WASD/arrows move, hold SPACE to scrub, E to interact
## (pick up / drop bodies, bonk slimes, hold to reset traps).

signal finished(result: Dictionary)

const ItemDB = preload("res://scripts/data/item_db.gd")
const UI = preload("res://scripts/ui/ui.gd")
const GoblinScript = preload("res://scripts/dungeon/goblin.gd")
const SlimeScript = preload("res://scripts/dungeon/slime.gd")
const TaskScript = preload("res://scripts/dungeon/dungeon_task.gd")

const TIME_LIMIT := 90.0
const PLAYER_RADIUS := 12.0
const SPEED := 210.0
const CARRY_SPEED := 130.0
const REACH := 30.0
const PUBLIC_WEIGHT := 3.0
const PRIVATE_WEIGHT := 1.0
const BASE_PAY := 80
const MAX_PUDDLES := 14

const DUNGEON_NAME := "The Lair of Grimbald"

## Rooms first, corridors after. Corridors overlap the rooms they join so the
## goblin can walk between them. "spawn" marks rooms that get messes.
var rooms := [
	{"name": "Gate House", "rect": Rect2(40, 90, 280, 250), "public": true, "spawn": true},
	{"name": "Treasure Room", "rect": Rect2(480, 80, 340, 280), "public": true, "spawn": true},
	{"name": "Sacrificial Chamber", "rect": Rect2(480, 460, 340, 230), "public": true, "spawn": true},
	{"name": "Supply Closet", "rect": Rect2(40, 480, 230, 210), "public": false, "spawn": true},
	{"name": "Corpse Disposal", "rect": Rect2(980, 460, 260, 230), "public": false, "spawn": false},
	{"name": "Ritual Circle", "rect": Rect2(980, 80, 260, 240), "public": false, "spawn": true},
	{"name": "Hallway", "rect": Rect2(290, 180, 220, 80), "public": true, "spawn": true, "corridor": true},
	{"name": "Service Stair", "rect": Rect2(130, 310, 80, 200), "public": false, "spawn": false, "corridor": true},
	{"name": "Catacombs", "rect": Rect2(610, 330, 80, 160), "public": true, "spawn": false, "corridor": true},
	{"name": "Maintenance Tunnel", "rect": Rect2(790, 545, 220, 70), "public": false, "spawn": false, "corridor": true},
	{"name": "Back Passage", "rect": Rect2(790, 170, 220, 60), "public": false, "spawn": false, "corridor": true},
	{"name": "Chute Shaft", "rect": Rect2(1080, 290, 60, 200), "public": false, "spawn": false, "corridor": true},
]
var chute_pos := Vector2(1110, 600)
var chute_radius := 40.0

var rng := RandomNumberGenerator.new()
var player: Node2D
var tasks: Array = []
var slimes: Array = []
var carried_corpse: Node2D = null
var collected: Array = []
var time_left := TIME_LIMIT
var running := false
var ended := false
var stun := 0.0
var bonk_cooldown := 0.0
var recognitions: Array = []
var _messages: Array = []  # [{text, ttl}]

var _hud_time: Label
var _hud_clean: Label
var _hud_gear: Label
var _hud_hint: Label
var _hud_toast: Label
var _layer: CanvasLayer
var _overlay: Control


func _ready() -> void:
	rng.seed = Game.rng.randi()
	_build_level()
	_build_hud()
	_show_intro()


# --- Level generation ------------------------------------------------------

func _build_level() -> void:
	player = GoblinScript.new()
	player.position = rooms[3].rect.get_center()
	var day_extra := mini(Game.day - 1, 4)

	var public_spawn := rooms.filter(func(r): return r.public and r.spawn)
	var private_spawn := rooms.filter(func(r): return not r.public and r.spawn)

	for i in 7 + day_extra:
		_spawn_task("blood", _random_point(public_spawn[i % public_spawn.size()]))
	for i in 2 + day_extra / 2:
		_spawn_task("blood", _random_point(private_spawn[i % private_spawn.size()]))
	_spawn_task("trap", _random_point(rooms[0]))
	_spawn_task("trap", _random_point(rooms[1]))
	if day_extra >= 2:
		_spawn_task("trap", _random_point(rooms[2]))

	# Some anonymous unfortunates, each with one piece of broken gear.
	var nobody := ["Some Guy", "A Bard", "Gary"]
	for i in 2:
		var c := _spawn_task("corpse", _random_point(public_spawn[(i + 1) % public_spawn.size()]))
		c.who = nobody[rng.randi_range(0, nobody.size() - 1)]
		c.items = [Game.make_item(ItemDB.random_loot_id(rng))]

	# Adventurers the goblin sold gear to who did not come back.
	for f in Game.fallen:
		var c := _spawn_task("corpse", _random_point(public_spawn[rng.randi_range(0, public_spawn.size() - 1)]))
		c.who = f.name
		var loot: Array = []
		for it in f.items:
			var again := Game.make_item(it.id, f.name)
			loot.append(again)
		# Rich adventurers carry extra goodies.
		for k in int(round(f.wealth)):
			loot.append(Game.make_item(ItemDB.random_loot_id(rng), f.name))
		c.items = loot
		recognitions.append("%s the %s is in here somewhere. Still wearing your handiwork." % [f.name, f.title])
	Game.fallen.clear()

	# Loose gear
	for i in 4:
		var room = rooms[rng.randi_range(0, 5)]
		var g := _spawn_task("gear", _random_point(room))
		g.item = Game.make_item(ItemDB.random_loot_id(rng))

	# Slimes
	for i in 2 + day_extra / 2:
		var s := SlimeScript.new()
		s.position = _random_point(public_spawn[(i + 1) % public_spawn.size()])
		s.dir = Vector2.from_angle(rng.randf() * TAU)
		add_child(s)
		slimes.append(s)

	add_child(player)


func _spawn_task(kind: String, pos: Vector2) -> Node2D:
	var t := TaskScript.new()
	t.setup(kind, rng)
	t.position = pos
	add_child(t)
	tasks.append(t)
	return t


func _random_point(room: Dictionary) -> Vector2:
	var r: Rect2 = room.rect.grow(-40)
	return Vector2(rng.randf_range(r.position.x, r.end.x), rng.randf_range(r.position.y, r.end.y))


# --- Geometry --------------------------------------------------------------

func is_walkable(p: Vector2, radius: float = PLAYER_RADIUS) -> bool:
	for r in rooms:
		if r.rect.grow(-radius).has_point(p):
			return true
	return false


func room_at(p: Vector2) -> Dictionary:
	for r in rooms:
		if not r.get("corridor", false) and r.rect.has_point(p):
			return r
	for r in rooms:
		if r.rect.has_point(p):
			return r
	return rooms[0]


func _move(node: Node2D, motion: Vector2, radius: float) -> bool:
	var target := node.position + motion
	if is_walkable(target, radius):
		node.position = target
		return true
	var x_only := node.position + Vector2(motion.x, 0)
	if is_walkable(x_only, radius):
		node.position = x_only
		return false
	var y_only := node.position + Vector2(0, motion.y)
	if is_walkable(y_only, radius):
		node.position = y_only
	return false


# --- Main loop -------------------------------------------------------------

func _process(delta: float) -> void:
	queue_redraw()
	_tick_messages(delta)
	if not running:
		if not ended and _overlay != null and Input.is_action_just_pressed("scrub"):
			_start()
		return
	var input := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	step(delta, input, Input.is_action_pressed("scrub"), Input.is_action_just_pressed("interact"), Input.is_action_pressed("interact"))


## One simulation step. Separated from input so tests can drive it.
func step(delta: float, input: Vector2, scrub_held: bool, interact_pressed: bool, interact_held: bool) -> void:
	time_left -= delta
	bonk_cooldown = maxf(0.0, bonk_cooldown - delta)
	stun = maxf(0.0, stun - delta)
	player.stunned = stun

	# Movement
	if stun <= 0.0 and input.length() > 0.0:
		var speed := CARRY_SPEED if carried_corpse else SPEED
		if scrub_held:
			speed *= 0.35
		_move(player, input.normalized() * speed * delta, PLAYER_RADIUS)
		player.facing = input
	player.carrying = carried_corpse != null
	player.scrubbing = false

	# Gear is picked up just by walking over it
	for t in tasks:
		if t.kind == "gear" and not t.done and player.position.distance_to(t.position) < t.radius + PLAYER_RADIUS:
			t.done = true
			collected.append(t.item)
			toast("Found: %s" % t.item.name)

	if stun <= 0.0:
		if scrub_held and carried_corpse == null:
			_scrub(delta)
		if interact_pressed:
			_interact()
		if interact_held:
			_reset_traps(delta)

	_update_slimes(delta)
	_update_hint()
	_update_hud()

	if time_left <= 0.0 or _all_done():
		finish()


func _scrub(delta: float) -> void:
	var rate := 1.6 if Game.upgrades.get("mop", false) else 1.0
	for t in tasks:
		if t.done or not (t.kind == "blood" or t.kind == "puddle"):
			continue
		if player.position.distance_to(t.position) < t.radius + REACH * 0.6:
			player.scrubbing = true
			t.progress += delta * rate / t.work
			if t.progress >= 1.0:
				t.done = true


func _reset_traps(delta: float) -> void:
	for t in tasks:
		if t.kind == "trap" and not t.done and player.position.distance_to(t.position) < t.radius + REACH:
			t.progress += delta / t.work
			if t.progress >= 1.0:
				t.done = true
				toast("Trap reset. Snap snap!")


func _interact() -> void:
	# Bonk the nearest slime first, it is the most urgent thing.
	var s := _nearest_slime(REACH + 24.0)
	if s != null and bonk_cooldown <= 0.0:
		bonk_cooldown = 0.35
		s.hp -= 1
		s.hit_flash = 0.15
		s.dir = (s.position - player.position).normalized()
		_move(s, s.dir * 30.0, s.radius)
		if s.hp <= 0:
			slimes.erase(s)
			var splat := _spawn_task("puddle", s.position)
			splat.radius = 20
			s.queue_free()
			toast("Splat! (Now mop that up.)")
		return
	if carried_corpse != null:
		if player.position.distance_to(chute_pos) < chute_radius + REACH:
			carried_corpse.done = true
			carried_corpse.carried = false
			carried_corpse = null
			toast("Down the chute it goes. Goodbye, friend.")
		else:
			carried_corpse.carried = false
			carried_corpse.position = player.position + Vector2(0, 16)
			carried_corpse = null
		return
	for t in tasks:
		if t.kind == "corpse" and not t.done and not t.carried and player.position.distance_to(t.position) < t.radius + REACH:
			t.carried = true
			carried_corpse = t
			for it in t.items:
				collected.append(it)
			if t.items.size() > 0:
				toast("Looted %d item(s) off %s." % [t.items.size(), t.who])
			t.items = []
			return


func _nearest_slime(max_dist: float) -> Node2D:
	var best: Node2D = null
	var best_d := max_dist
	for s in slimes:
		var d := player.position.distance_to(s.position)
		if d < best_d:
			best_d = d
			best = s
	return best


func _update_slimes(delta: float) -> void:
	var puddles := tasks.filter(func(t): return t.kind == "puddle" and not t.done).size()
	for s in slimes:
		s.turn_timer -= delta
		if s.turn_timer <= 0.0:
			s.turn_timer = rng.randf_range(1.0, 2.5)
			# Slimes are drawn to the goblin, a bit.
			var to_player: Vector2 = (player.position - s.position).normalized()
			s.dir = (Vector2.from_angle(rng.randf() * TAU) + to_player * 0.6).normalized()
		if not _move(s, s.dir * s.SPEED * delta, s.radius):
			s.dir = -s.dir.rotated(rng.randf_range(-0.6, 0.6))
		s.drip_timer -= delta
		if s.drip_timer <= 0.0:
			s.drip_timer = rng.randf_range(3.5, 5.5)
			if puddles < MAX_PUDDLES:
				_spawn_task("puddle", s.position)
				puddles += 1
		if stun <= 0.0 and s.position.distance_to(player.position) < s.radius + PLAYER_RADIUS:
			stun = 0.7
			var push: Vector2 = (player.position - s.position).normalized() * 40.0
			_move(player, push, PLAYER_RADIUS)
			if carried_corpse != null:
				carried_corpse.carried = false
				carried_corpse.position = player.position
				carried_corpse = null
				toast("A slime knocked the body off your back!")
			else:
				toast("Bonked by a slime!")


func _all_done() -> bool:
	if slimes.size() > 0:
		return false
	for t in tasks:
		if t.kind != "gear" and not t.done:
			return false
	return true


# --- Scoring ---------------------------------------------------------------

func _weight_at(p: Vector2) -> float:
	return PUBLIC_WEIGHT if room_at(p).public else PRIVATE_WEIGHT


func cleanliness() -> Dictionary:
	var total := 0.0
	var left := 0.0
	var public_left := 0
	var private_left := 0
	for t in tasks:
		if t.kind == "gear":
			continue
		var pos: Vector2 = player.position if t.carried else t.position
		var w := _weight_at(pos)
		var rem: float = 0.0 if t.done else (t.remaining() if t.kind in ["blood", "puddle"] else 1.0)
		total += w
		left += w * rem
		if rem > 0.0:
			if room_at(pos).public:
				public_left += 1
			else:
				private_left += 1
	for s in slimes:
		var w := _weight_at(s.position) * 2.0
		total += w
		left += w
		if room_at(s.position).public:
			public_left += 1
		else:
			private_left += 1
	var score := 1.0 if total <= 0.0 else clampf(1.0 - left / total, 0.0, 1.0)
	return {"score": score, "public_left": public_left, "private_left": private_left}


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


func finish() -> void:
	if ended:
		return
	ended = true
	running = false
	var c := cleanliness()
	var perfect: bool = c.score >= 0.999
	var pay := int(round(BASE_PAY * c.score))
	var bonus := 0
	if perfect:
		bonus = 20 + int(maxf(0.0, time_left) * 0.5)
	for it in collected:
		Game.add_item(it)
	Game.add_coin(pay + bonus, "cleaning")
	var result := {
		"score": c.score,
		"grade": grade_for(c.score),
		"pay": pay,
		"bonus": bonus,
		"public_left": c.public_left,
		"private_left": c.private_left,
		"collected": collected.duplicate(),
		"time_left": maxf(0.0, time_left),
	}
	_show_results(result)


# --- Drawing ---------------------------------------------------------------

func _draw() -> void:
	var font := ThemeDB.fallback_font
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.06, 0.05, 0.08))
	# Corridors under rooms
	for r in rooms:
		if r.get("corridor", false):
			draw_rect(r.rect, _floor_color(r))
	for r in rooms:
		if not r.get("corridor", false):
			draw_rect(r.rect.grow(6), Color(0.2, 0.18, 0.22))
			draw_rect(r.rect, _floor_color(r))
			_draw_tiles(r.rect)
	for r in rooms:
		if not r.get("corridor", false):
			var tag := "PUBLIC" if r.public else "PRIVATE"
			var tag_col := Color(1, 0.8, 0.4, 0.9) if r.public else Color(0.6, 0.75, 1.0, 0.9)
			draw_string(font, r.rect.position + Vector2(10, 22), r.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 1, 1, 0.75))
			draw_string(font, r.rect.position + Vector2(10, 40), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, tag_col)
	# Ritual circle decoration
	draw_arc(rooms[5].rect.get_center() + Vector2(0, 20), 60, 0, TAU, 48, Color(0.7, 0.2, 0.9, 0.5), 3)
	# Chute
	draw_circle(chute_pos, chute_radius, Color(0.02, 0.02, 0.03))
	draw_arc(chute_pos, chute_radius, 0, TAU, 32, Color(0.5, 0.45, 0.4), 4)
	draw_string(font, chute_pos + Vector2(-40, chute_radius + 18), "BODY CHUTE", HORIZONTAL_ALIGNMENT_CENTER, 80, 12, Color(0.9, 0.85, 0.8))
	# Supply closet shelves
	var sc: Rect2 = rooms[3].rect
	draw_rect(Rect2(sc.position.x + 150, sc.position.y + 50, 60, 12), Color(0.45, 0.32, 0.2))
	draw_rect(Rect2(sc.position.x + 150, sc.position.y + 90, 60, 12), Color(0.45, 0.32, 0.2))
	# Treasure pile
	var tr: Rect2 = rooms[1].rect
	draw_circle(tr.position + Vector2(tr.size.x - 50, 50), 22, Color(0.9, 0.75, 0.25))
	draw_circle(tr.position + Vector2(tr.size.x - 75, 60), 14, Color(0.95, 0.8, 0.3))


func _floor_color(r: Dictionary) -> Color:
	return Color(0.3, 0.3, 0.36) if r.public else Color(0.27, 0.22, 0.2)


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


# --- HUD -------------------------------------------------------------------

func _build_hud() -> void:
	_layer = CanvasLayer.new()
	add_child(_layer)
	var bar := UI.hbox(32)
	bar.position = Vector2(16, 12)
	_layer.add_child(bar)
	_hud_time = UI.label("", 22, UI.GOLD)
	_hud_clean = UI.label("", 22)
	_hud_gear = UI.label("", 22)
	bar.add_child(UI.label("Day %d  |  %s" % [Game.day, DUNGEON_NAME], 22, UI.MUTED))
	bar.add_child(_hud_time)
	bar.add_child(_hud_clean)
	bar.add_child(_hud_gear)
	_hud_hint = UI.label("", 18, Color(1, 1, 1, 0.9))
	_hud_hint.position = Vector2(16, 692)
	_layer.add_child(_hud_hint)
	_hud_toast = UI.label("", 20, UI.GOLD)
	_hud_toast.position = Vector2(560, 692)
	_layer.add_child(_hud_toast)
	_update_hud()


func _update_hud() -> void:
	if _hud_time == null:
		return
	_hud_time.text = "Time %d" % ceili(maxf(0.0, time_left))
	_hud_clean.text = "Clean %d%%" % int(cleanliness().score * 100)
	_hud_gear.text = "Gear found %d" % collected.size()


func _update_hint() -> void:
	if _hud_hint == null:
		return
	var hint := "WASD move  |  hold SPACE scrub  |  E interact"
	if carried_corpse != null:
		hint = "Carry the body to the BODY CHUTE in Corpse Disposal, then press E"
	elif _nearest_slime(REACH + 24.0) != null:
		hint = "Press E to bonk the slime!"
	else:
		for t in tasks:
			if t.done or player.position.distance_to(t.position) > t.radius + REACH:
				continue
			match t.kind:
				"blood", "puddle":
					hint = "Hold SPACE to scrub"
				"trap":
					hint = "Hold E to reset the trap"
				"corpse":
					hint = "Press E to pick up %s (and loot them)" % t.who
	_hud_hint.text = hint


func toast(text: String) -> void:
	_messages.append({"text": text, "ttl": 2.5})


func _tick_messages(delta: float) -> void:
	for m in _messages:
		m.ttl -= delta
	_messages = _messages.filter(func(m): return m.ttl > 0.0)
	if _hud_toast != null:
		_hud_toast.text = "" if _messages.is_empty() else _messages[-1].text


func _show_intro() -> void:
	_overlay = Control.new()
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_layer.add_child(_overlay)
	var v := UI.modal(_overlay, 640)
	v.add_child(UI.label("Cleaning contract: %s" % DUNGEON_NAME, 28, UI.GOLD))
	v.add_child(UI.label("Another party of heroes, another mess. Clean it up before the next lot arrives.", 18, Color.WHITE, true))
	v.add_child(UI.label("PUBLIC rooms are what adventurers see: mess there costs 3x. PRIVATE rooms matter less.", 16, UI.MUTED, true))
	v.add_child(UI.label("Scrub blood and slime, bonk slimes, reset traps, and dump bodies down the chute. Grab any gear you find.", 16, UI.MUTED, true))
	for r in recognitions:
		v.add_child(UI.label(r, 16, Color(1, 0.7, 0.5), true))
	v.add_child(UI.label("WASD move | hold SPACE scrub | E interact (hold on traps)", 16, Color.WHITE, true))
	v.add_child(UI.button("Start cleaning (Space)", _start, 20))


func _start() -> void:
	if running or ended:
		return
	running = true
	if _overlay != null:
		_overlay.queue_free()
		_overlay = null


func _show_results(result: Dictionary) -> void:
	var holder := Control.new()
	holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	_layer.add_child(holder)
	var v := UI.modal(holder, 560)
	v.add_child(UI.label("Contract complete: grade %s" % result.grade, 30, UI.GOLD))
	v.add_child(UI.label("Cleanliness: %d%%" % int(result.score * 100), 20))
	v.add_child(UI.label("Mess left in public rooms: %d   private rooms: %d" % [result.public_left, result.private_left], 16, UI.MUTED))
	v.add_child(UI.label("Pay: %d coin%s" % [result.pay, ("  + %d spotless bonus" % result.bonus) if result.bonus > 0 else ""], 20, UI.GOLD))
	v.add_child(UI.label("Broken gear collected: %d" % result.collected.size(), 18))
	v.add_child(UI.button("Back to the workshop", func(): finished.emit(result), 20))
