extends "res://scripts/dungeon/features/feature.gd"
## Unbound Spirit (Monster). Drifts from room to room, dripping ectoplasm now
## and then. Leaves no footprints and doesn't set off traps. Bind it by
## catching up with it (E) while holding the totem of the same color; it bolts
## when it sees that totem coming.

const COLORS := {
	"cyan": Color(0.3, 0.95, 1.0),
	"magenta": Color(1.0, 0.35, 0.9),
	"lime": Color(0.6, 1.0, 0.25),
}
const DRIFT_SPEED := 70.0
const FLEE_SPEED := 150.0
const FLEE_RANGE := 130.0
const DRIP_SECONDS := 10.0

var color_name := "cyan"
var path: Array = []  # points still to drift through
var room_id := 0
var drip := DRIP_SECONDS


func _init() -> void:
	reach = 46.0


func setup(p_color: String, p_room: int) -> void:
	color_name = p_color
	room_id = p_room
	tag = "monster"


func counts() -> bool:
	return true


func mess_weight() -> float:
	return 2.0


func remaining() -> float:
	return 1.0


func _totem_near() -> bool:
	return d.tool.get("type", "") == "totem" and d.tool.node.color_name == color_name


func can_interact() -> bool:
	return d.carry == null and _totem_near()


func interact() -> void:
	d.toast("Shloop! The %s spirit is bound to its totem." % color_name)
	var totem = d.tool.node
	d.tool = {}
	d.remove_feature(totem)
	d.remove_feature(self)


func hint() -> String:
	if _totem_near():
		return "E: bind the %s spirit!" % color_name
	return "A loose %s spirit. Find the %s totem to bind it." % [color_name, color_name]


## Drift through a doorway into a neighboring room (or around this one).
## Every leg stays inside one room or corridor, so the goblin can follow.
func _pick_path() -> void:
	var exits: Array = d.corridors.filter(func(c): return c.a == room_id or c.b == room_id)
	if not exits.is_empty() and d.rng.randf() < 0.75:
		var c: Dictionary = exits[d.rng.randi_range(0, exits.size() - 1)]
		var next: int = c.b if c.a == room_id else c.a
		path.append(_doorway(c.rect, d.rooms[room_id].rect))
		path.append(_doorway(c.rect, d.rooms[next].rect))
		room_id = next
	var r: Rect2 = d.rooms[room_id].rect.grow(-35)
	path.append(Vector2(d.rng.randf_range(r.position.x, r.end.x), d.rng.randf_range(r.position.y, r.end.y)))


func _doorway(corridor: Rect2, room: Rect2) -> Vector2:
	return corridor.intersection(room).get_center()


func tick(delta: float) -> void:
	if path.is_empty():
		_pick_path()
	var fleeing: bool = _totem_near() and position.distance_to(d.player.position) < FLEE_RANGE
	position = position.move_toward(path[0], (FLEE_SPEED if fleeing else DRIFT_SPEED) * delta)
	if position.is_equal_approx(path[0]):
		path.pop_front()
	drip -= delta
	if drip <= 0.0:
		drip = DRIP_SECONDS * d.rng.randf_range(0.8, 1.3)
		if not d.overlaps_puddle(position, 15.0):
			var pd = d.spawn_puddle("ectoplasm", position, 15.0)
			pd.tint = COLORS[color_name]


func _draw() -> void:
	var col: Color = COLORS[color_name]
	var bob := sin(_t * 3.0) * 4.0
	draw_circle(Vector2(0, bob), 24, Color(col, 0.12))
	col.a = 0.75
	var pts := PackedVector2Array()
	for i in 13:
		var a := PI + PI * i / 12.0
		pts.append(Vector2(cos(a) * 13, sin(a) * 14 - 4 + bob))
	for i in 7:
		pts.append(Vector2(13 - i * 26.0 / 6.0, 15 + bob + (5.0 if i % 2 == 0 else 0.0) + sin(_t * 6.0 + i) * 1.5))
	draw_colored_polygon(pts, col)
	draw_circle(Vector2(-5, -6 + bob), 3, Color.BLACK)
	draw_circle(Vector2(5, -6 + bob), 3, Color.BLACK)
	draw_circle(Vector2(0, 2 + bob), 2.5, Color.BLACK)
