extends "res://scripts/dungeon/features/feature.gd"
## Flamethrowers (Trap). Two curtains of fire flick on and off between the
## lever and the rest of the room. Pull the lever (E) to shut them off;
## stepping on the pressure plate starts them up again.
## `position` is the lever.

const PERIOD := 2.6
const ON_TIME := 1.2
const HALF_WIDTH := 13.0
## Distance of each curtain from the lever's wall.
const CURTAINS := [80.0, 150.0]
const PLATE := 16.0
const HIT_COOLDOWN := 1.8

var burning := true
var side := 1.0            # +1: the lever is on the west wall, -1: the east wall
var room_rect := Rect2()
var plate := Vector2.ZERO  # in dungeon coordinates
var clock := 0.0
var _hits := {}            # creature instance id -> seconds until it can be hit again


func setup(rect: Rect2, west: bool, rng: RandomNumberGenerator) -> void:
	room_rect = rect
	side = 1.0 if west else -1.0
	position = Vector2(_from_wall(26.0), rect.get_center().y + rng.randf_range(-20, 20))
	plate = Vector2(_from_wall(198.0), rect.get_center().y + (62.0 if rng.randf() < 0.5 else -62.0))
	clock = rng.randf() * PERIOD


func _from_wall(dist: float) -> float:
	return room_rect.position.x + dist if side > 0.0 else room_rect.end.x - dist


func curtain_rect(i: int) -> Rect2:
	return Rect2(_from_wall(CURTAINS[i]) - HALF_WIDTH, room_rect.position.y, HALF_WIDTH * 2.0, room_rect.size.y)


func is_lit(i: int) -> bool:
	return burning and fmod(clock + i * PERIOD / 2.0, PERIOD) < ON_TIME


func counts() -> bool:
	return true


func remaining() -> float:
	return 1.0 if burning else 0.0


func can_interact() -> bool:
	return burning and d.carry == null


func interact() -> void:
	burning = false
	d.toast("Clunk. Flames off. Mind the pressure plate.")


func hint() -> String:
	return "E: pull the lever to shut off the flamethrowers" if burning else ""


func on_creature_moved(_creature, from: Vector2, to: Vector2) -> void:
	if not burning and from.distance_to(plate) > PLATE and to.distance_to(plate) <= PLATE:
		burning = true
		clock = 0.0
		d.toast("Click. FWOOSH! The flamethrowers are back on.")


func tick(delta: float) -> void:
	clock += delta
	for id in _hits.keys():
		_hits[id] -= delta
		if _hits[id] <= 0.0:
			_hits.erase(id)
	for i in CURTAINS.size():
		if not is_lit(i):
			continue
		var r := curtain_rect(i)
		for c in [d.player] + d.monsters:
			if r.has_point(c.position) and not _hits.has(c.get_instance_id()):
				_hits[c.get_instance_id()] = HIT_COOLDOWN
				d.hit_creature(c, "fire", 0.9)
				# Shoved back out, away from the lever.
				d.move_creature(c, Vector2(side * 34.0, 0), 12.0)


func _draw() -> void:
	# Pressure plate
	var pp := plate - position
	draw_circle(pp, PLATE, Color(0.45, 0.3, 0.25))
	draw_circle(pp, PLATE - 4, Color(0.6, 0.38, 0.28))
	# Lever
	draw_rect(Rect2(-9, -4, 18, 14), Color(0.3, 0.3, 0.35))
	var knob := Vector2(9, -18) if burning else Vector2(-9, -18)
	draw_line(Vector2(0, 0), knob, Color(0.7, 0.7, 0.75), 4)
	draw_circle(knob, 5, Color(0.95, 0.3, 0.2) if burning else Color(0.4, 0.8, 0.4))
	# Nozzles and flames
	for i in CURTAINS.size():
		var r := curtain_rect(i)
		var x := r.get_center().x - position.x
		var top := r.position.y - position.y
		draw_rect(Rect2(x - HALF_WIDTH, top, HALF_WIDTH * 2.0, 10), Color(0.25, 0.25, 0.28))
		draw_rect(Rect2(x - HALF_WIDTH, top, HALF_WIDTH * 2.0, r.size.y), Color(0, 0, 0, 0.12))
		if is_lit(i):
			var y := top + 14.0
			var k := 0
			while y < top + r.size.y - 6.0:
				var w := 11.0 + sin(_t * 22.0 + k * 1.7) * 3.0
				draw_circle(Vector2(x + sin(_t * 15.0 + k) * 3.0, y), w, Color(1, 0.45, 0.1, 0.75))
				draw_circle(Vector2(x, y), w * 0.5, Color(1, 0.9, 0.4, 0.9))
				y += 13.0
				k += 1
		elif burning:
			draw_circle(Vector2(x, top + 14), 4 + sin(_t * 20.0), Color(1, 0.6, 0.2))
