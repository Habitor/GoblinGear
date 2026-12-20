extends Control
## Phase 3: Merchant.
##
## Stage 1 Preparation: drag repaired gear onto the display grid
##   (click an item, click a cell; R rotates; right-click a placed item to take it back).
## Stage 2 Sales: each customer says what they need. Click items on the grid
##   to recommend them, then press Recommend. An exact match sells at full
##   price. A partial match leads to haggling or the customer walking off.
## Stage 3 Shopping: spend coin on upgrades for each phase.

signal finished

const ItemDB = preload("res://scripts/data/item_db.gd")
const CustomerDB = preload("res://scripts/data/customer_db.gd")
const UI = preload("res://scripts/ui/ui.gd")
const GridScript = preload("res://scripts/market/display_grid.gd")

const MARKET_NAME := "Puddleby Market"
const HAGGLE_RATE := 0.7

enum Stage { PREP, SALES, SHOP }

var stage := Stage.PREP
var grid: Control
var held: Dictionary = {}
var held_size := Vector2i.ZERO
var customers: Array = []
var current := {}
var haggle_offer := {}
var rng := RandomNumberGenerator.new()
var sales_log: Array = []

var _title: Label
var _coin: Label
var _sus_bar: ProgressBar
var _left: VBoxContainer
var _below: HBoxContainer
var _note: Label


func _ready() -> void:
	UI.fill_screen(self)
	rng.seed = Game.rng.randi()
	UI.background(self, Color(0.13, 0.14, 0.17))

	var header := UI.hbox(24)
	header.position = Vector2(32, 20)
	header.size = Vector2(1216, 40)
	add_child(header)
	_title = UI.label("", 28, UI.GOLD)
	header.add_child(_title)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)
	_coin = UI.label("", 20, UI.GOLD)
	header.add_child(_coin)
	header.add_child(UI.label("Suspicion", 18, UI.MUTED))
	_sus_bar = ProgressBar.new()
	_sus_bar.max_value = Game.SUSPICION_LIMIT
	_sus_bar.custom_minimum_size = Vector2(160, 22)
	_sus_bar.show_percentage = false
	var fill := UI.style(UI.DANGER, 4, 0)
	_sus_bar.add_theme_stylebox_override("fill", fill)
	_sus_bar.add_theme_stylebox_override("background", UI.style(UI.PANEL_LIGHT, 4, 0))
	header.add_child(_sus_bar)

	var left_panel := UI.panel(UI.PANEL, 14)
	left_panel.position = Vector2(32, 80)
	left_panel.custom_minimum_size = Vector2(390, 600)
	left_panel.size = Vector2(390, 600)
	add_child(left_panel)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left_panel.add_child(scroll)
	_left = UI.vbox(8)
	_left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_left)

	grid = GridScript.new()
	var big: bool = Game.upgrades.get("table", false)
	grid.configure(7 if big else 6, 5 if big else 4)
	grid.position = Vector2(470, 100)
	grid.cell_clicked.connect(_on_cell_clicked)
	add_child(grid)

	_note = UI.label("", 18, UI.ACCENT, true)
	_note.position = Vector2(462, 500)
	_note.size = Vector2(780, 60)
	add_child(_note)

	_below = UI.hbox(12)
	_below.position = Vector2(462, 640)
	add_child(_below)
	enter_prep()


func _process(_delta: float) -> void:
	_coin.text = "Coin %d" % Game.coin
	_sus_bar.value = Game.suspicion


func _unhandled_input(event: InputEvent) -> void:
	if stage == Stage.PREP and event.is_action_pressed("rotate") and not held.is_empty():
		held_size = Vector2i(held_size.y, held_size.x)
		grid.ghost_size = held_size
		grid.queue_redraw()


# --- Preparation -----------------------------------------------------------

func enter_prep() -> void:
	stage = Stage.PREP
	_title.text = "%s: set up your stall" % MARKET_NAME
	_note.text = "Click an item, then a spot on the table. R rotates. Right-click to take an item back. Matching materials side by side sell for more."
	UI.clear(_below)
	_below.add_child(UI.button("Auto-arrange", auto_arrange))
	_below.add_child(UI.button("Open the stall  >", enter_sales, 20))
	refresh_prep_list()


func unplaced_items() -> Array:
	var on_grid: Array = grid.items().map(func(it): return it.uid)
	return Game.items_in_state("repaired").filter(func(it): return not on_grid.has(it.uid))


func refresh_prep_list() -> void:
	UI.clear(_left)
	_left.add_child(UI.label("Your mended gear", 22, UI.GOLD))
	var items := unplaced_items()
	if items.is_empty():
		_left.add_child(UI.label("Everything is on display (or you have nothing to sell).", 16, UI.MUTED, true))
	for it in items:
		var text := "%s  [%dx%d]  %s" % [ItemDB.repaired_name(it), it.shape.x, it.shape.y, ItemDB.quality_stars(it.quality)]
		if not held.is_empty() and held.uid == it.uid:
			text = "> " + text
		var b := UI.button(text, func(): pick_up(it), 16)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		_left.add_child(b)
	var broken := Game.items_in_state("broken").size()
	if broken > 0:
		_left.add_child(UI.label("(%d broken item(s) left at home.)" % broken, 14, UI.MUTED))


func pick_up(item: Dictionary) -> void:
	held = item
	held_size = item.shape
	grid.ghost_size = held_size
	refresh_prep_list()


func auto_arrange() -> void:
	# Group by material set so neighbours earn bonuses, biggest first.
	var items := unplaced_items()
	items.sort_custom(func(a, b):
		if a.set != b.set:
			return a.set < b.set
		return a.shape.x * a.shape.y > b.shape.x * b.shape.y)
	var skipped := 0
	for it in items:
		if not grid.auto_place(it):
			skipped += 1
	held = {}
	grid.ghost_size = Vector2i.ZERO
	_note.text = "Arranged." if skipped == 0 else "%d item(s) didn't fit and can't be sold today." % skipped
	refresh_prep_list()
	grid.queue_redraw()


func _on_cell_clicked(cell: Vector2i, button: int) -> void:
	match stage:
		Stage.PREP:
			if button == MOUSE_BUTTON_RIGHT:
				var e: Dictionary = grid.entry_at(cell)
				if not e.is_empty():
					grid.remove_item(e.item)
					refresh_prep_list()
			elif button == MOUSE_BUTTON_LEFT and not held.is_empty():
				if grid.place(held, cell, held_size):
					held = {}
					grid.ghost_size = Vector2i.ZERO
					refresh_prep_list()
				else:
					_note.text = "That doesn't fit there."
		Stage.SALES:
			if button == MOUSE_BUTTON_LEFT and haggle_offer.is_empty():
				var e: Dictionary = grid.entry_at(cell)
				if not e.is_empty():
					grid.toggle_selected(e.item)


# --- Sales -----------------------------------------------------------------

func enter_sales() -> void:
	stage = Stage.SALES
	held = {}
	grid.ghost_size = Vector2i.ZERO
	customers.clear()
	for i in Game.customers_per_day():
		customers.append(CustomerDB.make_customer(CustomerDB.random_type(rng), rng))
	_title.text = "%s: open for business" % MARKET_NAME
	next_customer()


func next_customer() -> void:
	grid.selected_uids.clear()
	grid.queue_redraw()
	haggle_offer = {}
	if customers.is_empty() or grid.placed.is_empty():
		if grid.placed.is_empty() and not customers.is_empty():
			_note.text = "Your table is empty. Time to close up."
		enter_shop()
		return
	current = customers.pop_front()
	_show_customer()
	UI.clear(_below)
	_below.add_child(UI.button("Recommend selected", recommend_selected, 20))
	_below.add_child(UI.button("Sorry, nothing for you", turn_away))


func _show_customer(extra: String = "") -> void:
	UI.clear(_left)
	_left.add_child(UI.label("%d customer(s) still in line" % customers.size(), 14, UI.MUTED))
	var portrait := ColorRect.new()
	portrait.color = current.color
	portrait.custom_minimum_size = Vector2(80, 80)
	portrait.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_left.add_child(portrait)
	_left.add_child(UI.label(current.name, 24, UI.GOLD))
	_left.add_child(UI.label("%s, going on a %s" % [current.title, current.kind], 16, UI.MUTED))
	for line in current.lines:
		_left.add_child(UI.label("\"%s\"" % line, 17, Color.WHITE, true))
	if extra != "":
		_left.add_child(UI.label(extra, 17, UI.ACCENT, true))


## Compare a recommendation to what the customer needs (one item per need).
func evaluate(customer: Dictionary, rec: Array) -> Dictionary:
	var needs: Array = customer.needs.duplicate()
	var matched: Array = []
	var extras: Array = []
	for it in rec:
		if needs.has(it.category):
			needs.erase(it.category)
			matched.append(it)
		else:
			extras.append(it)
	var verdict := "exact"
	if rec.is_empty():
		verdict = "empty"
	elif matched.is_empty():
		verdict = "none"
	elif not extras.is_empty() or not needs.is_empty():
		verdict = "partial"
	return {"verdict": verdict, "matched": matched, "extras": extras, "missing": needs}


func recommend_selected() -> void:
	if not haggle_offer.is_empty():
		return
	var rec: Array = grid.selected_items()
	var ev := evaluate(current, rec)
	match ev.verdict:
		"empty":
			_note.text = "Click items on the table to recommend them first."
		"exact":
			sell(ev.matched, 1.0, "Perfect! Just what I needed.")
		"none":
			_note.text = "%s: \"None of this is what I asked for.\" They wander off." % current.name
			next_customer()
		"partial":
			if rng.randf() < current.patience:
				var total := 0
				for it in ev.matched:
					total += int(round(Game.price_for(it, current, grid.adjacency_bonus(it)) * HAGGLE_RATE))
				haggle_offer = {"items": ev.matched, "price": total}
				var why := "That's not quite right." if ev.extras.size() > 0 else "That's only part of what I need."
				_show_customer("\"%s I'll give you %d coin for the %s, take it or leave it.\"" % [why, total, ", ".join(ev.matched.map(func(it): return ItemDB.repaired_name(it)))])
				UI.clear(_below)
				_below.add_child(UI.button("Accept %d" % total, accept_haggle, 20))
				_below.add_child(UI.button("Refuse", refuse_haggle))
			else:
				_note.text = "%s: \"Ugh, forget it.\" They take their business elsewhere." % current.name
				next_customer()


func accept_haggle() -> void:
	var offer := haggle_offer
	haggle_offer = {}
	sell(offer.items, HAGGLE_RATE, "Pleasure doing business. Mostly.")


func refuse_haggle() -> void:
	haggle_offer = {}
	_note.text = "%s shrugs and leaves." % current.name
	next_customer()


func turn_away() -> void:
	_note.text = "You shoo %s away. Politely." % current.name
	next_customer()


## Try to sell items. Savvy customers may spot sabotage and call it out.
func sell(items: Array, rate: float, happy_line: String) -> void:
	for it in items:
		if it.sabotaged and rng.randf() < current.savvy:
			Game.add_suspicion(Game.SUSPICION_PER_CATCH)
			_note.text = "%s: \"This %s has been tampered with! SCOUNDREL!\" They storm off shouting. (Suspicion +%d)" % [current.name, ItemDB.repaired_name(it), int(Game.SUSPICION_PER_CATCH)]
			sales_log.append({"customer": current.name, "caught": true})
			if Game.is_run_out_of_town():
				_run_out_of_town()
				return
			next_customer()
			return
	var total := 0
	for it in items:
		total += int(round(Game.price_for(it, current, grid.adjacency_bonus(it)) * rate))
	for it in items:
		grid.remove_item(it)
		Game.remove_item(it)
	Game.add_coin(total, "sales")
	Game.record_sale(current, items)
	sales_log.append({"customer": current.name, "coin": total})
	_note.text = "%s: \"%s\" (+%d coin)" % [current.name, happy_line, total]
	next_customer()


func _run_out_of_town() -> void:
	UI.clear(_below)
	var v := UI.modal(self, 560)
	v.add_child(UI.label("Run out of town!", 30, UI.DANGER))
	v.add_child(UI.label("An angry mob with pitchforks (and one confused goose) chases you out of %s. Your disguise is ruined." % MARKET_NAME, 18, Color.WHITE, true))
	v.add_child(UI.button("Flee", func(): finished.emit(), 20))


# --- Shopping --------------------------------------------------------------

func enter_shop() -> void:
	stage = Stage.SHOP
	grid.selected_uids.clear()
	_title.text = "%s: shopping" % MARKET_NAME
	UI.clear(_below)
	_below.add_child(UI.button("Back to the World Map  >", func(): finished.emit(), 20))
	refresh_shop()


func refresh_shop() -> void:
	UI.clear(_left)
	_left.add_child(UI.label("Madame Mopsworth's Sundries", 22, UI.GOLD))
	_left.add_child(UI.label("\"Ooh, a customer with ACTUAL coin.\"", 16, UI.MUTED, true))
	for id in Game.UPGRADES:
		var u: Dictionary = Game.UPGRADES[id]
		var p := UI.panel(UI.PANEL_LIGHT, 10)
		var v := UI.vbox(4)
		p.add_child(v)
		v.add_child(UI.label("%s  (%d coin)" % [u.name, u.cost], 18))
		v.add_child(UI.label(u.desc, 14, UI.MUTED, true))
		if Game.upgrades.get(id, false):
			v.add_child(UI.label("Owned", 14, UI.ACCENT))
		else:
			var b := UI.button("Buy", func(): _buy(id), 16)
			b.disabled = Game.coin < u.cost
			v.add_child(b)
		_left.add_child(p)
	var unsold: int = grid.placed.size()
	if unsold > 0:
		_left.add_child(UI.label("%d unsold item(s) go back in your sack for tomorrow." % unsold, 14, UI.MUTED, true))


func _buy(id: String) -> void:
	if Game.buy_upgrade(id):
		_note.text = "Bought the %s!" % Game.UPGRADES[id].name
	refresh_shop()
