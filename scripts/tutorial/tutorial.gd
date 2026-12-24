extends "res://scripts/dungeon/dungeon.gd"
## The opening tutorial (Notion: "Narrative and Progression").
##
## A hand-built dungeon. The player starts as a hedge knight: walks in, fights
## a skeleton, opens the treasure chest and is flattened by a boulder. A secret
## door opens, the goblin steps out, and Braggus the Gremlin King walks them
## through disposing of the body, mopping and washing the mop. Then the clock
## starts. Pay is 10 coin, plus 5 for a spotless clean within 60 seconds; after
## that the player can take as long as they like.
##
## Everything after the goblin appears reuses the normal dungeon runtime.

const DialogScript = preload("res://scripts/tutorial/dialog_box.gd")
const Sfx = preload("res://scripts/audio/sfx.gd")

const KNIGHT_SPEED := 200.0
const KNIGHT_RADIUS := 16.0
const SKELETON_HP := 3
const CHEST_HOLD := 0.8
const BOULDER_RADIUS := 46.0
const TIMER := 60.0
const BASE_PAY := 10
const SPEED_BONUS := 5
const OVERLORD := "Braggus the Gremlin King"

const LINE_INTRO := [
	"Got 'em! Alright, let's get this cleaned up before the next chump tries to steal my gold.",
	"First off, dump the corpse in the Bottomless Pit.",
]
const LINE_MOP := "Great. Now get this mopped up. You can use the water bucket in the Maintenance Room to wash your mop if it gets too dirty."
const LINE_HURRY := "Alright, wrap this up. I'm paying for speed, not perfection!"
const LINE_WIN := "Not bad. Here's a little extra for your trouble. I'll summon you next time there's a mess I need cleaned up."
const LINE_LOSE := "Good enough. Get out of here before one of the humans spots you. I'll summon you next time there's a mess I need cleaned up."

# Map (see the sketch in Notion). Rooms 1-3 are public; the Maintenance Room
# (goblin and bucket) and the Disposal Room (Bottomless Pit) are private and
# hidden behind a secret door until the knight dies.
const ROOM_ENTRANCE := Rect2(640, 1110, 640, 340)
const ROOM_GUARD := Rect2(730, 560, 400, 400)
const ROOM_TREASURE := Rect2(60, 620, 220, 280)
const ROOM_MAINT := Rect2(900, 170, 260, 310)
const ROOM_DISPOSAL := Rect2(440, 170, 260, 290)
const HALL_ENTRANCE := Rect2(890, 920, 80, 230)
const HALL_TREASURE := Rect2(240, 705, 530, 110)
const ALCOVE := Rect2(1090, 710, 120, 100)
const HALL_SECRET := Rect2(965, 440, 80, 160)
const HALL_DISPOSAL := Rect2(660, 270, 280, 90)
const WORLD := Vector2(1300, 1520)
# Halls reach 40 px into each room they join. A creature's centre has to stay
# its radius away from every edge, so overlaps under twice the knight's radius
# (32 px) leave a sliver at each doorway that nobody can stand in.

const KNIGHT_START := Vector2(930, 1380)
const SKELETON_HOME := Vector2(960, 690)
const CHEST_POS := Vector2(105, 760)
const TRAP_START := Vector2(165, 760)   # where the knight stands when the trap springs
const LANE_Y := 760.0
const KILL_X := 900.0
const BOULDER_LAND := Vector2(175, 760)
const BOULDER_STOP_X := 1160.0
const GOBLIN_START := Vector2(1005, 430)
const GOBLIN_STEP_OUT := Vector2(1005, 620)
const BUCKET_POS := Vector2(1005, 240)
const PIT_POS := Vector2(570, 315)
const PATH_POINTS := [Vector2(1005, 520), Vector2(1005, 315), Vector2(780, 315), PIT_POS]

const FLOOR_TEXT := [
	# [room, text, font size, offset of the first line from the room centre]
	[ROOM_ENTRANCE, "Use WASD to move around", 30, -20.0],
	[ROOM_GUARD, "Click LB to attack", 24, 70.0],
	[ROOM_TREASURE, "Press and hold E\nto interact\nwith objects", 20, 50.0],
	[ROOM_MAINT, "Hold LB to mop.\nPick up and put down\nthe bucket with E.", 20, 10.0],
]

var hero_name := "Sir Nobody"
var state := "knight"
var knight: Node2D
var skeleton: Node2D
var boulder: Node2D
var dialog: Control
var corpse: Node2D
var gate_open := 0.0          # portcullis to the treasure hall, 0 shut .. 1 up
var door_open := 0.0          # secret door, 0 shut .. 1 open
var revealed := false
var chest_progress := 0.0
var chest_opened := false
var success := false
var _timer := 0.0
var _shake := 0.0
var _attack_cd := 0.0
var _mopped := false
var _rinsed := false
var _boulder_v := 0.0
var _boulder_trail := 0.0
var _skip_frame := false
var _cam_target := Vector2.ZERO
var _hint_layer: CanvasLayer
var _knight_hint: Label
var _audio: AudioStreamPlayer
var _rumble: AudioStreamPlayer


func setup_tutorial(p_hero: String) -> void:
	if p_hero.strip_edges() != "":
		hero_name = p_hero.strip_edges()


func _ready() -> void:
	info = {"name": "Braggus's Bargain Bunker", "overlord": OVERLORD, "size": "small", "mob": "Gremlin"}
	rng.seed = 1234
	rooms = [
		{"id": 0, "rect": ROOM_ENTRANCE, "public": true, "kind": "entrance", "name": "Entrance Hall"},
		{"id": 1, "rect": ROOM_GUARD, "public": true, "kind": "public", "name": "Guard Room"},
		{"id": 2, "rect": ROOM_TREASURE, "public": true, "kind": "public", "name": "Treasure Room"},
	]
	corridors = [
		{"rect": HALL_ENTRANCE, "public": true},
		{"rect": HALL_TREASURE, "public": true},
		{"rect": ALCOVE, "public": true},
	]
	layout = {"rooms": rooms, "corridors": corridors, "features": [], "disposal_type": "pit", "world_size": WORLD, "bonus_time": TIMER, "pay": BASE_PAY, "size": "small"}
	bonus_time = TIMER

	player = GoblinScript.new()
	player.position = GOBLIN_START
	player.facing = Vector2.DOWN
	player.z_index = 5
	player.visible = false
	add_child(player)
	_tracks[player.get_instance_id()] = {"timer": 0.0, "dist": 0.0, "color": Color.WHITE}
	_populated = true

	knight = Knight.new()
	knight.position = KNIGHT_START
	knight.z_index = 4
	add_child(knight)
	skeleton = Skeleton.new()
	skeleton.position = SKELETON_HOME
	skeleton.z_index = 4
	add_child(skeleton)
	boulder = Boulder.new()
	boulder.position = BOULDER_LAND
	boulder.z_index = 6
	boulder.visible = false
	add_child(boulder)

	_audio = AudioStreamPlayer.new()
	add_child(_audio)
	_rumble = AudioStreamPlayer.new()
	add_child(_rumble)

	_camera = Camera2D.new()
	_camera.limit_left = -200
	_camera.limit_top = -60
	_camera.limit_right = int(WORLD.x) + 200
	_camera.limit_bottom = int(WORLD.y)
	_camera.position = knight.position
	_cam_target = knight.position
	add_child(_camera)
	_camera.make_current()
	_build_hud()
	_layer.visible = false
	_hud_leave.visible = false

	_hint_layer = CanvasLayer.new()
	add_child(_hint_layer)
	_knight_hint = UI.label("", 18, Color(1, 1, 1, 0.9))
	_knight_hint.position = Vector2(16, 690)
	_hint_layer.add_child(_knight_hint)


# --- Main loop -------------------------------------------------------------------

func _process(delta: float) -> void:
	queue_redraw()
	_tick_messages(delta)
	if _minimap != null:
		_minimap.queue_redraw()
	if _skip_frame:
		_skip_frame = false
		_update_camera(delta)
		return
	if _overlay != null and Input.is_action_just_pressed("scrub"):
		_start()
	elif state == "timed" and dialog == null and Input.is_action_just_pressed("leave"):
		ask_to_leave()
	var inp := {
		"move": Input.get_vector("move_left", "move_right", "move_up", "move_down"),
		"attack": Input.is_action_just_pressed("mop"),
		"mop_down": Input.is_action_pressed("mop") or Input.is_action_pressed("scrub"),
		"interact_pressed": Input.is_action_just_pressed("interact"),
		"interact_held": Input.is_action_pressed("interact"),
	}
	tick(delta, inp)


## One step of the tutorial. Tests drive this directly.
func tick(delta: float, inp: Dictionary) -> void:
	if _overlay != null:
		return
	_timer += delta
	_attack_cd = maxf(0.0, _attack_cd - delta)
	_shake = maxf(0.0, _shake - delta)
	gate_open = minf(1.0, gate_open + delta * 1.5) if not skeleton.alive else gate_open
	if dialog != null:
		_update_camera(delta)
		return
	match state:
		"knight":
			_knight_control(delta, inp)
		"trap":
			# Step round to the right of the chest first, so the chase always
			# starts with the boulder behind the knight.
			knight.position = knight.position.move_toward(TRAP_START, 260.0 * delta)
			knight.walking = knight.position != TRAP_START
			knight.facing = Vector2.RIGHT if knight.walking else knight.facing
			if _timer >= 0.5 and knight.position == TRAP_START:
				_begin_chase()
		"chase":
			_chase(delta)
		"linger":
			_roll_boulder(delta)
			if _timer >= 3.0:
				_open_secret_door()
		"door":
			_roll_boulder(delta)
			door_open = minf(1.0, _timer / 1.0)
			if door_open >= 1.0:
				_set_state("goblin_enter")
		"goblin_enter":
			var to := GOBLIN_STEP_OUT - player.position
			if to.length() <= 140.0 * delta:
				player.position = GOBLIN_STEP_OUT
				_layer.visible = true
				_hud_time.visible = false
				_update_hud()
				_say(LINE_INTRO, func(): _set_state("dispose"))
			else:
				player.position += to.normalized() * 140.0 * delta
				player.facing = Vector2.DOWN
		"dispose", "clean", "timed":
			_goblin_step(delta, inp)
	_update_camera(delta)
	_update_knight_hint()


func _set_state(s: String) -> void:
	state = s
	_timer = 0.0


func _say(lines: Array, then: Callable) -> void:
	dialog = DialogScript.new()
	dialog.speaker = "BRAGGUS"
	dialog.lines = lines.duplicate()
	var top := CanvasLayer.new()
	top.layer = 10
	add_child(top)
	top.add_child(dialog)
	dialog.closed.connect(func():
		dialog = null
		_skip_frame = true
		top.queue_free()
		then.call())


## Advance the open dialog by one press (tests; players press any key).
func advance_dialog() -> void:
	if dialog != null:
		dialog.advance()
		if dialog != null:
			dialog.advance()


func _update_camera(delta: float) -> void:
	match state:
		"knight", "trap", "chase":
			_cam_target = knight.position
		"linger", "door":
			_cam_target = Vector2(930, 700)
		_:
			_cam_target = player.position
	_camera.position = _camera.position.lerp(_cam_target, clampf(delta * 6.0, 0.0, 1.0))
	_camera.offset = Vector2(rng.randf_range(-7, 7), rng.randf_range(-7, 7)) * minf(1.0, _shake * 2.0) if _shake > 0.0 else Vector2.ZERO


# --- Knight ----------------------------------------------------------------------

func _knight_can_stand(p: Vector2) -> bool:
	if not is_walkable(p, KNIGHT_RADIUS):
		return false
	# The portcullis to the treasure hall stays shut until the skeleton falls.
	if gate_open < 1.0 and p.x < ROOM_GUARD.position.x + KNIGHT_RADIUS and p.y > HALL_TREASURE.position.y - 30.0 and p.y < HALL_TREASURE.end.y + 30.0:
		return false
	if skeleton.alive and skeleton.position.distance_to(p) < KNIGHT_RADIUS + 18.0:
		return false
	return true


func _knight_control(delta: float, inp: Dictionary) -> void:
	var move: Vector2 = inp.move
	if move.length() > 0.0:
		knight.facing = move.normalized()
		var motion := move.normalized() * KNIGHT_SPEED * delta
		var from := knight.position
		for m in [motion, Vector2(motion.x, 0), Vector2(0, motion.y)]:
			if _knight_can_stand(from + m):
				knight.position = from + m
				break
	knight.walking = move.length() > 0.0
	if inp.attack and _attack_cd <= 0.0:
		knight_attack()
	skeleton.think(delta, self)
	# The chest: press and hold E.
	if not chest_opened and inp.interact_held and knight.position.distance_to(CHEST_POS) < 75.0:
		chest_progress += delta / CHEST_HOLD
		if chest_progress >= 1.0:
			_open_chest()
	elif not chest_opened:
		chest_progress = maxf(0.0, chest_progress - delta * 2.0)


func knight_attack() -> void:
	_attack_cd = 0.4
	knight.swing = 0.25
	if not skeleton.alive:
		return
	var to: Vector2 = skeleton.position - knight.position
	if to.length() < 72.0 and (to.length() < 44.0 or to.normalized().dot(knight.facing) > 0.2):
		skeleton.take_hit(to.normalized())
		_play(Sfx.clang())
		if not skeleton.alive:
			_play(Sfx.clatter())
			toast("The skeleton collapses into a pile of bones.")


## The skeleton's swing landed. The knight flashes but takes no damage.
func knight_hit() -> void:
	knight.flash = 0.3


func _open_chest() -> void:
	chest_opened = true
	chest_progress = 1.0
	knight.walking = false
	_play(Sfx.click())
	_set_state("trap")


func _begin_chase() -> void:
	_set_state("chase")
	_shake = 99.0
	_rumble.stream = Sfx.rumble(5.0)
	_rumble.play()
	knight.facing = Vector2.RIGHT
	boulder.visible = true
	boulder.height = 420.0


func _chase(delta: float) -> void:
	# The knight flees east down the hall; the boulder drops in and rolls
	# after them, a little faster than they can run.
	knight.walking = true
	knight.facing = Vector2.RIGHT
	var target := Vector2(knight.position.x, LANE_Y) if absf(knight.position.y - LANE_Y) > 4.0 else Vector2(KILL_X + 40.0, LANE_Y)
	knight.position = knight.position.move_toward(target, KNIGHT_SPEED * delta)
	if boulder.height > 0.0:
		boulder.height = maxf(0.0, boulder.height - delta * 700.0)
		if boulder.height <= 0.0:
			_shake = 99.0
			# Catch the knight at the spot marked 4 on the map.
			var knight_time := (KILL_X - knight.position.x) / KNIGHT_SPEED + absf(knight.position.y - LANE_Y) / KNIGHT_SPEED
			var gap := (KILL_X - BOULDER_RADIUS - KNIGHT_RADIUS) - boulder.position.x
			_boulder_v = maxf(KNIGHT_SPEED * 1.02, gap / maxf(0.2, knight_time))
		return
	boulder.position.x += _boulder_v * delta
	boulder.spin += _boulder_v * delta / BOULDER_RADIUS
	if boulder.position.x + BOULDER_RADIUS >= knight.position.x - KNIGHT_RADIUS:
		_squash_knight()


func _squash_knight() -> void:
	_play(Sfx.splat())
	knight.visible = false
	var at := Vector2(knight.position.x, LANE_Y + 6)
	for i in 10:
		var p := at + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(35, 115)
		if is_walkable(p, 10):
			spawn_puddle("blood", p, rng.randf_range(12, 22))
	spawn_puddle("blood", at, 30)
	corpse = _spawn_corpse(at, hero_name, false)
	corpse.items = [Game.make_item("sword", hero_name), Game.make_item("helmet", hero_name), Game.make_item("cloak", hero_name)]
	_boulder_trail = 0.0
	_set_state("linger")


func _roll_boulder(delta: float) -> void:
	if boulder.position.x >= BOULDER_STOP_X:
		if _shake > 0.3:
			_shake = 0.3
			_rumble.stop()
		return
	var left := BOULDER_STOP_X - boulder.position.x
	var v := minf(_boulder_v, maxf(40.0, left * 2.5))
	var dx := minf(left, v * delta)
	boulder.position.x += dx
	boulder.spin += dx / BOULDER_RADIUS
	# Blood on the boulder smears along the floor for a while.
	_boulder_trail += dx
	if boulder.position.x < KILL_X + 200.0 and _boulder_trail >= 34.0:
		_boulder_trail = 0.0
		spawn_puddle("blood", Vector2(boulder.position.x - 10, LANE_Y + rng.randf_range(-22, 22)), rng.randf_range(10, 14))


func _open_secret_door() -> void:
	_set_state("door")
	_play(Sfx.grind())
	revealed = true
	rooms.append({"id": 3, "rect": ROOM_MAINT, "public": false, "kind": "maintenance", "name": "Maintenance Room"})
	rooms.append({"id": 4, "rect": ROOM_DISPOSAL, "public": false, "kind": "disposal", "name": "Disposal Room"})
	corridors.append({"rect": HALL_SECRET, "public": false})
	corridors.append({"rect": HALL_DISPOSAL, "public": false})
	var disp := _spawn(DisposalScript.new(), PIT_POS)
	disp.kind = "pit"
	disp.room_rect = ROOM_DISPOSAL
	_spawn(BucketScript.new(), BUCKET_POS)
	player.visible = true


# --- Goblin ----------------------------------------------------------------------

func _goblin_step(delta: float, inp: Dictionary) -> void:
	if state != "timed":
		elapsed = 0.0
	var filth_before := mop_filth
	step(delta, inp.move, inp.mop_down, inp.attack, inp.interact_pressed, inp.interact_held)
	if mop_filth > filth_before:
		_mopped = true
	elif mop_filth < filth_before:
		_rinsed = true
	if ended:
		return
	match state:
		"dispose":
			if corpse != null and corpse.disposed:
				_say([LINE_MOP], func(): _set_state("clean"))
		"clean":
			if _mopped and _rinsed and mop_filth <= 0.0:
				_say([LINE_HURRY], _start_timer)


func _start_timer() -> void:
	_set_state("timed")
	elapsed = 0.0
	_hud_time.visible = true
	_hud_leave.visible = true


## Braggus pays a flat fee and a flat bonus.
func pay_so_far() -> int:
	return BASE_PAY


func speed_bonus() -> int:
	return SPEED_BONUS if elapsed < bonus_time else 0


func _time_text() -> String:
	if speed_bonus() > 0:
		return "Speed bonus %d: %d seconds left" % [SPEED_BONUS, ceili(bonus_time - elapsed)]
	return super._time_text()


func finish() -> void:
	if ended:
		return
	ended = true
	running = false
	success = is_spotless() and speed_bonus() > 0
	_say([LINE_WIN if success else LINE_LOSE], _show_tutorial_results)


func _show_tutorial_results() -> void:
	_set_state("results")
	var score := cleanliness()
	var bonus := speed_bonus() if success else 0
	var net := BASE_PAY + bonus
	for it in collected:
		Game.add_item(it)
	Game.add_coin(net, "cleaning")
	var holder := Control.new()
	holder.size = Vector2(1280, 720)
	_layer.add_child(holder)
	var v := UI.modal(holder, 560)
	v.add_child(UI.label("Contract complete: grade %s" % grade_for(score), 30, UI.GOLD))
	v.add_child(UI.label("Cleanliness: %d%%   Time: %s" % [int(score * 100), clock_text(elapsed)], 20))
	var lo := leftovers()
	v.add_child(UI.label("Jobs left in public rooms: %d   private rooms: %d" % [lo.public, lo.private], 16, UI.MUTED))
	v.add_child(UI.label("Pay %d%s = %d coin" % [BASE_PAY, ("  + %d speed bonus" % bonus) if bonus > 0 else "", net], 18, UI.GOLD, true))
	v.add_child(UI.label("Broken gear collected: %d" % collected.size(), 18))
	v.add_child(UI.button("Head to the World Map", func(): finished.emit({"net": net, "success": success}), 20))


# --- Overrides of the normal dungeon -------------------------------------------------

func _hint_text() -> String:
	if state == "dispose" and carry == null and corpse != null and not corpse.carried and not corpse.in_reach(player.position):
		return "Pick up the body (E) and dump it in the Bottomless Pit."
	return super._hint_text()


func _update_knight_hint() -> void:
	if _knight_hint == null:
		return
	_knight_hint.visible = state in ["knight", "trap"]
	if state == "knight" and not chest_opened and knight.position.distance_to(CHEST_POS) < 75.0:
		_knight_hint.text = "Hold E: open the chest"
	else:
		_knight_hint.text = ""


func _play(stream: AudioStream) -> void:
	var p := AudioStreamPlayer.new()
	p.stream = stream
	add_child(p)
	p.play()
	p.finished.connect(p.queue_free)


# --- Drawing ---------------------------------------------------------------------

func _draw() -> void:
	super._draw()
	var font := ThemeDB.fallback_font
	# Entrance doorway at the bottom of the Entrance Hall.
	draw_rect(Rect2(910, ROOM_ENTRANCE.end.y - 4, 100, 14), Color(0.02, 0.02, 0.03))
	draw_arc(Vector2(960, ROOM_ENTRANCE.end.y + 4), 50, PI, TAU, 16, Color(0.35, 0.3, 0.3), 4)
	# Floor instructions.
	for ft in FLOOR_TEXT:
		var r: Rect2 = ft[0]
		if r == ROOM_MAINT and not revealed:
			continue
		var y: float = r.get_center().y + ft[3]
		for line in String(ft[1]).split("\n"):
			draw_string(font, Vector2(r.position.x, y), line, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, ft[2], Color(1, 0.95, 0.8, 0.32))
			y += ft[2] + 6
	_draw_chest()
	_draw_gate()
	_draw_secret_door()
	# Pulsing circle on the body, then a dotted line to the pit.
	if state in ["dispose"] and corpse != null and is_instance_valid(corpse) and not corpse.disposed:
		if not corpse.carried:
			var pulse := 0.5 + 0.5 * sin(_timer * 5.0)
			draw_arc(corpse.position, 44 + pulse * 10, 0, TAU, 40, Color(1, 0.9, 0.3, 0.5 + pulse * 0.5), 4)
		else:
			_draw_path_to_pit()


func _draw_chest() -> void:
	var c := CHEST_POS
	draw_rect(Rect2(c + Vector2(-22, -30), Vector2(44, 60)), Color(0.85, 0.65, 0.1))
	draw_rect(Rect2(c + Vector2(-22, -30), Vector2(44, 60)), Color(0.45, 0.3, 0.05), false, 3)
	if chest_opened:
		draw_rect(Rect2(c + Vector2(-16, -24), Vector2(32, 48)), Color(0.15, 0.1, 0.05))
		draw_rect(Rect2(c + Vector2(22, -30), Vector2(12, 60)), Color(0.95, 0.75, 0.2))
	else:
		draw_line(c + Vector2(-22, 0), c + Vector2(22, 0), Color(0.45, 0.3, 0.05), 3)
		draw_circle(c + Vector2(18, 0), 4, Color(0.3, 0.3, 0.3))
	if not chest_opened and chest_progress > 0.0:
		draw_arc(c, 42, -PI / 2, -PI / 2 + TAU * chest_progress, 24, Color.WHITE, 3)


func _draw_gate() -> void:
	if gate_open >= 1.0:
		return
	var x := ROOM_GUARD.position.x - 4
	var top := HALL_TREASURE.position.y
	var h := HALL_TREASURE.size.y * (1.0 - gate_open)
	for k in 5:
		draw_line(Vector2(x - 20 + k * 10, top), Vector2(x - 20 + k * 10, top + h), Color(0.45, 0.42, 0.4), 4)
	draw_line(Vector2(x - 24, top + h * 0.5), Vector2(x + 24, top + h * 0.5), Color(0.45, 0.42, 0.4), 4)


func _draw_secret_door() -> void:
	# Before it opens the door is part of the wall, with a faint crack.
	var r := Rect2(HALL_SECRET.position.x, ROOM_GUARD.position.y - 10, HALL_SECRET.size.x, 14)
	if not revealed:
		draw_rect(r, Color(0.2, 0.18, 0.22))
		draw_line(r.position + Vector2(10, 4), r.position + Vector2(r.size.x - 12, 10), Color(0.13, 0.12, 0.14), 1.5)
		return
	if door_open < 1.0:
		var w := r.size.x * (1.0 - door_open)
		draw_rect(Rect2(r.position, Vector2(w, r.size.y)), Color(0.35, 0.33, 0.36))


func _draw_path_to_pit() -> void:
	var p: Vector2 = player.position
	var pts: Array = [p]
	var start := 0
	if p.y < ROOM_MAINT.end.y:
		start = 1
		if p.x < ROOM_MAINT.position.x + 20:
			start = 3
		elif absf(p.y - 315.0) < 50.0 and p.x < 1005.0:
			start = 2
	for i in range(start, PATH_POINTS.size()):
		pts.append(PATH_POINTS[i])
	var dash := 14.0
	var gap := 12.0
	var phase := fmod(_timer * 40.0, dash + gap)
	for i in pts.size() - 1:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var len := a.distance_to(b)
		var dir := (b - a) / maxf(0.001, len)
		var s := -phase
		while s < len:
			var s0 := maxf(0.0, s)
			var s1 := minf(len, s + dash)
			if s1 > s0:
				draw_line(a + dir * s0, a + dir * s1, Color(0.35, 0.6, 1.0, 0.9), 5)
			s += dash + gap


# --- Actors ----------------------------------------------------------------------

class Knight extends Node2D:
	var facing := Vector2.UP
	var walking := false
	var flash := 0.0
	var swing := 0.0
	var _t := 0.0

	func _process(delta: float) -> void:
		_t += delta
		flash = maxf(0.0, flash - delta)
		swing = maxf(0.0, swing - delta)
		queue_redraw()

	func _draw() -> void:
		var step := sin(_t * 14.0) * 4.0 if walking else 0.0
		var steel := Color(0.62, 0.65, 0.72)
		var dark := Color(0.3, 0.32, 0.38)
		if flash > 0.0 and int(flash * 20.0) % 2 == 0:
			steel = Color.WHITE
			dark = Color(0.9, 0.9, 0.9)
		# Legs
		draw_rect(Rect2(-9, 10 + step, 7, 10), dark)
		draw_rect(Rect2(2, 10 - step, 7, 10), dark)
		# Body, pauldrons, belt
		draw_circle(Vector2(0, 4), 16, steel)
		draw_circle(Vector2(-14, -2), 7, dark)
		draw_circle(Vector2(14, -2), 7, dark)
		draw_rect(Rect2(-14, 8, 28, 4), Color(0.4, 0.25, 0.12))
		# Shield on the left arm
		draw_colored_polygon(PackedVector2Array([Vector2(-26, -4), Vector2(-14, -4), Vector2(-14, 12), Vector2(-20, 18), Vector2(-26, 12)]), Color(0.55, 0.1, 0.12))
		draw_line(Vector2(-20, -2), Vector2(-20, 14), Color(0.95, 0.85, 0.3), 2)
		# Helmet with visor slit and plume
		draw_circle(Vector2(0, -14), 11, steel)
		draw_rect(Rect2(-7, -16, 14, 3), Color(0.05, 0.05, 0.08))
		draw_colored_polygon(PackedVector2Array([Vector2(-2, -24), Vector2(10, -34), Vector2(4, -22)]), Color(0.85, 0.15, 0.15))
		# Sword
		var dir := facing.normalized() if facing.length() > 0.0 else Vector2.UP
		if swing > 0.0:
			dir = dir.rotated(lerpf(-1.2, 1.2, 1.0 - swing / 0.25))
		var hand := Vector2(16, 4)
		draw_line(hand, hand + dir * 34.0, Color(0.85, 0.88, 0.95), 4)
		draw_line(hand + dir.orthogonal() * 7.0, hand - dir.orthogonal() * 7.0, Color(0.6, 0.45, 0.15), 3)
		if swing > 0.0:
			draw_arc(Vector2.ZERO, 40, facing.angle() - 1.2, facing.angle() + 1.2, 16, Color(1, 1, 1, swing * 3.0), 3)


class Skeleton extends Node2D:
	var hp := 3
	var alive := true
	var flash := 0.0
	var windup := 0.0
	var cooldown := 1.0
	var facing := Vector2.DOWN
	var _t := 0.0
	var _bones: Array = []

	func _process(delta: float) -> void:
		_t += delta
		flash = maxf(0.0, flash - delta)
		queue_redraw()

	func think(delta: float, tut) -> void:
		if not alive:
			return
		var to: Vector2 = tut.knight.position - position
		if to.length() > 0.0:
			facing = to.normalized()
		cooldown = maxf(0.0, cooldown - delta)
		if windup > 0.0:
			windup -= delta
			if windup <= 0.0:
				cooldown = 1.4
				if to.length() < 85.0:
					tut.knight_hit()
		elif cooldown <= 0.0 and to.length() < 75.0:
			windup = 0.45

	func take_hit(dir: Vector2) -> void:
		hp -= 1
		flash = 0.15
		windup = 0.0
		cooldown = maxf(cooldown, 0.5)
		position += dir * 8.0
		if hp <= 0:
			alive = false
			var r := RandomNumberGenerator.new()
			r.seed = 99
			for i in 9:
				_bones.append([Vector2(r.randf_range(-24, 24), r.randf_range(-14, 14)), r.randf() * PI])

	func _draw() -> void:
		var bone := Color(0.92, 0.9, 0.82)
		if not alive:
			for b in _bones:
				var p: Vector2 = b[0]
				var d := Vector2.from_angle(b[1]) * 9.0
				draw_line(p - d, p + d, bone, 4)
				draw_circle(p - d, 3, bone)
				draw_circle(p + d, 3, bone)
			draw_circle(Vector2(6, 2), 9, bone)
			draw_circle(Vector2(3, 0), 2.5, Color.BLACK)
			draw_circle(Vector2(9, 0), 2.5, Color.BLACK)
			return
		if flash > 0.0:
			bone = Color.WHITE
		var sway := sin(_t * 3.0) * 1.5
		# Ribs and spine
		draw_line(Vector2(0, -4), Vector2(0, 18), bone, 3)
		for i in 3:
			draw_line(Vector2(-9, 0 + i * 5), Vector2(9, 0 + i * 5), bone, 2)
		draw_line(Vector2(-4, 18), Vector2(-7, 30), bone, 3)
		draw_line(Vector2(4, 18), Vector2(7, 30), bone, 3)
		# Skull
		draw_circle(Vector2(0, -14 + sway), 11, bone)
		draw_circle(Vector2(-4, -15 + sway), 3, Color.BLACK)
		draw_circle(Vector2(4, -15 + sway), 3, Color.BLACK)
		draw_line(Vector2(-4, -7 + sway), Vector2(4, -7 + sway), Color.BLACK, 1.5)
		# Rusty sword, raised while winding up
		var dir := facing.rotated(-1.4 if windup > 0.0 else 0.3)
		var hand := Vector2(12, 4)
		draw_line(hand, hand + dir * 30.0, Color(0.6, 0.4, 0.3), 4)
		if windup > 0.0:
			draw_string(ThemeDB.fallback_font, Vector2(-6, -32), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1, 0.4, 0.3))


class Boulder extends Node2D:
	var height := 0.0
	var spin := 0.0

	func _process(_delta: float) -> void:
		queue_redraw()

	func _draw() -> void:
		var r := 46.0
		var shadow := clampf(1.0 - height / 420.0, 0.2, 1.0)
		draw_set_transform(Vector2(0, 30), 0, Vector2(1, 0.35))
		draw_circle(Vector2.ZERO, r * shadow, Color(0, 0, 0, 0.45))
		draw_set_transform(Vector2(0, -height), 0, Vector2.ONE)
		draw_circle(Vector2.ZERO, r, Color(0.45, 0.4, 0.36))
		draw_circle(Vector2(-10, -12), r * 0.7, Color(0.52, 0.47, 0.42))
		for i in 4:
			var a := spin + TAU * i / 4.0
			draw_line(Vector2.from_angle(a) * 8.0, Vector2.from_angle(a + 0.3) * (r - 6), Color(0.3, 0.27, 0.24), 3)
		draw_arc(Vector2.ZERO, r, 0, TAU, 40, Color(0.25, 0.22, 0.2), 3)
		draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
