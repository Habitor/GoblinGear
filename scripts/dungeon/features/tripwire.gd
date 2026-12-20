extends "res://scripts/dungeon/features/feature.gd"
## Tripwire (Trap). Holding fresh wire, press E at one post, then E at the
## other. Anything crossing a set wire fires spikes and snaps it again.

var a := Vector2.ZERO  # posts, relative to position
var b := Vector2.ZERO
var armed := false
var stringing := -1  # index of the post we started from, or -1
var spikes := 0.0


func counts() -> bool:
	return true


func remaining() -> float:
	return 0.0 if armed else 1.0


func post(i: int) -> Vector2:
	return position + (a if i == 0 else b)


func _near_post(p: Vector2) -> int:
	for i in 2:
		if post(i).distance_to(p) <= reach:
			return i
	return -1


func in_reach(p: Vector2) -> bool:
	return _near_post(p) >= 0


func anchor() -> Vector2:
	return position + (a + b) / 2.0


func can_interact() -> bool:
	return not armed and d.carry == null and d.tool.get("type", "") == "wire"


func interact() -> void:
	var i := _near_post(d.player.position)
	if i < 0:
		return
	if stringing < 0:
		stringing = i
		d.toast("Tied off the wire. Now walk it to the other post.")
	elif stringing != i:
		stringing = -1
		armed = true
		d.use_tool_charge()
		d.toast("Tripwire set. Don't trip on it.")


func hint() -> String:
	if armed:
		return ""
	if d.tool.get("type", "") != "wire":
		return "Snapped tripwire. Get fresh wire from the Trap Room."
	return "E: tie wire to this post" if stringing < 0 else "E: tie off at this post"


func on_creature_moved(creature, from: Vector2, to: Vector2) -> void:
	if not armed or from == to:
		return
	var hit = Geometry2D.segment_intersects_segment(from, to, post(0), post(1))
	if hit == null:
		return
	if hit.distance_to(post(0)) < 10.0 or hit.distance_to(post(1)) < 10.0:
		return
	armed = false
	spikes = 0.8
	d.hit_creature(creature, "spikes", 1.2)


func tick(delta: float) -> void:
	spikes = maxf(0.0, spikes - delta)
	if stringing >= 0 and d.tool.get("type", "") != "wire":
		stringing = -1


func _draw() -> void:
	for p in [a, b]:
		draw_circle(p, 7, Color(0.45, 0.32, 0.2))
		draw_circle(p, 4, Color(0.6, 0.45, 0.3))
	if armed:
		draw_line(a, b, Color(0.85, 0.85, 0.9, 0.9), 1.5)
	elif stringing >= 0:
		draw_line(a if stringing == 0 else b, d.player.position - position, Color(0.85, 0.85, 0.9, 0.9), 1.5)
	else:
		draw_line(a, a + (b - a) * 0.15, Color(0.7, 0.7, 0.75, 0.8), 1.5)
		draw_line(b, b + (a - b) * 0.15, Color(0.7, 0.7, 0.75, 0.8), 1.5)
	if spikes > 0.0:
		var n := 7
		for i in n:
			var p: Vector2 = a.lerp(b, (i + 0.5) / n)
			draw_colored_polygon(PackedVector2Array([p + Vector2(-5, 6), p + Vector2(0, -16), p + Vector2(5, 6)]), Color(0.75, 0.75, 0.8))
