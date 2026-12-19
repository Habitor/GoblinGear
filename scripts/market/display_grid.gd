extends Control
## The stall's display grid. Items take up their shape in cells; items of the
## same material set placed next to each other earn a sales bonus.

signal cell_clicked(cell: Vector2i, button: int)

const ItemDB = preload("res://scripts/data/item_db.gd")

const CELL := 76
const BONUS_PER_NEIGHBOR := 0.1
const MAX_BONUS := 0.3

var cols := 6
var rows := 4
## [{item, pos: Vector2i, size: Vector2i}]
var placed: Array = []
var selected_uids: Array = []
var ghost_size := Vector2i.ZERO
var ghost_cell := Vector2i(-1, -1)
var ghost_color := Color.WHITE
var hover_cell := Vector2i(-1, -1)


func configure(p_cols: int, p_rows: int) -> void:
	cols = p_cols
	rows = p_rows
	custom_minimum_size = Vector2(cols * CELL, rows * CELL)
	size = custom_minimum_size


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP


func cell_at(local: Vector2) -> Vector2i:
	var c := Vector2i(int(floor(local.x / CELL)), int(floor(local.y / CELL)))
	if c.x < 0 or c.y < 0 or c.x >= cols or c.y >= rows:
		return Vector2i(-1, -1)
	return c


func can_place(pos: Vector2i, item_size: Vector2i) -> bool:
	if pos.x < 0 or pos.y < 0 or pos.x + item_size.x > cols or pos.y + item_size.y > rows:
		return false
	var r := Rect2i(pos, item_size)
	for p in placed:
		if Rect2i(p.pos, p.size).intersects(r):
			return false
	return true


func place(item: Dictionary, pos: Vector2i, item_size: Vector2i) -> bool:
	if not can_place(pos, item_size):
		return false
	placed.append({"item": item, "pos": pos, "size": item_size})
	queue_redraw()
	return true


## Find the first free spot for an item, trying both orientations.
func auto_place(item: Dictionary) -> bool:
	var shapes: Array = [item.shape]
	if item.shape.x != item.shape.y:
		shapes.append(Vector2i(item.shape.y, item.shape.x))
	for s in shapes:
		for y in rows:
			for x in cols:
				if place(item, Vector2i(x, y), s):
					return true
	return false


func entry_at(cell: Vector2i) -> Dictionary:
	for p in placed:
		if Rect2i(p.pos, p.size).has_point(cell):
			return p
	return {}


func remove_item(item: Dictionary) -> void:
	for i in placed.size():
		if placed[i].item.uid == item.uid:
			placed.remove_at(i)
			break
	selected_uids.erase(item.uid)
	queue_redraw()


func items() -> Array:
	return placed.map(func(p): return p.item)


func _touching(a: Dictionary, b: Dictionary) -> bool:
	var ra := Rect2i(a.pos, a.size)
	var rb := Rect2i(b.pos, b.size)
	# Grow by one cell horizontally or vertically (not diagonally).
	var h := Rect2i(ra.position - Vector2i(1, 0), ra.size + Vector2i(2, 0))
	var v := Rect2i(ra.position - Vector2i(0, 1), ra.size + Vector2i(0, 2))
	return h.intersects(rb) or v.intersects(rb)


func adjacency_bonus(item: Dictionary) -> float:
	var me := {}
	for p in placed:
		if p.item.uid == item.uid:
			me = p
	if me.is_empty():
		return 0.0
	var n := 0
	for p in placed:
		if p.item.uid != item.uid and p.item.set == item.set and _touching(me, p):
			n += 1
	return minf(n * BONUS_PER_NEIGHBOR, MAX_BONUS)


func toggle_selected(item: Dictionary) -> void:
	if selected_uids.has(item.uid):
		selected_uids.erase(item.uid)
	else:
		selected_uids.append(item.uid)
	queue_redraw()


func selected_items() -> Array:
	return items().filter(func(it): return selected_uids.has(it.uid))


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		hover_cell = cell_at(event.position)
		ghost_cell = hover_cell
		queue_redraw()
	elif event is InputEventMouseButton and event.pressed:
		var c := cell_at(event.position)
		if c.x >= 0:
			cell_clicked.emit(c, event.button_index)


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT:
		ghost_cell = Vector2i(-1, -1)
		hover_cell = Vector2i(-1, -1)
		queue_redraw()


func _draw() -> void:
	var font := ThemeDB.fallback_font
	draw_rect(Rect2(-8, -8, cols * CELL + 16, rows * CELL + 16), Color(0.42, 0.28, 0.16))
	for y in rows:
		for x in cols:
			draw_rect(Rect2(x * CELL + 2, y * CELL + 2, CELL - 4, CELL - 4), Color(0.3, 0.2, 0.12))
	for p in placed:
		var r := Rect2(Vector2(p.pos * CELL), Vector2(p.size * CELL)).grow(-5)
		var item: Dictionary = p.item
		draw_rect(r, ItemDB.color_for(item))
		var bonus := adjacency_bonus(item)
		if bonus > 0.0:
			draw_rect(r.grow(2), Color(1, 0.85, 0.3, 0.8), false, 2)
		if selected_uids.has(item.uid):
			draw_rect(r.grow(3), Color(0.4, 1, 0.5), false, 4)
		draw_string(font, r.position + Vector2(6, 18), ItemDB.repaired_name(item), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 8, 12, Color.WHITE)
		draw_string(font, r.position + Vector2(6, 34), ItemDB.CATEGORY_LABELS[item.category], HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 8, 11, Color(1, 1, 1, 0.75))
		draw_string(font, r.position + Vector2(6, r.size.y - 8), ItemDB.quality_stars(item.quality) + ("  +%d%%" % int(bonus * 100) if bonus > 0.0 else ""), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 8, 12, Color(1, 0.9, 0.4))
	if ghost_size != Vector2i.ZERO and ghost_cell.x >= 0:
		var ok := can_place(ghost_cell, ghost_size)
		var gc := Color(0.4, 1, 0.4, 0.4) if ok else Color(1, 0.3, 0.3, 0.4)
		draw_rect(Rect2(Vector2(ghost_cell * CELL), Vector2(ghost_size * CELL)).grow(-4), gc)
