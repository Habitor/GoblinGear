extends Control
## Main menu: New Game, Skip Tutorial, Options and Exit Game.

signal start_pressed
signal skip_tutorial_pressed
signal exit_pressed

const UI = preload("res://scripts/ui/ui.gd")
const Settings = preload("res://scripts/settings.gd")
const Sfx = preload("res://scripts/audio/sfx.gd")
const TITLE_FONT = preload("res://assets/fonts/new_rocker.woff2")

const BUTTON_SIZE := Vector2(320, 56)

var volume_slider: HSlider

var _menu: VBoxContainer
var _options: VBoxContainer
var _volume_label: Label
var _audio: AudioStreamPlayer


func _ready() -> void:
	UI.fill_screen(self)
	UI.background(self)
	_audio = AudioStreamPlayer.new()
	_audio.stream = Sfx.clang()
	add_child(_audio)

	var title := UI.label("Goblin Gear", 150, UI.ACCENT)
	title.add_theme_font_override("font", TITLE_FONT)
	title.add_theme_color_override("font_outline_color", Color(0.1, 0.22, 0.08))
	title.add_theme_constant_override("outline_size", 20)
	title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	title.add_theme_constant_override("shadow_offset_x", 6)
	title.add_theme_constant_override("shadow_offset_y", 8)
	title.add_theme_constant_override("shadow_outline_size", 20)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	title.offset_top = 70
	add_child(title)

	_menu = _column()
	_menu_button(_menu, "New Game", func(): start_pressed.emit())
	# Testing shortcut; remove once the tutorial settles.
	_menu_button(_menu, "Skip Tutorial", func(): skip_tutorial_pressed.emit())
	_menu_button(_menu, "Options", show_options.bind(true))
	_menu_button(_menu, "Exit Game", func(): exit_pressed.emit())

	_options = _column()
	var heading := UI.label("Options", 36, UI.GOLD)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_options.add_child(heading)
	_volume_label = UI.label("", 20)
	_options.add_child(_volume_label)
	volume_slider = HSlider.new()
	volume_slider.max_value = 100
	volume_slider.step = 5
	volume_slider.value = Settings.volume()
	volume_slider.focus_mode = Control.FOCUS_NONE
	volume_slider.custom_minimum_size.y = 32
	volume_slider.value_changed.connect(_on_volume_changed)
	# Play a sound on release so the new level can be heard.
	volume_slider.drag_ended.connect(func(_changed): _audio.play())
	_options.add_child(volume_slider)
	_menu_button(_options, "Back", show_options.bind(false))
	_update_volume_label()
	show_options(false)


func show_options(on: bool) -> void:
	_options.visible = on
	_menu.visible = not on


func _on_volume_changed(percent: float) -> void:
	Settings.set_volume(percent)
	_update_volume_label()


func _update_volume_label() -> void:
	_volume_label.text = "Audio volume: %d%%" % int(volume_slider.value)


## A centred column of controls below the title.
func _column() -> VBoxContainer:
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.offset_top = 260
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var v := UI.vbox(16)
	center.add_child(v)
	return v


func _menu_button(parent: Control, text: String, callback: Callable) -> void:
	var b := UI.button(text, callback, 24)
	b.custom_minimum_size = BUTTON_SIZE
	parent.add_child(b)
