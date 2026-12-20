extends "res://scripts/dungeon/features/feature.gd"
## Loose broken gear. Walk over it to grab it.

const ItemDB = preload("res://scripts/data/item_db.gd")

var item := {}
var taken := false


func tick(_delta: float) -> void:
	if not taken and d.player.position.distance_to(position) < 24.0:
		taken = true
		d.collect_gear(item)
		queue_free()


func _draw() -> void:
	var bob := sin(_t * 3.0) * 2.0
	draw_circle(Vector2(0, bob), 14, Color(1, 0.85, 0.3, 0.25))
	draw_rect(Rect2(-8, -8 + bob, 16, 16), ItemDB.color_for(item))
	draw_rect(Rect2(-8, -8 + bob, 16, 16), Color.WHITE, false, 1.5)
