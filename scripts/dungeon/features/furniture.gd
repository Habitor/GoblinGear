extends "res://scripts/dungeon/features/feature.gd"
## Knocked-over furniture. Hold E to set it upright, then push it (walk into
## it) back onto its outline. Holding E next to an upright piece drags it
## along, so it can be pulled out of a corner. Stays in its own room.

const KINDS := ["Table", "Chair", "Bookshelf", "Candelabra"]
const RADIUS := 17.0
const SNAP := 13.0
const LIFT_TIME := 0.8

var kind := "Table"
var home := Rect2()
var target := Vector2.ZERO  # where it belongs, in dungeon coordinates
var upright := false
var placed := false
var progress := 0.0


func _init() -> void:
	reach = 48.0  # wide enough to keep hold of a piece while backing away


func counts() -> bool:
	return true


func remaining() -> float:
	if placed:
		return 0.0
	return 0.5 if upright else 1.0


func can_hold() -> bool:
	return not placed and d.carry == null


func hold(delta: float) -> void:
	if upright:
		# Drag: follow the goblin when it backs away.
		if d.last_motion.dot(position - d.player.position) < 0.0:
			shift(d.last_motion)
		return
	progress += delta / LIFT_TIME
	if progress >= 1.0:
		progress = 0.0
		upright = true
		d.toast("Upsy-daisy. Now push the %s back onto its outline." % kind.to_lower())
		_try_snap()


func hint() -> String:
	if placed:
		return ""
	if upright:
		return "Walk into the %s to push it onto its outline. Hold E to pull it." % kind.to_lower()
	return "Hold E: set the %s upright" % kind.to_lower()


## Slide by `motion`, staying inside the room. Returns false if it's wedged.
func shift(motion: Vector2) -> bool:
	var to := position + motion
	if not home.grow(-RADIUS).has_point(to):
		return false
	position = to
	d.object_moved(position, RADIUS)
	_try_snap()
	return true


func _try_snap() -> void:
	if upright and not placed and position.distance_to(target) <= SNAP:
		position = target
		placed = true
		d.toast("The %s is back where it belongs." % kind.to_lower())


func tick(delta: float) -> void:
	if progress > 0.0 and not d.is_holding_on(self):
		progress = maxf(0.0, progress - delta)


func _draw() -> void:
	if not placed:
		var at := target - position
		var line := Color(0.5, 0.9, 1.0, 0.55 + 0.2 * sin(_t * 3.0))
		draw_rect(Rect2(at - Vector2(18, 18), Vector2(36, 36)), Color(0.5, 0.9, 1.0, 0.08))
		draw_rect(Rect2(at - Vector2(18, 18), Vector2(36, 36)), line, false, 2)
		draw_string(ThemeDB.fallback_font, at + Vector2(-40, 32), kind, HORIZONTAL_ALIGNMENT_CENTER, 80, 11, line)
	if not upright:
		draw_set_transform(Vector2.ZERO, PI * 0.55, Vector2.ONE)
	var wood := Color(0.5, 0.33, 0.18)
	match kind:
		"Table":
			draw_rect(Rect2(-17, -12, 34, 16), wood)
			draw_rect(Rect2(-15, 4, 5, 12), wood.darkened(0.3))
			draw_rect(Rect2(10, 4, 5, 12), wood.darkened(0.3))
		"Chair":
			draw_rect(Rect2(-10, -17, 5, 32), wood.darkened(0.2))
			draw_rect(Rect2(-10, -2, 20, 7), wood)
			draw_rect(Rect2(6, 4, 4, 11), wood.darkened(0.2))
		"Bookshelf":
			draw_rect(Rect2(-14, -17, 28, 34), wood.darkened(0.3))
			for row in 3:
				for i in 5:
					draw_rect(Rect2(-12 + i * 5, -15 + row * 11, 4, 8), [Color(0.7, 0.25, 0.25), Color(0.3, 0.5, 0.7), Color(0.8, 0.7, 0.3)][(i + row) % 3])
		"Candelabra":
			var brass := Color(0.8, 0.65, 0.3)
			draw_line(Vector2(0, 16), Vector2(0, -8), brass, 4)
			draw_line(Vector2(-9, 16), Vector2(9, 16), brass, 4)
			draw_arc(Vector2(0, -8), 11, 0, PI, 12, brass, 3)
			for x in [-11, 0, 11]:
				draw_rect(Rect2(x - 2, -16, 4, 8), Color(0.95, 0.93, 0.85))
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	progress_arc(progress)
