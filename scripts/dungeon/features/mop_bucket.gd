extends "res://scripts/dungeon/features/feature.gd"
## The water bucket. Starts in the Maintenance Room. Press E to pick it up as
## equipment; press E again to set it down (any other nearby interactable
## takes priority). Scrub the bucket while it's on the ground to wash the mop.

const RINSE_PER_SECOND := 90.0

var carried := false


func anchor() -> Vector2:
	return d.player.position if carried else position


func in_reach(p: Vector2) -> bool:
	return not carried and super.in_reach(p)


func can_interact() -> bool:
	return not carried and d.carry == null


func interact() -> void:
	d.hold_node("bucket", self)


## Called by the dungeon while the goblin scrubs next to the bucket.
func rinse(delta: float) -> void:
	d.mop_filth = maxf(0.0, d.mop_filth - RINSE_PER_SECOND * delta)


func hint() -> String:
	if d.mop_filth > 0.0:
		return "Scrub the bucket to wash the mop  |  E: pick up the bucket"
	return "E: pick up the water bucket"


func _draw() -> void:
	if carried:
		return
	draw_circle(Vector2.ZERO, 18, Color(0.45, 0.45, 0.5))
	draw_circle(Vector2.ZERO, 13, Color(0.35, 0.5, 0.6))
	draw_arc(Vector2(0, -4), 16, PI * 1.1, PI * 1.9, 12, Color(0.6, 0.6, 0.65), 2)
	draw_string(ThemeDB.fallback_font, Vector2(-50, 32), "WATER BUCKET", HORIZONTAL_ALIGNMENT_CENTER, 100, 11, Color(1, 1, 1, 0.8))
