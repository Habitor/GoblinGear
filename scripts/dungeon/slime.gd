extends Node2D
## A wandering slime. It leaves puddles behind and bumps the goblin.

const SPEED := 45.0

var hp := 2
var dir := Vector2.RIGHT
var turn_timer := 0.0
var drip_timer := 3.0
var hit_flash := 0.0
var radius := 16.0
var _t := 0.0


func _process(delta: float) -> void:
	_t += delta
	hit_flash = maxf(0.0, hit_flash - delta)
	queue_redraw()


func _draw() -> void:
	var squish := 1.0 + sin(_t * 6.0) * 0.12
	var col := Color(0.4, 0.9, 0.5, 0.85)
	if hit_flash > 0.0:
		col = Color(1, 1, 1, 0.9)
	var pts := PackedVector2Array()
	for i in 20:
		var a := TAU * i / 20.0
		var r := radius * (1.0 + 0.08 * sin(a * 3.0 + _t * 4.0))
		pts.append(Vector2(cos(a) * r * squish, sin(a) * r / squish * 0.8 + 2))
	draw_colored_polygon(pts, col)
	draw_circle(Vector2(-5, -2), 3, Color.BLACK)
	draw_circle(Vector2(5, -2), 3, Color.BLACK)
	if hp < 2:
		draw_line(Vector2(-6, 6), Vector2(6, 6), Color.BLACK, 2)
