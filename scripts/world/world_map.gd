extends Control
## The World Map: the hub between phases.
##   Dungeons  - take a cleaning job (uses the day), then go to the Workshop.
##   Market    - work the stall (uses the day).
##   Workshop  - repair, sabotage and scrap gear (free).
##   Custom    - practice in a dungeon with hand-picked features (free).
##   Wait      - let a day pass.

signal dungeon_chosen(dungeon: Dictionary)
signal market_chosen
signal workshop_chosen
signal custom_chosen

const UI = preload("res://scripts/ui/ui.gd")
const Gen = preload("res://scripts/dungeon/dungeon_generator.gd")

const MAP_RECT := Rect2(20, 70, 860, 630)
const WORKSHOP_POS := Vector2(150, 470)
const MARKET_POS := Vector2(300, 220)
const CUSTOM_POS := Vector2(330, 590)
const DUNGEON_POS := {"small": Vector2(520, 560), "medium": Vector2(620, 250), "large": Vector2(790, 470)}

var selected := ""  # "", "workshop", "market", "custom" or "dungeon:<id>"

var _status: Label
var _panel: VBoxContainer
# Custom dungeon panel
var _rooms_label: Label
var _custom_summary: Label
var _custom_start: Button
var _checks := {}  # feature id -> CheckBox


func _ready() -> void:
	UI.fill_screen(self)
	var top := UI.hbox(28)
	top.position = Vector2(24, 18)
	add_child(top)
	top.add_child(UI.label("World Map", 28, UI.GOLD))
	_status = UI.label("", 18, Color.WHITE)
	_status.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(_status)

	# Clickable locations
	_location_button("Your Workshop", WORKSHOP_POS, "workshop")
	_location_button(Game.MARKET_NAME, MARKET_POS, "market")
	_location_button("Custom Dungeon", CUSTOM_POS, "custom")
	for dg in Game.dungeons:
		_location_button(dg.name, DUNGEON_POS[dg.size], "dungeon:%d" % dg.id)

	var side := UI.panel(UI.PANEL, 18)
	side.position = Vector2(900, 70)
	side.custom_minimum_size = Vector2(360, 630)
	side.size = Vector2(360, 630)
	add_child(side)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	side.add_child(scroll)
	_panel = UI.vbox(10)
	_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_panel)
	refresh()


func _location_button(text: String, pos: Vector2, key: String) -> void:
	var b := UI.button(text, func(): select(key), 15)
	b.position = pos + Vector2(-90, 38)
	b.custom_minimum_size = Vector2(180, 0)
	add_child(b)


func select(key: String) -> void:
	selected = key
	refresh()


func refresh() -> void:
	_status.text = "Day %d (%s)   |   Coin %d   |   Owed to Grimbald %d by day %d   |   Suspicion %d" % [Game.day, Game.weekday(), Game.coin, Game.debt, Game.DEADLINE_DAY, int(Game.suspicion)]
	UI.clear(_panel)
	if selected == "workshop":
		_workshop_panel()
	elif selected == "market":
		_market_panel()
	elif selected == "custom":
		_custom_panel()
	elif selected.begins_with("dungeon:"):
		_dungeon_panel(Game.dungeons[int(selected.split(":")[1])])
	else:
		_home_panel()
	queue_redraw()


func _home_panel() -> void:
	_panel.add_child(UI.label("Where to, goblin?", 22, UI.GOLD))
	_panel.add_child(UI.label("Pick a place on the map. Dungeons and the market take the whole day. The Workshop is free.", 15, UI.MUTED, true))
	_panel.add_child(UI.label("Town gossip", 18, UI.ACCENT))
	if Game.news.is_empty():
		_panel.add_child(UI.label("Nothing new.", 15, UI.MUTED))
	for n in Game.news:
		_panel.add_child(UI.label("- " + n, 14, Color.WHITE, true))
	_panel.add_child(HSeparator.new())
	_panel.add_child(UI.label("Pay %s" % Game.OVERLORD, 16, UI.MUTED, true))
	var pay := UI.hbox(8)
	pay.add_child(UI.button("Pay 50", func(): _pay(50), 15))
	pay.add_child(UI.button("Pay everything", func(): _pay(Game.coin), 15))
	_panel.add_child(pay)
	_panel.add_child(UI.button("Wait a day", _wait, 18))


func _dungeon_panel(dg: Dictionary) -> void:
	var s: Dictionary = Gen.SIZES[dg.size]
	_panel.add_child(UI.label(dg.name, 22, UI.GOLD, true))
	_panel.add_child(UI.label("Evil Overlord: %s" % dg.overlord, 15, Color.WHITE, true))
	_panel.add_child(UI.label("Size: %s (%d to %d rooms, %d to %d advanced features)" % [s.label, s.rooms[0], s.rooms[1], s.advanced[0], s.advanced[1]], 15, Color.WHITE, true))
	_panel.add_child(UI.label("Cleaning reward: up to %d coin" % s.pay, 15, UI.GOLD))
	_panel.add_child(UI.label("Time limit: %d seconds" % int(s.time), 15, UI.MUTED))
	_panel.add_child(UI.label("Mobs: %ss" % dg.mob, 15, UI.MUTED))
	_panel.add_child(UI.label("Features are re-rolled every clean (testing mode).", 14, UI.MUTED, true))
	if Game.is_dungeon_open(dg):
		_panel.add_child(UI.button("Take the job (uses the day)", func(): _take(dg), 18))
	else:
		_panel.add_child(UI.label("Freshly cleaned. Adventurers will have messed it up again by day %d." % dg.available_day, 15, UI.DANGER, true))
	_panel.add_child(UI.button("Back", func(): select(""), 15))


# --- Custom dungeon --------------------------------------------------------------

func _custom_panel() -> void:
	_panel.add_child(UI.label("Custom Dungeon", 22, UI.GOLD))
	_panel.add_child(UI.label("Practice only: no day used, no pay, no gear.", 14, UI.MUTED, true))
	var row := UI.hbox(8)
	_rooms_label = UI.label("", 16)
	_rooms_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_rooms_label)
	row.add_child(UI.button("All on", func(): set_all_custom(true), 13))
	row.add_child(UI.button("All off", func(): set_all_custom(false), 13))
	_panel.add_child(row)
	var slider := HSlider.new()
	slider.min_value = Gen.CUSTOM_MIN_PUBLIC
	slider.max_value = Gen.CUSTOM_MAX_PUBLIC
	slider.step = 1
	slider.value = Game.custom_dungeon.public_rooms
	slider.focus_mode = Control.FOCUS_NONE
	slider.custom_minimum_size.y = 20
	slider.value_changed.connect(set_custom_rooms)
	_panel.add_child(slider)

	_checks.clear()
	_feature_checks("Basic features", Gen.BASIC_FEATURES)
	_feature_checks("Advanced features", Gen.FEATURES)

	_custom_summary = UI.label("", 14, UI.MUTED, true)
	_panel.add_child(_custom_summary)
	var go := UI.hbox(8)
	_custom_start = UI.button("Enter the dungeon", func(): custom_chosen.emit(), 18)
	go.add_child(_custom_start)
	go.add_child(UI.button("Back", func(): select(""), 15))
	_panel.add_child(go)
	_update_custom()


func _feature_checks(title: String, group: Dictionary) -> void:
	_panel.add_child(UI.label(title, 15, UI.ACCENT))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", -4)
	_panel.add_child(grid)
	for id in group:
		var c := CheckBox.new()
		c.text = group[id].name
		c.tooltip_text = group[id].desc
		c.add_theme_font_size_override("font_size", 14)
		c.add_theme_color_override("checkbox_unchecked_color", Color(5, 5, 5))
		c.focus_mode = Control.FOCUS_NONE
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c.button_pressed = Game.custom_dungeon.features.has(id)
		c.toggled.connect(func(on): set_custom_feature(id, on))
		grid.add_child(c)
		_checks[id] = c


func set_custom_rooms(n: float) -> void:
	Game.custom_dungeon.public_rooms = int(n)
	_update_custom()


func set_custom_feature(id: String, on: bool) -> void:
	var picked: Array = Game.custom_dungeon.features
	picked.erase(id)
	if on:
		# There's only one Disposal Room, so its variants swap out each other.
		if Gen.DISPOSAL_VARIANTS.has(id):
			for v in Gen.DISPOSAL_VARIANTS:
				picked.erase(v)
		picked.append(id)
	_update_custom()


func set_all_custom(on: bool) -> void:
	Game.custom_dungeon.features = []
	if on:
		for id in Gen.BASIC_FEATURES.keys() + Gen.FEATURES.keys():
			set_custom_feature(id, true)
	_update_custom()


func _update_custom() -> void:
	var picked: Array = Game.custom_dungeon.features
	var n: int = Game.custom_dungeon.public_rooms
	for id in _checks:
		_checks[id].set_pressed_no_signal(picked.has(id))
	_rooms_label.text = "Public rooms: %d" % n
	var messy := picked.any(func(id): return not Gen.NO_MESS_ALONE.has(id))
	_custom_start.disabled = not messy
	if messy:
		var privates := Gen.private_rooms_for(picked).size()
		_custom_summary.text = "Plus %d private rooms. Time limit: %d seconds." % [privates, int(Gen.custom_time(n, picked))]
	else:
		_custom_summary.text = "Nothing to clean yet. Switch on something that makes a mess."


func _market_panel() -> void:
	_panel.add_child(UI.label(Game.MARKET_NAME, 22, UI.GOLD))
	_panel.add_child(UI.label("Open every day. Put on the disguise, set up your stall and sell your mended gear.", 15, Color.WHITE, true))
	var ready_count := Game.items_in_state("repaired").size()
	_panel.add_child(UI.label("Mended gear ready to sell: %d" % ready_count, 15, UI.MUTED))
	_panel.add_child(UI.button("Open the stall (uses the day)", func(): market_chosen.emit(), 18))
	_panel.add_child(UI.button("Back", func(): select(""), 15))


func _workshop_panel() -> void:
	_panel.add_child(UI.label("Your Workshop", 22, UI.GOLD))
	_panel.add_child(UI.label("A cave with a stool. Repair, sabotage or scrap gear. Doesn't use up the day.", 15, Color.WHITE, true))
	_panel.add_child(UI.label("Broken: %d   Mended: %d" % [Game.items_in_state("broken").size(), Game.items_in_state("repaired").size()], 15, UI.MUTED))
	_panel.add_child(UI.button("Go to the Workshop", func(): workshop_chosen.emit(), 18))
	_panel.add_child(UI.button("Back", func(): select(""), 15))


func _take(dg: Dictionary) -> void:
	dungeon_chosen.emit(dg)


func _pay(amount: int) -> void:
	Game.pay_debt(amount)
	refresh()


func _wait() -> void:
	Game.pass_day()
	refresh()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.12, 0.1, 0.09))
	draw_rect(MAP_RECT, Color(0.76, 0.66, 0.48))
	draw_rect(MAP_RECT, Color(0.45, 0.33, 0.2), false, 4)
	var font := ThemeDB.fallback_font
	# Roads
	var road := Color(0.55, 0.42, 0.28)
	draw_line(WORKSHOP_POS, MARKET_POS, road, 6)
	draw_line(WORKSHOP_POS, CUSTOM_POS, road, 6)
	for dg in Game.dungeons:
		draw_line(WORKSHOP_POS, DUNGEON_POS[dg.size], road, 6)
	draw_line(DUNGEON_POS.small, DUNGEON_POS.large, road, 4)
	draw_line(DUNGEON_POS.medium, DUNGEON_POS.large, road, 4)
	# Some scenery
	for p in [Vector2(80, 150), Vector2(130, 130), Vector2(450, 400), Vector2(720, 130), Vector2(760, 620), Vector2(230, 660)]:
		draw_colored_polygon(PackedVector2Array([p + Vector2(-14, 12), p + Vector2(0, -18), p + Vector2(14, 12)]), Color(0.3, 0.45, 0.25))
	# Workshop: a cave
	draw_circle(WORKSHOP_POS, 34, Color(0.4, 0.36, 0.32))
	draw_circle(WORKSHOP_POS + Vector2(0, 8), 16, Color(0.08, 0.06, 0.05))
	# Market: stalls
	for i in 3:
		var p := MARKET_POS + Vector2(-34 + i * 34, 0)
		draw_rect(Rect2(p - Vector2(14, 6), Vector2(28, 20)), Color(0.5, 0.35, 0.2))
		draw_colored_polygon(PackedVector2Array([p + Vector2(-17, -6), p + Vector2(0, -22), p + Vector2(17, -6)]), [Color(0.8, 0.25, 0.25), Color(0.9, 0.8, 0.3), Color(0.3, 0.5, 0.8)][i])
	# Dungeons: bigger keeps for bigger dungeons
	for dg in Game.dungeons:
		var p: Vector2 = DUNGEON_POS[dg.size]
		var scale: float = {"small": 0.7, "medium": 0.9, "large": 1.15}[dg.size]
		var open := Game.is_dungeon_open(dg)
		var stone := Color(0.32, 0.3, 0.34) if open else Color(0.5, 0.5, 0.52)
		draw_rect(Rect2(p + Vector2(-30, -20) * scale, Vector2(60, 44) * scale), stone)
		draw_rect(Rect2(p + Vector2(-38, -40) * scale, Vector2(18, 64) * scale), stone)
		draw_rect(Rect2(p + Vector2(20, -40) * scale, Vector2(18, 64) * scale), stone)
		draw_rect(Rect2(p + Vector2(-10, 4) * scale, Vector2(20, 20) * scale), Color(0.05, 0.03, 0.03))
		var tag: String = Gen.SIZES[dg.size].label
		if not open:
			tag += " (cleaned)"
		draw_string(font, p + Vector2(-60, -50 * scale), tag, HORIZONTAL_ALIGNMENT_CENTER, 120, 13, Color(0.2, 0.12, 0.08))
	# Custom dungeon: a blueprint
	var bp := Rect2(CUSTOM_POS - Vector2(36, 28), Vector2(72, 56))
	draw_rect(bp, Color(0.2, 0.36, 0.6))
	draw_rect(bp, Color(0.85, 0.92, 1.0), false, 2)
	for wall in [Rect2(-28, -20, 22, 16), Rect2(4, -20, 24, 16), Rect2(-12, 6, 24, 14)]:
		draw_rect(Rect2(CUSTOM_POS + wall.position, wall.size), Color(0.85, 0.92, 1.0), false, 1.5)
	draw_line(CUSTOM_POS + Vector2(-6, -12), CUSTOM_POS + Vector2(4, -12), Color(0.85, 0.92, 1.0), 1.5)
	draw_line(CUSTOM_POS + Vector2(-8, -4), CUSTOM_POS + Vector2(-8, 6), Color(0.85, 0.92, 1.0), 1.5)
	draw_string(font, CUSTOM_POS + Vector2(-60, -35), "Custom", HORIZONTAL_ALIGNMENT_CENTER, 120, 13, Color(0.2, 0.12, 0.08))
	if selected != "":
		var at := WORKSHOP_POS
		if selected == "market":
			at = MARKET_POS
		elif selected == "custom":
			at = CUSTOM_POS
		elif selected.begins_with("dungeon:"):
			at = DUNGEON_POS[Game.dungeons[int(selected.split(":")[1])].size]
		draw_arc(at, 52, 0, TAU, 40, Color(1, 0.85, 0.3), 3)
