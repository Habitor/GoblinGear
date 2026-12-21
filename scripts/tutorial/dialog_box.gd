extends Control
## Overlay with an overlord portrait and a text box. Lines type out; any key
## or click finishes the line, and once it's done any key or click moves on.
## Emits `closed` after the last line.

signal closed

const UI = preload("res://scripts/ui/ui.gd")
const TYPE_SPEED := 45.0

var speaker := "BRAGGUS"
var lines: Array = []
var _index := 0
var _shown := 0.0
var _t := 0.0
var _portrait: Control
var _name: Label
var _text: Label
var _prompt: Label


func _ready() -> void:
	position = Vector2.ZERO
	size = Vector2(1280, 720)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.35)
	dim.size = size
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)

	_portrait = Control.new()
	_portrait.position = Vector2(70, 300)
	_portrait.size = Vector2(320, 340)
	_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_portrait.draw.connect(_draw_braggus)
	add_child(_portrait)

	var box := UI.panel(Color(0.96, 0.94, 0.88), 22)
	box.position = Vector2(370, 470)
	box.custom_minimum_size = Vector2(820, 190)
	box.size = box.custom_minimum_size
	box.add_theme_stylebox_override("panel", _box_style())
	add_child(box)
	var v := UI.vbox(8)
	box.add_child(v)
	_name = UI.label(speaker, 26, Color(0.12, 0.1, 0.1))
	v.add_child(_name)
	_text = UI.label("", 22, Color(0.15, 0.12, 0.12), true)
	_text.custom_minimum_size = Vector2(770, 90)
	v.add_child(_text)
	_prompt = UI.label("press anything to continue", 15, Color(0.35, 0.3, 0.3))
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_prompt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(_prompt)
	_show_line()


func _box_style() -> StyleBoxFlat:
	var s := UI.style(Color(0.96, 0.94, 0.88), 6, 22)
	s.border_color = Color(0.1, 0.08, 0.08)
	s.set_border_width_all(4)
	return s


func _show_line() -> void:
	_name.text = speaker
	_text.text = lines[_index] if _index < lines.size() else ""
	_shown = 0.0
	_text.visible_characters = 0
	_prompt.modulate.a = 0.0


func line_finished() -> bool:
	return _text.visible_characters < 0 or _shown >= _text.text.length()


## Finish typing the current line, or move to the next one.
func advance() -> void:
	if not line_finished():
		_shown = _text.text.length()
		_text.visible_characters = -1
		return
	_index += 1
	if _index >= lines.size():
		closed.emit()
		queue_free()
		return
	_show_line()


func _process(delta: float) -> void:
	_t += delta
	if not line_finished():
		_shown += delta * TYPE_SPEED
		_text.visible_characters = int(_shown)
		if _shown >= _text.text.length():
			_text.visible_characters = -1
	_prompt.modulate.a = (0.55 + 0.45 * sin(_t * 4.0)) if line_finished() else 0.0
	_portrait.queue_redraw()


func _input(event: InputEvent) -> void:
	var pressed: bool = (event is InputEventKey and event.pressed and not event.echo) or (event is InputEventMouseButton and event.pressed)
	if pressed:
		get_viewport().set_input_as_handled()
		advance()


## Braggus the Gremlin King: big pointy ears, a jagged crown, a toothy grin
## and an eyeball amulet.
func _draw_braggus() -> void:
	var c := _portrait
	var bob := sin(_t * 2.0) * 3.0
	var o := Vector2(160, 170 + bob)
	var skin := Color(0.47, 0.62, 0.33)
	var dark := Color(0.12, 0.14, 0.1)
	# Shoulders / cloak
	c.draw_colored_polygon(PackedVector2Array([o + Vector2(-120, 170), o + Vector2(-95, 40), o + Vector2(95, 40), o + Vector2(120, 170)]), Color(0.45, 0.12, 0.18))
	c.draw_colored_polygon(PackedVector2Array([o + Vector2(-95, 40), o + Vector2(0, 90), o + Vector2(95, 40)]), Color(0.62, 0.2, 0.25))
	# Ears
	for side in [-1.0, 1.0]:
		var ear := PackedVector2Array([o + Vector2(42 * side, -40), o + Vector2(105 * side, -150), o + Vector2(70 * side, -10)])
		c.draw_colored_polygon(ear, skin)
		c.draw_colored_polygon(PackedVector2Array([o + Vector2(52 * side, -38), o + Vector2(96 * side, -125), o + Vector2(68 * side, -18)]), Color(0.75, 0.45, 0.4))
	# Head
	c.draw_circle(o, 72, skin)
	c.draw_arc(o, 72, 0, TAU, 48, dark, 3)
	# Crown
	var crown := PackedVector2Array([o + Vector2(-48, -50), o + Vector2(-48, -88), o + Vector2(-30, -70), o + Vector2(-16, -98), o + Vector2(0, -72), o + Vector2(16, -98), o + Vector2(30, -70), o + Vector2(48, -88), o + Vector2(48, -50)])
	c.draw_colored_polygon(crown, Color(1, 0.8, 0.2))
	c.draw_polyline(crown + PackedVector2Array([crown[0]]), Color(0.5, 0.35, 0.05), 3)
	c.draw_circle(o + Vector2(0, -60), 6, Color(0.85, 0.1, 0.2))
	# Beady eyes and brows
	c.draw_circle(o + Vector2(-24, -18), 7, Color(1, 0.95, 0.4))
	c.draw_circle(o + Vector2(24, -18), 7, Color(1, 0.95, 0.4))
	c.draw_circle(o + Vector2(-22, -17), 3.5, dark)
	c.draw_circle(o + Vector2(26, -17), 3.5, dark)
	c.draw_line(o + Vector2(-38, -34), o + Vector2(-12, -26), dark, 4)
	c.draw_line(o + Vector2(38, -34), o + Vector2(12, -26), dark, 4)
	# Big toothy grin
	var mouth := PackedVector2Array([o + Vector2(-50, 8), o + Vector2(50, 8), o + Vector2(36, 40), o + Vector2(-36, 40)])
	c.draw_colored_polygon(mouth, Color(0.25, 0.05, 0.06))
	for i in 7:
		var x := -44.0 + i * 14.0
		c.draw_colored_polygon(PackedVector2Array([o + Vector2(x, 8), o + Vector2(x + 12, 8), o + Vector2(x + 6, 22)]), Color(1, 1, 0.92))
	c.draw_polyline(mouth + PackedVector2Array([mouth[0]]), dark, 3)
	# Eyeball amulet
	c.draw_line(o + Vector2(-40, 55), o + Vector2(0, 92), Color(0.6, 0.5, 0.3), 3)
	c.draw_line(o + Vector2(40, 55), o + Vector2(0, 92), Color(0.6, 0.5, 0.3), 3)
	c.draw_circle(o + Vector2(0, 104), 16, Color(0.95, 0.95, 0.9))
	c.draw_arc(o + Vector2(0, 104), 16, 0, TAU, 24, dark, 3)
	c.draw_circle(o + Vector2(0, 104), 7, Color(0.3, 0.6, 0.25))
	c.draw_circle(o + Vector2(0, 104), 3, dark)
