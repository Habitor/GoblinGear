extends "res://scripts/dungeon/features/feature.gd"
## Mop-able mess. Blood, slime, pot goo, mold and ectoplasm are Puddles:
## slippery, they make the goblin track footprints, and mopping them dirties
## the mop. Mold also spreads while any of it is left (see dungeon.gd).
## Footprints and scorch marks just need a quick scrub.

const COLORS := {
	"blood": Color(0.62, 0.05, 0.08, 0.9),
	"slime": Color(0.3, 0.85, 0.45, 0.6),
	"footprint": Color(0.35, 0.1, 0.1, 0.75),
	"scorch": Color(0.08, 0.07, 0.07, 0.8),
	"goo": Color(0.13, 0.07, 0.17, 0.92),
	"mold": Color(0.72, 0.66, 0.2, 0.9),
	"ectoplasm": Color(0.8, 0.9, 1.0, 0.6),
}
const PUDDLES := ["blood", "slime", "goo", "mold", "ectoplasm"]
## Color of the footprints tracked out of each puddle.
const PRINT_COLORS := {
	"blood": Color(0.45, 0.08, 0.1),
	"slime": Color(0.25, 0.6, 0.3),
	"goo": Color(0.2, 0.12, 0.25),
	"mold": Color(0.5, 0.46, 0.15),
	"ectoplasm": Color(0.6, 0.7, 0.8),
}
## Half-mopped mold grows back at this rate.
const MOLD_REGROW := 0.04

var kind := "blood"
var radius := 22.0
var work := 1.0
var progress := 0.0
var print_color := Color.WHITE
var tint = null  # overrides the kind's color (ectoplasm matches its spirit)
var print_dir := Vector2.RIGHT
var _blob := PackedVector2Array()


func setup(p_kind: String, r: float, rng: RandomNumberGenerator) -> void:
	kind = p_kind
	feature_id = kind
	radius = r
	tag = "puddle" if is_puddle() else ""
	match kind:
		"blood", "slime", "goo", "mold", "ectoplasm":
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


func _ready() -> void:
	# There can be thousands of these. Only mold moves; the rest redraw when
	# they're scrubbed.
	set_process(kind == "mold")


func is_puddle() -> bool:
	return PUDDLES.has(kind)


func tick(delta: float) -> void:
	if kind == "mold" and progress > 0.0:
		progress = maxf(0.0, progress - MOLD_REGROW * delta)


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
	if tint != null:
		col = Color(tint, 0.6)
	draw_colored_polygon(scaled, col)
	if kind == "mold":
		for i in 4:
			var spot: Vector2 = _blob[i * 3] * s * (0.5 + 0.08 * sin(_t * 2.0 + i))
			draw_circle(spot, 3.0 * s, Color(0.95, 0.9, 0.5))
