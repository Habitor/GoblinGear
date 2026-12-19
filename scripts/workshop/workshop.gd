extends Control
## Phase 2: Gear Repairs.
##
## Go through the broken loot: sew it back together, scrap it, or (once it is
## mended) quietly sabotage it so the next owner is more likely to fall.

signal finished

const ItemDB = preload("res://scripts/data/item_db.gd")
const UI = preload("res://scripts/ui/ui.gd")
const SewingScript = preload("res://scripts/workshop/sewing_minigame.gd")

var _list: VBoxContainer
var _coin: Label
var _note: Label
var _minigame: Control = null


func _ready() -> void:
	UI.fill_screen(self)
	UI.background(self, Color(0.14, 0.11, 0.1))
	var root := UI.vbox(12)
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.offset_left = 32
	root.offset_top = 24
	root.offset_right = -32
	root.offset_bottom = -24
	add_child(root)

	var header := UI.hbox(24)
	header.add_child(UI.label("The Workshop (a cave with a stool)", 30, UI.GOLD))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)
	_coin = UI.label("", 22, UI.GOLD)
	header.add_child(_coin)
	root.add_child(header)
	root.add_child(UI.label("Sew torn gear to sell it. Anything you can't fix goes for scrap. Mended gear can be sabotaged: doomed buyers drop their gear in your next dungeon, but savvy shoppers may notice.", 16, UI.MUTED, true))
	_note = UI.label("", 18, UI.ACCENT)
	root.add_child(_note)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	_list = UI.vbox(6)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)

	var footer := UI.hbox(12)
	footer.add_child(UI.button("Scrap everything still broken", _scrap_all_broken, 18))
	var spacer2 := Control.new()
	spacer2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(spacer2)
	footer.add_child(UI.button("Put on disguise and go to market  >", _done, 20))
	root.add_child(footer)
	refresh()


func refresh() -> void:
	_coin.text = "Coin %d   |   Owed to Grimbald %d" % [Game.coin, Game.debt]
	UI.clear(_list)
	if Game.inventory.is_empty():
		_list.add_child(UI.label("Nothing on the workbench. Off to market!", 18, UI.MUTED))
		return
	for item in Game.inventory:
		_list.add_child(_row(item))


func _row(item: Dictionary) -> Control:
	var p := UI.panel(UI.PANEL, 8)
	var h := UI.hbox(12)
	p.add_child(h)
	var swatch := ColorRect.new()
	swatch.color = ItemDB.color_for(item)
	swatch.custom_minimum_size = Vector2(18 * item.shape.x, 18 * item.shape.y)
	swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(swatch)
	var info := UI.vbox(2)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_child(UI.label(ItemDB.display_name(item), 18))
	var detail := "%s  |  %dx%d  |  base %d" % [ItemDB.CATEGORY_LABELS[item.category], item.shape.x, item.shape.y, item.value]
	if item.state == "repaired":
		detail += "  |  %s (%d%%)" % [ItemDB.quality_name(item.quality), int(item.quality * 100)]
		if item.sabotaged:
			detail += "  |  SABOTAGED"
	else:
		detail += "  |  needs %s" % ItemDB.STATION_LABELS.get(item.repair, item.repair)
	info.add_child(UI.label(detail, 14, UI.DANGER if item.sabotaged else UI.MUTED))
	h.add_child(info)

	if item.state == "broken":
		if ItemDB.can_repair(item, Game.stations):
			h.add_child(UI.button("Sew it", func(): start_sewing(item)))
		else:
			var locked := UI.button("Can't repair yet", func(): pass)
			locked.disabled = true
			h.add_child(locked)
	elif item.state == "repaired" and not item.sabotaged:
		h.add_child(UI.button("Sabotage", func(): sabotage(item)))
	h.add_child(UI.button("Scrap (+%d)" % ItemDB.scrap_value(item), func(): scrap(item)))
	return p


func start_sewing(item: Dictionary) -> void:
	if _minigame != null:
		return
	_minigame = SewingScript.new()
	_minigame.setup(item, Game.rng.randi())
	_minigame.finished.connect(func(score): _on_sewn(item, score))
	add_child(_minigame)


func _on_sewn(item: Dictionary, score: float) -> void:
	if _minigame != null:
		_minigame.queue_free()
		_minigame = null
	apply_repair(item, score)


func apply_repair(item: Dictionary, score: float) -> void:
	if score < SewingScript.FAIL_SCORE:
		var amount := Game.scrap_item(item)
		_note.text = "The %s is ruined. Scrapped for %d coin." % [item.name, amount]
	else:
		item.state = "repaired"
		item.quality = score
		_note.text = "Mended: %s (%s)." % [ItemDB.repaired_name(item), ItemDB.quality_name(score)]
	refresh()


func sabotage(item: Dictionary) -> void:
	item.sabotaged = true
	_note.text = "You snip a strap and tuck the loose ends back in. %s looks just as good as before. Heh heh." % ItemDB.repaired_name(item)
	refresh()


func scrap(item: Dictionary) -> void:
	var amount := Game.scrap_item(item)
	_note.text = "Scrapped %s for %d coin." % [ItemDB.display_name(item), amount]
	refresh()


func _scrap_all_broken() -> void:
	var total := 0
	for item in Game.items_in_state("broken"):
		total += Game.scrap_item(item)
	_note.text = "Scrapped the leftovers for %d coin." % total
	refresh()


func _done() -> void:
	finished.emit()
