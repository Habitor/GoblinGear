extends Node2D
## The player goblin. Movement lives in dungeon.gd; this only draws.

var facing := Vector2.RIGHT
var scrubbing := false
var stunned := 0.0
var stun_kind := ""
var carry_kind := ""
var tool_color := Color(0, 0, 0, 0)
var swing := 0.0
var has_bucket := false
var _t := 0.0


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	var bob := sin(_t * 18.0) * 2.0 if scrubbing else 0.0
	var tint := Color.WHITE
	if stunned > 0.0:
		tint = Color(0.7, 0.75, 1.0) if stun_kind == "dart" else Color(1, 0.6, 0.6)
	# Cloak
	draw_circle(Vector2(0, 6), 15, Color(0.3, 0.22, 0.35) * tint)
	# Ears
	var ear := Color(0.42, 0.72, 0.3) * tint
	draw_colored_polygon(PackedVector2Array([Vector2(-10, -8), Vector2(-26, -14), Vector2(-12, -2)]), ear)
	draw_colored_polygon(PackedVector2Array([Vector2(10, -8), Vector2(26, -14), Vector2(12, -2)]), ear)
	# Head
	draw_circle(Vector2(0, -6 + bob), 12, Color(0.49, 0.81, 0.33) * tint)
	var look := facing.normalized() * 2.0
	if stunned > 0.0 and stun_kind == "dart":
		draw_line(Vector2(-6, -8), Vector2(-2, -8), Color.BLACK, 2)
		draw_line(Vector2(2, -8), Vector2(6, -8), Color.BLACK, 2)
		draw_string(ThemeDB.fallback_font, Vector2(10, -22), "Z z", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.8, 0.85, 1))
	else:
		draw_circle(Vector2(-4, -8 + bob) + look, 2.5, Color.BLACK)
		draw_circle(Vector2(4, -8 + bob) + look, 2.5, Color.BLACK)
	if stunned > 0.0 and stun_kind != "dart":
		for i in 3:
			var a := _t * 6.0 + TAU * i / 3.0
			draw_circle(Vector2(cos(a) * 14, -22 + sin(a) * 4), 2.5, Color(1, 0.9, 0.3))
	# Mop
	var swing_off := Vector2(0, -12) * (swing / 0.2) if swing > 0.0 else Vector2.ZERO
	var mop_end := facing.normalized() * 22.0 + Vector2(sin(_t * 20.0) * 6.0 if scrubbing else 0.0, 10) + swing_off
	draw_line(Vector2(6, 4), mop_end, Color(0.6, 0.45, 0.25), 3)
	draw_circle(mop_end, 6, Color(0.85, 0.85, 0.7))
	# Tool in the other hand
	if has_bucket:
		draw_rect(Rect2(-24, 0, 14, 14), Color(0.45, 0.45, 0.5))
		draw_rect(Rect2(-22, 2, 10, 6), Color(0.35, 0.5, 0.6))
	elif tool_color.a > 0.0:
		draw_circle(Vector2(-12, 6), 5, tool_color)
