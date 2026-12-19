extends Node2D
## One cleaning job in the dungeon: a blood pool, slime puddle, tripped trap,
## a body to dispose of, or a piece of loose gear to collect.

var kind := "blood"
var progress := 0.0
var work := 1.0
var done := false
var radius := 22.0
var carried := false
## For "gear": the item dictionary. For "corpse": the gear the body carries.
var item := {}
var items: Array = []
var who := ""
var _blob: PackedVector2Array
var _t := 0.0


func setup(p_kind: String, rng: RandomNumberGenerator) -> void:
	kind = p_kind
	match kind:
		"blood":
			radius = rng.randf_range(18, 30)
			work = radius / 14.0
		"puddle":
			radius = rng.randf_range(12, 18)
			work = 1.0
		"trap":
			radius = 18
			work = 1.5
		"corpse":
			radius = 20
			work = 0.0
		"gear":
			radius = 14
			work = 0.0
	_blob = PackedVector2Array()
	var n := 14
	for i in n:
		var a := TAU * i / n
		var r := radius * rng.randf_range(0.7, 1.15)
		_blob.append(Vector2(cos(a) * r, sin(a) * r * 0.75))


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func remaining() -> float:
	return clampf(1.0 - progress, 0.0, 1.0)


func _draw() -> void:
	if done and kind != "trap":
		return
	match kind:
		"blood":
			var scaled := PackedVector2Array()
			for p in _blob:
				scaled.append(p * maxf(0.15, remaining()))
			draw_colored_polygon(scaled, Color(0.62, 0.05, 0.08, 0.9))
		"puddle":
			var scaled := PackedVector2Array()
			for p in _blob:
				scaled.append(p * maxf(0.15, remaining()))
			draw_colored_polygon(scaled, Color(0.3, 0.85, 0.45, 0.55))
		"trap":
			var col := Color(0.4, 0.4, 0.45) if done else Color(0.75, 0.6, 0.2)
			draw_rect(Rect2(-18, -18, 36, 36), Color(0.15, 0.15, 0.18))
			for i in 3:
				var x := -12 + i * 12
				if done:
					draw_line(Vector2(x, 12), Vector2(x, 6), col, 3)
				else:
					draw_colored_polygon(PackedVector2Array([Vector2(x - 5, 12), Vector2(x, -14), Vector2(x + 5, 12)]), col)
			if not done and progress > 0.0:
				draw_arc(Vector2.ZERO, 24, -PI / 2, -PI / 2 + TAU * progress, 24, Color.WHITE, 3)
		"corpse":
			if carried:
				return
			draw_rect(Rect2(-22, -8, 44, 16), Color(0.75, 0.62, 0.55))
			draw_circle(Vector2(26, 0), 8, Color(0.85, 0.72, 0.62))
			draw_line(Vector2(23, -3), Vector2(29, 3), Color.BLACK, 2)
			draw_line(Vector2(29, -3), Vector2(23, 3), Color.BLACK, 2)
			if who != "":
				draw_string(ThemeDB.fallback_font, Vector2(-40, -14), who, HORIZONTAL_ALIGNMENT_CENTER, 80, 11, Color(1, 0.9, 0.6))
		"gear":
			var bob := sin(_t * 3.0) * 2.0
			draw_circle(Vector2(0, bob), radius, Color(1, 0.85, 0.3, 0.25))
			var col := Color(0.6, 0.6, 0.6)
			if item.has("set"):
				col = preload("res://scripts/data/item_db.gd").color_for(item)
			draw_rect(Rect2(-8, -8 + bob, 16, 16), col)
			draw_rect(Rect2(-8, -8 + bob, 16, 16), Color.WHITE, false, 1.5)
