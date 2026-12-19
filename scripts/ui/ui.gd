extends RefCounted
## Small helpers for building placeholder UI in code.

const BG := Color(0.12, 0.1, 0.14)
const PANEL := Color(0.18, 0.15, 0.2)
const PANEL_LIGHT := Color(0.26, 0.22, 0.29)
const ACCENT := Color(0.49, 0.81, 0.33)
const GOLD := Color(1.0, 0.82, 0.3)
const DANGER := Color(0.92, 0.35, 0.3)
const MUTED := Color(0.7, 0.66, 0.74)


static func label(text: String, size: int = 18, color: Color = Color.WHITE, wrap: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 120
	return l


static func button(text: String, callback: Callable, size: int = 18) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", size)
	b.pressed.connect(callback)
	b.focus_mode = Control.FOCUS_NONE
	return b


static func style(color: Color, radius: int = 8, margin: int = 12) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(radius)
	s.content_margin_left = margin
	s.content_margin_right = margin
	s.content_margin_top = margin
	s.content_margin_bottom = margin
	return s


static func panel(color: Color = PANEL, margin: int = 12) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", style(color, 8, margin))
	return p


static func vbox(separation: int = 8) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", separation)
	return v


static func hbox(separation: int = 8) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", separation)
	return h


static func background(parent: Control, color: Color = BG) -> ColorRect:
	var r := ColorRect.new()
	r.color = color
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(r)
	return r


static func clear(node: Node) -> void:
	for c in node.get_children():
		node.remove_child(c)
		c.queue_free()


## A centred modal card on a dimmed backdrop. Returns the card's VBox.
static func modal(parent: Node, width: float = 620.0) -> VBoxContainer:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.name = "Modal"
	parent.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.add_child(center)
	var card := panel(PANEL, 24)
	card.custom_minimum_size.x = width
	center.add_child(card)
	var v := vbox(12)
	card.add_child(v)
	return v


## Size a top-level screen to the viewport. Anchors alone do nothing when the
## parent is a plain Node, so set the rect explicitly.
static func fill_screen(c: Control) -> void:
	c.position = Vector2.ZERO
	c.size = c.get_viewport_rect().size
