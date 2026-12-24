extends "res://scripts/dungeon/features/feature.gd"
## Breakable Pot. Not a mess while it's whole, but anything that touches it
## (goblin, monster, rolling head, pushed furniture) shatters it into a
## puddle of dark goo.

const RADIUS := 11.0

var broken := false


func on_creature_moved(creature, _from: Vector2, to: Vector2) -> void:
	on_object_moved(to, d.PLAYER_RADIUS if creature == d.player else creature.radius * 0.7)


func on_object_moved(p: Vector2, radius: float) -> void:
	if not broken and p.distance_to(position) < RADIUS + radius:
		shatter()


func shatter() -> void:
	broken = true
	d.spawn_puddle("goo", position, d.rng.randf_range(17, 23))
	d.toast("CRASH! There goes a pot. What was IN that?")
	d.remove_feature(self)


func _draw() -> void:
	var clay := Color(0.72, 0.42, 0.25)
	draw_circle(Vector2(0, 2), RADIUS, clay)
	draw_rect(Rect2(-6, -13, 12, 6), clay.darkened(0.15))
	draw_rect(Rect2(-8, -15, 16, 4), clay.lightened(0.15))
	draw_line(Vector2(-9, 0), Vector2(9, 0), Color(0.95, 0.8, 0.5), 2)
