extends "res://scripts/dungeon/features/feature.gd"
## Head Golf. Stand next to the head, hold the mouse button to charge and let
## go to putt it. It rolls directly away from the goblin, bounces off walls,
## and has to end up in the Disposal Room fixture.

const RADIUS := 9.0
const MIN_SPEED := 140.0
const MAX_SPEED := 720.0
const CHARGE_TIME := 1.1
const BOUNCE := 0.7
const HOLE_RADIUS := 42.0

var vel := Vector2.ZERO
var strokes := 0
var power := 0.0
var spin := 0.0


func _init() -> void:
	reach = 44.0


func counts() -> bool:
	return true


func remaining() -> float:
	return 1.0


func hint() -> String:
	return "Hold click to charge, let go to putt the head. Aim for the Disposal Room! (Strokes: %d)" % strokes


func can_putt() -> bool:
	return vel.length() < 25.0 and d.carry == null and in_reach(d.player.position)


func aim() -> Vector2:
	var away: Vector2 = position - d.player.position
	return away.normalized() if away.length() > 3.0 else d.player.facing.normalized()


func charge(delta: float) -> void:
	power = minf(1.0, power + delta / CHARGE_TIME)


func putt() -> void:
	strokes += 1
	vel = aim() * lerpf(MIN_SPEED, MAX_SPEED, power)
	power = 0.0


func tick(delta: float) -> void:
	if vel == Vector2.ZERO:
		return
	# Short hops, so a hard putt can't jump through a wall.
	var hops := maxi(1, ceili(vel.length() * delta / 6.0))
	for i in hops:
		var hop := vel * delta / hops
		if not d.is_walkable(position + Vector2(hop.x, 0), RADIUS):
			vel.x *= -BOUNCE
			hop.x = 0.0
		if not d.is_walkable(position + hop, RADIUS):
			vel.y *= -BOUNCE
			hop.y = 0.0
		position += hop
		d.object_moved(position, RADIUS)
		if position.distance_to(d.disposal.position) < HOLE_RADIUS:
			_sink()
			return
	spin += vel.length() * delta * 0.05
	vel *= exp(-1.2 * delta)
	vel = vel.move_toward(Vector2.ZERO, 40.0 * delta)


func _sink() -> void:
	var line := "HOLE IN ONE!" if strokes == 1 else "HEAD IN THE HOLE! %d strokes" % strokes
	d.cheer("%s\nThe crowd goes mild!" % line)
	d.remove_feature(self)


func _draw() -> void:
	if can_putt():
		var a := aim()
		var tip := a * (34.0 + 70.0 * power)
		var col := Color(0.6, 1, 0.4).lerp(Color(1, 0.3, 0.2), power)
		draw_line(a * 14.0, tip, col, 4)
		var side := a.orthogonal() * 7.0
		draw_colored_polygon(PackedVector2Array([tip + a * 11.0, tip + side, tip - side]), col)
	draw_set_transform(Vector2.ZERO, spin, Vector2.ONE)
	draw_circle(Vector2.ZERO, RADIUS, Color(0.82, 0.68, 0.58))
	draw_arc(Vector2.ZERO, RADIUS - 1, PI, TAU, 10, Color(0.35, 0.2, 0.1), 4)
	for x in [-3.5, 3.5]:
		draw_line(Vector2(x - 2, -1), Vector2(x + 2, 3), Color.BLACK, 1.5)
		draw_line(Vector2(x + 2, -1), Vector2(x - 2, 3), Color.BLACK, 1.5)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
