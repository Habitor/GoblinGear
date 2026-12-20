extends "res://scripts/dungeon/features/feature.gd"
## Sleep Darts (Trap). A launcher on the wall fires at whoever steps on the
## pressure plate. Hold E at the launcher with darts to reload it.

var armed := false
var launcher := Vector2(0, -80)  # relative to the plate (position)
var progress := 0.0
var shot := 0.0
var shot_to := Vector2.ZERO

const PLATE := 18.0


func counts() -> bool:
	return true


func remaining() -> float:
	return 0.0 if armed else 1.0


func anchor() -> Vector2:
	return position + launcher


func can_hold() -> bool:
	return not armed and d.carry == null and d.tool.get("type", "") == "darts"


func hold(delta: float) -> void:
	progress += delta / 1.2
	if progress >= 1.0:
		progress = 0.0
		armed = true
		d.use_tool_charge()
		d.toast("Darts loaded. Avoid the plate.")


func hint() -> String:
	if armed:
		return ""
	if d.tool.get("type", "") != "darts":
		return "Empty dart launcher. Get darts from the Trap Room."
	return "Hold E: reload the dart launcher"


func on_creature_moved(creature, from: Vector2, to: Vector2) -> void:
	if not armed:
		return
	if from.distance_to(position) > PLATE and to.distance_to(position) <= PLATE:
		armed = false
		shot = 0.3
		shot_to = to - position
		d.hit_creature(creature, "dart", 2.5)


func tick(delta: float) -> void:
	shot = maxf(0.0, shot - delta)
	if progress > 0.0 and not d.is_holding_on(self):
		progress = maxf(0.0, progress - delta)


func _draw() -> void:
	draw_circle(Vector2.ZERO, PLATE, Color(0.4, 0.38, 0.35))
	draw_circle(Vector2.ZERO, PLATE - 4, Color(0.5, 0.47, 0.42))
	draw_rect(Rect2(launcher - Vector2(14, 8), Vector2(28, 16)), Color(0.3, 0.3, 0.35))
	for i in 3:
		var hole := launcher + Vector2(-8 + i * 8, 4)
		draw_circle(hole, 2.5, Color(0.5, 0.7, 1.0) if armed else Color(0.05, 0.05, 0.05))
	if shot > 0.0:
		draw_line(launcher, shot_to, Color(0.6, 0.8, 1.0), 2)
	progress_arc(progress, launcher, 22)
