extends "res://scripts/dungeon/features/feature.gd"
## The Disposal Room fixture. Bring a body and press E.
##   pit:             Bottomless Pit. Bodies go in, nothing comes out.
##   reanimator:      the body climbs back out as undead after a moment.
##   gluttony_demon:  the demon eats it and sprays blood around the room.

var kind := "pit"
var room_rect := Rect2()
var queue: Array = []  # [{timer, who}]
var chomp := 0.0


func _ready() -> void:
	tag = "disposal"
	reach = 70.0


func can_interact() -> bool:
	return d.carry_is_corpse()


func interact() -> void:
	var c = d.carry
	d.dispose_carried()
	match kind:
		"pit":
			d.toast("Down the Bottomless Pit. Goodbye, %s." % c.who)
		"reanimator":
			queue.append({"timer": 1.5, "who": c.who})
			d.toast("The Reanimator hums. Uh oh.")
		"gluttony_demon":
			chomp = 1.2
			for i in d.rng.randi_range(4, 6):
				var p := Vector2(d.rng.randf_range(room_rect.position.x + 30, room_rect.end.x - 30), d.rng.randf_range(room_rect.position.y + 40, room_rect.end.y - 30))
				d.spawn_puddle("blood", p, d.rng.randf_range(14, 24))
			d.toast("CHOMP. SLURP. The demon is a messy eater.")


func hint() -> String:
	var names := {"pit": "Bottomless Pit", "reanimator": "Reanimator", "gluttony_demon": "Gluttony Demon"}
	if d.carry_is_corpse():
		return "E: feed the body to the %s" % names[kind]
	return names[kind]


func tick(delta: float) -> void:
	chomp = maxf(0.0, chomp - delta)
	for q in queue:
		q.timer -= delta
		if q.timer <= 0.0:
			d.spawn_undead(position + Vector2(0, 50), q.who)
	queue = queue.filter(func(q): return q.timer > 0.0)


func _draw() -> void:
	var font := ThemeDB.fallback_font
	match kind:
		"pit":
			draw_circle(Vector2.ZERO, 42, Color(0.01, 0.01, 0.02))
			draw_arc(Vector2.ZERO, 42, 0, TAU, 40, Color(0.5, 0.45, 0.4), 4)
			draw_string(font, Vector2(-60, 62), "BOTTOMLESS PIT", HORIZONTAL_ALIGNMENT_CENTER, 120, 12, Color(0.9, 0.85, 0.8))
		"reanimator":
			draw_rect(Rect2(-40, -30, 80, 60), Color(0.25, 0.3, 0.28))
			draw_rect(Rect2(-32, -22, 64, 44), Color(0.2, 0.9, 0.4, 0.3 + 0.2 * sin(_t * 5)))
			draw_line(Vector2(-40, -30), Vector2(-52, -48), Color(0.7, 0.7, 0.8), 3)
			draw_line(Vector2(40, -30), Vector2(52, -48), Color(0.7, 0.7, 0.8), 3)
			draw_string(font, Vector2(-60, 50), "REANIMATOR", HORIZONTAL_ALIGNMENT_CENTER, 120, 12, Color(0.6, 1, 0.7))
		"gluttony_demon":
			var open := 10.0 + (14.0 * absf(sin(_t * 20.0)) if chomp > 0.0 else 0.0)
			draw_circle(Vector2.ZERO, 40, Color(0.6, 0.12, 0.12))
			draw_colored_polygon(PackedVector2Array([Vector2(-30, -30), Vector2(-40, -58), Vector2(-18, -36)]), Color(0.3, 0.05, 0.05))
			draw_colored_polygon(PackedVector2Array([Vector2(30, -30), Vector2(40, -58), Vector2(18, -36)]), Color(0.3, 0.05, 0.05))
			draw_circle(Vector2(-13, -12), 6, Color(1, 0.85, 0.2))
			draw_circle(Vector2(13, -12), 6, Color(1, 0.85, 0.2))
			draw_rect(Rect2(-22, 6, 44, open), Color(0.1, 0, 0))
			draw_string(font, Vector2(-60, 60), "GLUTTONY DEMON", HORIZONTAL_ALIGNMENT_CENTER, 120, 12, Color(1, 0.6, 0.5))
