extends "res://scripts/dungeon/features/feature.gd"
## Rinse a filthy mop here (hold E). Lives in the Maintenance Room.


func can_hold() -> bool:
	return d.mop_filth > 0.0


func hold(delta: float) -> void:
	d.mop_filth = maxf(0.0, d.mop_filth - 90.0 * delta)


func hint() -> String:
	return "Hold E: rinse the mop" if d.mop_filth > 0.0 else "Mop bucket"


func _draw() -> void:
	draw_circle(Vector2.ZERO, 18, Color(0.45, 0.45, 0.5))
	draw_circle(Vector2.ZERO, 13, Color(0.35, 0.5, 0.6))
	draw_string(ThemeDB.fallback_font, Vector2(-50, 32), "MOP BUCKET", HORIZONTAL_ALIGNMENT_CENTER, 100, 11, Color(1, 1, 1, 0.8))
