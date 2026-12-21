extends "res://scripts/dungeon/features/feature.gd"
## A body to drag to the Disposal Room. Adventurer bodies carry gear;
## Mob bodies never do. Dragging one leaves a blood trail.

var who := ""
var is_mob := false
var items: Array = []
var carried := false
var disposed := false
## How far this body has been dragged; its blood trail dries up with distance.
var dragged := 0.0


func counts() -> bool:
	return not disposed


func remaining() -> float:
	return 0.0 if disposed else 1.0


func anchor() -> Vector2:
	return d.player.position if carried else position


func can_interact() -> bool:
	return not carried and not disposed and d.carry == null


func interact() -> void:
	d.pick_up_corpse(self)


func hint() -> String:
	return "E: drag %s to the Disposal Room" % who


func _draw() -> void:
	if carried or disposed:
		return
	var skin := Color(0.45, 0.6, 0.35) if is_mob else Color(0.78, 0.64, 0.56)
	var body := Color(0.35, 0.45, 0.3) if is_mob else Color(0.55, 0.5, 0.62)
	draw_rect(Rect2(-22, -8, 44, 16), body)
	draw_circle(Vector2(26, 0), 8, skin)
	draw_line(Vector2(23, -3), Vector2(29, 3), Color.BLACK, 2)
	draw_line(Vector2(29, -3), Vector2(23, 3), Color.BLACK, 2)
	if who != "":
		draw_string(ThemeDB.fallback_font, Vector2(-60, -14), who, HORIZONTAL_ALIGNMENT_CENTER, 120, 11, Color(1, 0.9, 0.6))
