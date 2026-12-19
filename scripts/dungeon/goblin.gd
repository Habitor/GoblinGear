extends Node2D
## The player goblin. Movement lives in dungeon.gd; this only draws.

var facing := Vector2.RIGHT
var carrying := false
var scrubbing := false
var stunned := 0.0
var _t := 0.0


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	var bob := sin(_t * 18.0) * 2.0 if scrubbing else 0.0
	var tint := Color(1, 0.6, 0.6) if stunned > 0.0 else Color.WHITE
	# Cloak
	draw_circle(Vector2(0, 6), 15, Color(0.3, 0.22, 0.35) * tint)
	# Ears
	var ear := Color(0.42, 0.72, 0.3) * tint
	draw_colored_polygon(PackedVector2Array([Vector2(-10, -8), Vector2(-26, -14), Vector2(-12, -2)]), ear)
	draw_colored_polygon(PackedVector2Array([Vector2(10, -8), Vector2(26, -14), Vector2(12, -2)]), ear)
	# Head
	draw_circle(Vector2(0, -6 + bob), 12, Color(0.49, 0.81, 0.33) * tint)
	# Eyes look where we're heading
	var look := facing.normalized() * 2.0
	draw_circle(Vector2(-4, -8 + bob) + look, 2.5, Color.BLACK)
	draw_circle(Vector2(4, -8 + bob) + look, 2.5, Color.BLACK)
	if scrubbing:
		# Mop
		var mop_end := facing.normalized() * 22.0 + Vector2(sin(_t * 20.0) * 6.0, 10)
		draw_line(Vector2(6, 4), mop_end, Color(0.6, 0.45, 0.25), 3)
		draw_circle(mop_end, 6, Color(0.85, 0.85, 0.7))
	if carrying:
		# A body slung over the shoulders
		draw_rect(Rect2(-18, -34, 36, 12), Color(0.75, 0.62, 0.55))
		draw_circle(Vector2(20, -28), 6, Color(0.85, 0.72, 0.62))
		draw_line(Vector2(-18, -28), Vector2(-26, -20), Color(0.4, 0.3, 0.25), 3)
