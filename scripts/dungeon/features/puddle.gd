extends "res://scripts/dungeon/features/feature.gd"
## Mop-able mess. Blood and slime are Puddles: slippery, they make the
## goblin track footprints, and mopping them dirties the mop.
## Footprints and scorch marks just need a quick scrub.

const COLORS := {
	"blood": Color(0.62, 0.05, 0.08, 0.9),
	"slime": Color(0.3, 0.85, 0.45, 0.6),
	"footprint": Color(0.35, 0.1, 0.1, 0.75),
	"scorch": Color(0.08, 0.07, 0.07, 0.8),
}

var kind := "blood"
var radius := 22.0
var work := 1.0
var progress := 0.0
var print_color := Color.WHITE
var print_dir := Vector2.RIGHT
var _blob := PackedVector2Array()


func setup(p_kind: String, r: float, rng: RandomNumberGenerator) -> void:
	kind = p_kind
	feature_id = kind
	radius = r
	tag = "puddle" if is_puddle() else ""
	match kind:
		"blood", "slime":
			work = maxf(0.4, radius / 16.0)
		"footprint":
			work = 0.25
		"scorch":
			work = 0.8
	var n := 12
	for i in n:
		var a := TAU * i / n
		var rr := radius * rng.randf_range(0.7, 1.15)
		_blob.append(Vector2(cos(a) * rr, sin(a) * rr * 0.75))


func is_puddle() -> bool:
	return kind == "blood" or kind == "slime"


func counts() -> bool:
	return true


func mess_weight() -> float:
	match kind:
		"footprint":
			return 0.15
		"scorch":
			return 0.5
	return clampf(radius / 22.0, 0.3, 1.4)


func remaining() -> float:
	return clampf(1.0 - progress, 0.0, 1.0)


func covers(p: Vector2) -> bool:
	return remaining() > 0.0 and position.distance_to(p) < radius * 0.85


func _draw() -> void:
	if remaining() <= 0.0:
		return
	var col: Color = COLORS[kind]
	if kind == "footprint":
		col = print_color
		col.a = 0.7 * remaining() + 0.2
		var side := print_dir.orthogonal() * 3.0
		draw_set_transform(Vector2.ZERO, print_dir.angle(), Vector2.ONE)
		draw_rect(Rect2(-5, -3, 10, 6), col)
		draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
		return
	var scaled := PackedVector2Array()
	var s := maxf(0.15, remaining())
	for p in _blob:
		scaled.append(p * s)
	draw_colored_polygon(scaled, col)
