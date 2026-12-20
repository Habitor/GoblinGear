extends "res://scripts/dungeon/features/feature.gd"
## Spilled Treasure. The chest counts as mess until all the scattered gold
## is back in it. Gold pieces are scooped up by walking over them while
## holding the sack; a heavier sack slows the goblin down.

const SACK_CAPACITY := 8

var is_chest := true
var chest  # for gold: the chest it belongs to
var total := 0
var stored := 0
var picked := false


func counts() -> bool:
	return is_chest


func remaining() -> float:
	if not is_chest or total == 0:
		return 0.0
	return 1.0 - float(stored) / total


func can_interact() -> bool:
	return is_chest and d.carry == null and d.tool.get("type", "") == "sack" and d.tool.charges > 0


func interact() -> void:
	stored += d.tool.charges
	d.toast("Clink clink. %d/%d gold back in the chest." % [stored, total])
	d.tool.charges = 0


func hint() -> String:
	if not is_chest:
		return ""
	if remaining() <= 0.0:
		return "A full treasure chest. Perfect."
	if d.tool.get("type", "") != "sack":
		return "Half-empty chest (%d/%d). Get the sack from the Maintenance Room." % [stored, total]
	return "E: empty the sack into the chest (%d/%d)" % [stored, total]


func tick(_delta: float) -> void:
	if is_chest or picked:
		return
	if d.tool.get("type", "") == "sack" and d.tool.charges < SACK_CAPACITY and d.player.position.distance_to(position) < 22.0:
		picked = true
		d.tool.charges += 1
		d.remove_feature(self)


func _draw() -> void:
	if is_chest:
		draw_rect(Rect2(-24, -14, 48, 28), Color(0.5, 0.3, 0.12))
		draw_rect(Rect2(-24, -14, 48, 28), Color(0.85, 0.7, 0.25), false, 3)
		var fill := 1.0 - remaining()
		if fill > 0.0:
			draw_rect(Rect2(-20, -14 - 10 * fill, 40, 10 * fill), Color(1, 0.84, 0.25))
		draw_string(ThemeDB.fallback_font, Vector2(-50, 32), "TREASURE CHEST", HORIZONTAL_ALIGNMENT_CENTER, 100, 11, Color(1, 1, 1, 0.8))
	elif not picked:
		draw_circle(Vector2.ZERO, 6, Color(1, 0.84, 0.25))
		draw_circle(Vector2(-1, -1), 3, Color(1, 0.95, 0.6))
