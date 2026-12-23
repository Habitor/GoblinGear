extends "res://scripts/dungeon/features/feature.gd"
## A rat cage, held like the water bucket. Set it down (E), herd a rat into
## it, then carry it back and set it down in the Maintenance Room.

## A cage only catches once it has been on the floor this long, so it can't
## just be dropped on top of a rat.
const SET_TIME := 0.6
const CATCH_RADIUS := 24.0

var carried := false
var rat = null
var on_floor := 0.0


func is_open() -> bool:
	return not carried and rat == null


func anchor() -> Vector2:
	return d.player.position if carried else position


func in_reach(p: Vector2) -> bool:
	return not carried and super.in_reach(p)


func can_interact() -> bool:
	return not carried and d.carry == null


func interact() -> void:
	d.hold_node("cage", self)


func hint() -> String:
	if rat != null:
		return "E: pick up the caged rat. It goes back to the Maintenance Room."
	return "An open rat cage. Chase a rat into it. (E picks it up.)"


## Called by the dungeon when the goblin puts the cage down.
func put_down() -> void:
	on_floor = 0.0
	if rat != null and d.room_at(position).get("kind", "") == "maintenance":
		d.toast("One rat, safely filed under 'R'.")
		d.remove_feature(rat)
		d.remove_feature(self)


func tick(delta: float) -> void:
	if not is_open():
		return
	on_floor += delta
	if on_floor < SET_TIME:
		return
	for m in d.monsters:
		if m.kind == "rat" and m.position.distance_to(position) < CATCH_RADIUS:
			rat = m
			m.cage = self
			m.visible = false
			d.monsters.erase(m)
			d.toast("SNAP! Got one. Bring the cage back to the Maintenance Room.")
			return


func _draw() -> void:
	if carried:
		return
	if rat != null:
		draw_circle(Vector2(sin(_t * 20.0), 3), 8, Color(0.5, 0.45, 0.45))
	else:
		draw_colored_polygon(PackedVector2Array([Vector2(-6, 6), Vector2(6, 6), Vector2(5, -1)]), Color(1, 0.85, 0.3))
	var bar := Color(0.75, 0.75, 0.8)
	draw_rect(Rect2(-17, -13, 34, 26), bar, false, 2)
	for i in 5:
		draw_line(Vector2(-11 + i * 5.5, -13), Vector2(-11 + i * 5.5, 13), bar, 1)
