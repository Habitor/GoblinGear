extends "res://scripts/dungeon/features/feature.gd"
## Pit Trap (Trap). Hold E at the crank to close the cover. Walking onto the
## pit drops the goblin in whether it's set or not (and springs it open).
## Monsters won't walk over it but will spring it if they try.

const SIZE := Vector2(64, 64)

var armed := false
var crank := Vector2(56, 0)
var progress := 0.0


func pit_rect() -> Rect2:
	return Rect2(position - SIZE / 2.0, SIZE)


func counts() -> bool:
	return true


func remaining() -> float:
	return 0.0 if armed else 1.0


func anchor() -> Vector2:
	return position + crank


func can_hold() -> bool:
	return not armed and d.carry == null


func hold(delta: float) -> void:
	progress += delta / 1.5
	if progress >= 1.0:
		progress = 0.0
		armed = true
		d.toast("Clank clank clank. Pit cover closed.")


func hint() -> String:
	return "" if armed else "Hold E: crank the pit cover shut"


func on_creature_moved(creature, from: Vector2, to: Vector2) -> void:
	if creature != d.player:
		return
	var r := pit_rect().grow(-10)
	if not r.has_point(from) and r.has_point(to):
		armed = false
		d.hit_creature(creature, "pit", 2.5, anchor())


func blocks_monster(p: Vector2) -> bool:
	if pit_rect().grow(6).has_point(p):
		if armed:
			armed = false
		return true
	return false


func tick(delta: float) -> void:
	if progress > 0.0 and not d.is_holding_on(self):
		progress = maxf(0.0, progress - delta)


func _draw() -> void:
	var r := Rect2(-SIZE / 2.0, SIZE)
	if armed:
		draw_rect(r, Color(0.36, 0.34, 0.4))
		draw_rect(r, Color(0.2, 0.2, 0.22), false, 2)
		draw_line(r.position, r.end, Color(0, 0, 0, 0.2), 1)
	else:
		draw_rect(r, Color(0.02, 0.02, 0.03))
		draw_rect(r, Color(0.4, 0.3, 0.2), false, 3)
	# Crank
	draw_circle(crank, 9, Color(0.4, 0.4, 0.45))
	var arm := Vector2.from_angle(_t * (6.0 if progress > 0.0 else 0.0)) * 9
	draw_line(crank, crank + arm, Color(0.8, 0.7, 0.3), 3)
	progress_arc(progress, crank, 16)
