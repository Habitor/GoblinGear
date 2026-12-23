extends "res://scripts/dungeon/features/feature.gd"
## Dungeon denizens (Monster tag).
##   slime:  wanders its room leaving slippery slime. Three bonks to pop.
##   mob:    the Overlord's minion. Bribe it (E) to go wait in the Barracks.
##   rat:    runs all over the dungeon and flees from the goblin. Herd it into
##           a rat cage (see rat_cage.gd).
##   undead: raised by the Reanimator. Wanders the whole dungeon. Bonking
##           only dazes it.
## All of them track footprints through puddles and set off traps.

## Distance a slime travels between slime drops.
const TRAIL_SPACING := 110.0
const RAT_FLEE_RANGE := 95.0
const RAT_FLEE_SPEED := 165.0
## A fleeing rat this close to an open cage veers towards it.
const RAT_CAGE_PULL_RANGE := 65.0

var kind := "slime"
var label := ""
var hp := 3
var speed := 45.0
var radius := 15.0
var dir := Vector2.RIGHT
var home := Rect2()       # room it wanders; empty = whole dungeon
var turn_timer := 0.0
var trail_dist := 0.0
var sleep := 0.0
var flash := 0.0
var bribed := false
var cage = null           # the cage this rat is caught in
var dart_timer := 0.0     # a cornered rat is making a break for it
var color := Color(0.4, 0.9, 0.5)


func setup(p_kind: String, room_rect: Rect2, p_label: String = "") -> void:
	kind = p_kind
	tag = "monster"
	label = p_label
	home = room_rect
	match kind:
		"slime":
			feature_id = "slimes"
			hp = 3
			speed = 45.0
		"mob":
			feature_id = "mobs"
			speed = 55.0
			color = Color(0.6, 0.45, 0.75)
		"rat":
			feature_id = "rats"
			speed = 80.0
			radius = 9.0
			home = Rect2()
			color = Color(0.5, 0.45, 0.45)
		"undead":
			feature_id = "reanimator"
			speed = 50.0
			home = Rect2()
			color = Color(0.75, 0.8, 0.7)


func counts() -> bool:
	match kind:
		"slime":
			return hp > 0
		"mob":
			return not bribed
		"rat":
			return true
	return false


func mess_weight() -> float:
	return 2.0 if kind == "slime" else 1.0


func remaining() -> float:
	return 1.0 if counts() else 0.0


func anchor() -> Vector2:
	return cage.anchor() if cage != null else position


func in_reach(p: Vector2) -> bool:
	return cage == null and super.in_reach(p)


func can_interact() -> bool:
	return kind == "mob" and not bribed and d.carry == null


func interact() -> void:
	d.bribe(self)


func hint() -> String:
	match kind:
		"slime":
			return "Click: bonk the slime (%d more)" % hp
		"mob":
			return "" if bribed else "E: bribe the %s to wait in the Barracks (%d coin)" % [label, d.BRIBE_COST]
		"rat":
			return "A rat! Set down a cage from the Maintenance Room and chase it in."
		"undead":
			return "An undead adventurer. It's not your problem. Mostly."
	return ""


func bonk() -> void:
	flash = 0.15
	dir = (position - d.player.position).normalized()
	d.move_creature(self, dir * 24.0, radius)
	match kind:
		"slime":
			hp -= 1
			if hp <= 0:
				d.spawn_puddle("slime", position, 22.0)
				d.toast("Splat! (Now mop that up.)")
				d.remove_feature(self)
		"rat":
			d.toast("SQUEAK! It wants a cage, not a mop.")
		"undead":
			sleep = 2.0
		"mob":
			d.toast("The %s glares at you. Try a bribe instead." % label)


func tick(delta: float) -> void:
	if cage != null:
		return
	flash = maxf(0.0, flash - delta)
	if sleep > 0.0:
		sleep -= delta
		return
	if kind == "rat" and _flee(delta):
		return
	turn_timer -= delta
	if turn_timer <= 0.0:
		turn_timer = d.rng.randf_range(1.0, 2.6)
		dir = Vector2.from_angle(d.rng.randf() * TAU)
	var motion := dir * speed * delta
	var before := position
	if not d.move_creature(self, motion, radius):
		dir = -dir.rotated(d.rng.randf_range(-0.7, 0.7))
	if kind == "slime":
		trail_dist += before.distance_to(position)
		if trail_dist > TRAIL_SPACING:
			trail_dist = 0.0
			var r: float = d.rng.randf_range(11, 15)
			# Never stack slime on an existing puddle.
			if not d.overlaps_puddle(position, r):
				d.spawn_puddle("slime", position, r)


## Rats run from the goblin. Returns true if it's fleeing this frame.
func _flee(delta: float) -> bool:
	dart_timer = maxf(0.0, dart_timer - delta)
	var away: Vector2 = position - d.player.position
	if away.length() > RAT_FLEE_RANGE:
		return false
	if dart_timer <= 0.0:
		dir = away.normalized()
		for f in d.features:
			if f.get_script() == d.CageScript and f.is_open() and f.position.distance_to(position) < RAT_CAGE_PULL_RANGE:
				dir = (dir + (f.position - position).normalized() * 0.7).normalized()
				break
	var before := position
	d.move_creature(self, dir * RAT_FLEE_SPEED * delta, radius)
	if dart_timer <= 0.0 and before.distance_to(position) < RAT_FLEE_SPEED * delta * 0.25:
		# Cornered: make a break for it along the wall.
		dart_timer = 0.45
		dir = away.normalized().rotated(1.9 if d.rng.randf() < 0.5 else -1.9)
	return true


func _draw() -> void:
	var col := Color.WHITE if flash > 0.0 else color
	if sleep > 0.0:
		draw_string(ThemeDB.fallback_font, Vector2(8, -18), "z z", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.8, 0.85, 1))
	match kind:
		"slime":
			var squish := 1.0 + sin(_t * 6.0) * 0.12
			var pts := PackedVector2Array()
			for i in 18:
				var a := TAU * i / 18.0
				pts.append(Vector2(cos(a) * radius * squish, sin(a) * radius / squish * 0.8 + 2))
			col.a = 0.85
			draw_colored_polygon(pts, col)
			draw_circle(Vector2(-5, -2), 3, Color.BLACK)
			draw_circle(Vector2(5, -2), 3, Color.BLACK)
		"mob":
			draw_circle(Vector2(0, 4), 11, col.darkened(0.3))
			draw_circle(Vector2(0, -7), 9, col)
			draw_colored_polygon(PackedVector2Array([Vector2(-8, -12), Vector2(-14, -22), Vector2(-3, -14)]), col)
			draw_colored_polygon(PackedVector2Array([Vector2(8, -12), Vector2(14, -22), Vector2(3, -14)]), col)
			draw_circle(Vector2(-3, -8), 2, Color(1, 0.9, 0.2))
			draw_circle(Vector2(3, -8), 2, Color(1, 0.9, 0.2))
		"rat":
			var f := dir.normalized()
			draw_line(-f * 8.0, -f * 20.0 + f.orthogonal() * sin(_t * 12.0) * 4.0, Color(0.85, 0.6, 0.6), 2)
			draw_circle(-f * 3.0, 8, col)
			draw_circle(f * 6.0, 6, col.lightened(0.1))
			draw_circle(f * 4.0 + f.orthogonal() * 5.0, 3, Color(0.85, 0.6, 0.6))
			draw_circle(f * 4.0 - f.orthogonal() * 5.0, 3, Color(0.85, 0.6, 0.6))
			draw_circle(f * 12.0, 1.5, Color.BLACK)
		"undead":
			draw_rect(Rect2(-9, -4, 18, 20), col.darkened(0.35))
			draw_circle(Vector2(0, -10), 9, col)
			draw_circle(Vector2(-3, -11), 2.5, Color(0.2, 0.9, 0.4))
			draw_circle(Vector2(3, -11), 2.5, Color(0.2, 0.9, 0.4))
			draw_line(Vector2(-9, 2), Vector2(-18, -2 + sin(_t * 4) * 3), col, 3)
			draw_line(Vector2(9, 2), Vector2(18, -2 + cos(_t * 4) * 3), col, 3)
