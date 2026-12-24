extends "res://scripts/dungeon/features/feature.gd"
## A supply spot in a private room: wire, chalk, darts, a lit torch, the
## treasure sack or a rat cage. Press E to take it (replaces whatever tool you hold).

const TOOLS := {
	"wire": {"name": "Fresh Wire", "charges": 2, "color": Color(0.8, 0.8, 0.85)},
	"chalk": {"name": "Ritual Chalk", "charges": 3, "color": Color(0.95, 0.95, 0.9)},
	"darts": {"name": "Sleep Darts", "charges": 2, "color": Color(0.5, 0.7, 1.0)},
	"torch": {"name": "Lit Torch", "charges": -1, "color": Color(1.0, 0.6, 0.2)},
	"sack": {"name": "Treasure Sack", "charges": 0, "color": Color(0.7, 0.55, 0.3)},
	"cage": {"name": "Rat Cage", "charges": -1, "color": Color(0.75, 0.75, 0.8)},
	"totem": {"name": "Spirit Totem", "charges": -1, "color": Color(0.5, 0.35, 0.22)},
	"bucket": {"name": "Water Bucket", "charges": -1, "color": Color(0.35, 0.5, 0.6)},
}

var tool := "wire"


func can_interact() -> bool:
	return d.carry == null and d.tool.get("type", "") != tool


func interact() -> void:
	d.take_tool(tool)


func hint() -> String:
	return "E: take %s" % TOOLS[tool].name


func _draw() -> void:
	var col: Color = TOOLS[tool].color
	draw_rect(Rect2(-18, -14, 36, 28), Color(0.35, 0.25, 0.15))
	match tool:
		"wire":
			draw_arc(Vector2.ZERO, 9, 0, TAU, 16, col, 3)
		"chalk":
			draw_rect(Rect2(-10, -4, 20, 8), col)
		"darts":
			for i in 3:
				draw_line(Vector2(-10 + i * 8, 8), Vector2(-10 + i * 8, -8), col, 2)
		"torch":
			draw_line(Vector2(0, 10), Vector2(0, -4), Color(0.5, 0.35, 0.2), 4)
			draw_circle(Vector2(0, -8 + sin(_t * 12) * 1.5), 6, col)
		"cage":
			draw_rect(Rect2(-11, -8, 22, 16), col, false, 2)
			for i in 3:
				draw_line(Vector2(-5 + i * 5, -8), Vector2(-5 + i * 5, 8), col, 1)
		"sack":
			draw_circle(Vector2(0, 2), 10, col)
	draw_string(ThemeDB.fallback_font, Vector2(-50, 28), TOOLS[tool].name, HORIZONTAL_ALIGNMENT_CENTER, 100, 11, Color(1, 1, 1, 0.8))
