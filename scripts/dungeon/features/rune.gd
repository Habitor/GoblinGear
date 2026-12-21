extends "res://scripts/dungeon/features/feature.gd"
## Rune (Trap). Hold E with ritual chalk to redraw it. Stepping onto a drawn
## rune sets off a magical explosion and smudges it again.

const RADIUS := 28.0

var armed := false
var progress := 0.0
var flash := 0.0


func counts() -> bool:
	return true


func remaining() -> float:
	return 0.0 if armed else 1.0


func can_hold() -> bool:
	return not armed and d.carry == null and d.tool.get("type", "") == "chalk"


func hold(delta: float) -> void:
	progress += delta / 1.5
	if progress >= 1.0:
		progress = 0.0
		armed = true
		d.use_tool_charge()
		d.toast("Rune redrawn. Step lightly.")


func hint() -> String:
	if armed:
		return "A live rune. Don't step on it."
	if d.tool.get("type", "") != "chalk":
		return "Smudged rune. Get ritual chalk from the Trap Room."
	return "Hold E: redraw the rune"


func on_creature_moved(creature, from: Vector2, to: Vector2) -> void:
	if not armed:
		return
	if from.distance_to(position) > RADIUS * 0.8 and to.distance_to(position) <= RADIUS * 0.8:
		armed = false
		flash = 0.5
		d.hit_creature(creature, "explosion", 1.4, position)
		d.spawn_puddle("scorch", position + Vector2(randf_range(-8, 8), randf_range(-8, 8)), 20.0)


func tick(delta: float) -> void:
	flash = maxf(0.0, flash - delta)
	if progress > 0.0 and not d.is_holding_on(self):
		progress = maxf(0.0, progress - delta)


func _draw() -> void:
	var col := Color(0.75, 0.4, 1.0, 0.9) if armed else Color(0.5, 0.45, 0.55, 0.5)
	draw_arc(Vector2.ZERO, RADIUS, 0, TAU, 32, col, 2.5)
	var pts := PackedVector2Array()
	for i in 6:
		pts.append(Vector2.from_angle(TAU * i / 5.0 * 2.0 - PI / 2) * RADIUS * 0.8)
	if armed:
		draw_polyline(pts, col, 2.0)
	else:
		draw_line(pts[0], pts[1], col, 2.0)
		draw_line(pts[3], pts[4], col, 2.0)
	if flash > 0.0:
		draw_circle(Vector2.ZERO, RADIUS * (1.6 - flash), Color(1, 0.6, 0.2, flash * 1.6))
	progress_arc(progress, Vector2.ZERO, RADIUS + 6)
