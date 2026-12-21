extends Control
## Opening story card: white text on black, the player names their "hero",
## the name is shown in big fancy letters, then fades out.

signal finished(hero_name: String)

const UI = preload("res://scripts/ui/ui.gd")

const STORY := "\"A humble hedge knight, you have been tasked by the nearby villagers to eradicate the unholy undead in the nearby dungeon. While they had little to give in terms of reward, whispers of forgotten treasure and glory to be earned urge you onwards. This is where it all begins. The first line of thousands in the record of your legend. The legend of...\""
const TYPE_SPEED := 55.0  # characters per second
const MAX_NAME := 24

var _story: Label
var _entry: VBoxContainer
var _name_edit: LineEdit
var _big: Label
var _shown := 0.0
var _done := false


func _ready() -> void:
	UI.fill_screen(self)
	UI.background(self, Color.BLACK)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var v := UI.vbox(36)
	v.custom_minimum_size.x = 820
	center.add_child(v)
	_story = UI.label(STORY, 24, Color.WHITE, true)
	_story.visible_characters = 0
	v.add_child(_story)

	_entry = UI.vbox(10)
	_entry.visible = false
	v.add_child(_entry)
	_name_edit = LineEdit.new()
	_name_edit.max_length = MAX_NAME
	_name_edit.placeholder_text = "Your name"
	_name_edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_edit.add_theme_font_size_override("font_size", 28)
	_name_edit.custom_minimum_size = Vector2(420, 52)
	_name_edit.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_name_edit.add_theme_stylebox_override("normal", UI.style(Color(0.08, 0.08, 0.08), 4, 10))
	_name_edit.add_theme_stylebox_override("focus", UI.style(Color(0.12, 0.12, 0.12), 4, 10))
	_name_edit.text_submitted.connect(submit)
	_entry.add_child(_name_edit)
	var prompt := UI.label("Name your character, then press Enter", 16, Color(1, 1, 1, 0.6))
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_entry.add_child(prompt)

	_big = Label.new()
	_big.position = Vector2.ZERO
	_big.size = size
	_big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_big.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var fancy := SystemFont.new()
	fancy.font_names = PackedStringArray(["Palatino Linotype", "Book Antiqua", "Georgia", "Times New Roman", "Liberation Serif", "DejaVu Serif", "serif"])
	fancy.font_italic = true
	fancy.font_weight = 700
	_big.add_theme_font_override("font", fancy)
	_big.add_theme_font_size_override("font_size", 110)
	_big.add_theme_color_override("font_color", UI.GOLD)
	_big.add_theme_color_override("font_outline_color", Color(0.35, 0.18, 0.02))
	_big.add_theme_constant_override("outline_size", 10)
	_big.add_theme_color_override("font_shadow_color", Color(1, 0.6, 0.1, 0.35))
	_big.add_theme_constant_override("shadow_offset_x", 0)
	_big.add_theme_constant_override("shadow_offset_y", 6)
	_big.modulate.a = 0.0
	_big.visible = false
	add_child(_big)


func _process(delta: float) -> void:
	if _entry.visible or _done:
		return
	_shown += delta * TYPE_SPEED
	_story.visible_characters = int(_shown)
	if _shown >= STORY.length():
		_show_entry()


func _unhandled_input(event: InputEvent) -> void:
	# Any key or click while the story types out skips to the end of it.
	if _entry.visible or _done:
		return
	if (event is InputEventKey and event.pressed and not event.echo) or (event is InputEventMouseButton and event.pressed):
		_shown = STORY.length()
		get_viewport().set_input_as_handled()


func _show_entry() -> void:
	_story.visible_characters = -1
	_entry.visible = true
	_name_edit.grab_focus()


## Called when Enter is pressed in the name box (tests call it directly).
func submit(text: String) -> void:
	var hero := text.strip_edges()
	if hero == "" or _done:
		return
	_done = true
	_story.get_parent().visible = false
	_big.text = hero
	_big.visible = true
	_big.pivot_offset = size / 2.0
	_big.scale = Vector2(0.6, 0.6)
	var tw := create_tween()
	tw.tween_property(_big, "modulate:a", 1.0, 0.6)
	tw.parallel().tween_property(_big, "scale", Vector2.ONE, 1.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(1.4)
	tw.tween_property(_big, "modulate:a", 0.0, 1.2)
	tw.tween_interval(0.4)
	tw.tween_callback(func(): finished.emit(hero))
