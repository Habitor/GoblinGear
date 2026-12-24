extends "res://scripts/dungeon/features/feature.gd"
## The totem that binds the Unbound Spirit of the same color. Hidden somewhere
## in the dungeon; held like the water bucket.

const SpiritScript = preload("res://scripts/dungeon/features/spirit.gd")

var color_name := "cyan"
var carried := false


func anchor() -> Vector2:
	return d.player.position if carried else position


func in_reach(p: Vector2) -> bool:
	return not carried and super.in_reach(p)


func can_interact() -> bool:
	return not carried and d.carry == null


func interact() -> void:
	d.hold_node("totem", self)


func hint() -> String:
	return "E: pick up the %s totem" % color_name


func _draw() -> void:
	if carried:
		return
	var col: Color = SpiritScript.COLORS[color_name]
	draw_circle(Vector2.ZERO, 20, Color(col, 0.1 + 0.05 * sin(_t * 3.0)))
	draw_rect(Rect2(-8, -16, 16, 32), Color(0.4, 0.28, 0.18))
	draw_rect(Rect2(-13, -10, 26, 5), Color(0.5, 0.35, 0.22))
	draw_circle(Vector2(-3, -11), 2, col)
	draw_circle(Vector2(3, -11), 2, col)
	draw_line(Vector2(-4, -3), Vector2(4, -3), col, 2)
	draw_circle(Vector2(0, 7), 4, col)
