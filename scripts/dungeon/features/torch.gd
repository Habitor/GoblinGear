extends "res://scripts/dungeon/features/feature.gd"
## A wall torch. Relight it (E) while holding the lit torch from the
## Maintenance Room.

var lit := false


func counts() -> bool:
	return true


func remaining() -> float:
	return 0.0 if lit else 1.0


func can_interact() -> bool:
	return not lit and d.carry == null and d.tool.get("type", "") == "torch"


func interact() -> void:
	lit = true
	d.toast("Fwoomp. Ambience restored.")


func hint() -> String:
	if lit:
		return ""
	if d.tool.get("type", "") != "torch":
		return "Unlit torch. Grab the lit torch from the Maintenance Room."
	return "E: relight the torch"


func _draw() -> void:
	draw_rect(Rect2(-6, -4, 12, 16), Color(0.35, 0.3, 0.3))
	draw_line(Vector2(0, 4), Vector2(0, -10), Color(0.5, 0.35, 0.2), 4)
	if lit:
		var flick := sin(_t * 14.0) * 1.5
		draw_circle(Vector2(0, -14), 22, Color(1, 0.7, 0.3, 0.12))
		draw_circle(Vector2(0, -14 + flick), 7, Color(1, 0.55, 0.15))
		draw_circle(Vector2(0, -15 + flick), 4, Color(1, 0.9, 0.5))
	else:
		draw_circle(Vector2(0, -13), 4, Color(0.15, 0.12, 0.1))
