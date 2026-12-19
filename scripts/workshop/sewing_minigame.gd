extends Control
## Sewing repair minigame (Cooking Mama style).
##
## A tear runs across the fabric. Hold the left mouse button and trace along it
## to place stitches. Score blends coverage (how much of the tear you stitched),
## accuracy (how much of your dragging stayed on the line) and speed.
## Below FAIL_SCORE the item is ruined.

signal finished(score: float)

const UI = preload("res://scripts/ui/ui.gd")

const FAIL_SCORE := 0.35
const STITCH_SPACING := 16.0

var item: Dictionary
var fabric_rect := Rect2(240, 170, 800, 380)
var path := PackedVector2Array()
var stitch_points: Array = []  # [{pos, done}]
var tolerance := 16.0
var time_limit := 12.0
var time_left := 12.0
var dragging := false
var on_samples := 0
var off_samples := 0
var started := false
var ended := false
var last_mouse := Vector2.ZERO
var result_score := 0.0
var rng := RandomNumberGenerator.new()

var _status: Label
var _result_box: VBoxContainer


func setup(p_item: Dictionary, seed_value: int) -> void:
	item = p_item
	rng.seed = seed_value
	if Game.upgrades.get("needle", false):
		tolerance = 24.0
		time_limit += 3.0
	# Bigger items have longer, wigglier tears.
	var segs: int = 3 + item.shape.x + item.shape.y
	time_limit += item.shape.x + item.shape.y - 2
	time_left = time_limit
	var x0 := fabric_rect.position.x + 70
	var x1 := fabric_rect.end.x - 70
	var cy := fabric_rect.get_center().y
	path.clear()
	for i in segs + 1:
		var t: float = float(i) / segs
		var y := cy + rng.randf_range(-120, 120) * (0.4 if i == 0 or i == segs else 1.0)
		path.append(Vector2(lerpf(x0, x1, t), y))
	_build_stitch_points()


func _build_stitch_points() -> void:
	stitch_points.clear()
	for i in path.size() - 1:
		var a := path[i]
		var b := path[i + 1]
		var n := maxi(1, int(a.distance_to(b) / STITCH_SPACING))
		for k in n:
			stitch_points.append({"pos": a.lerp(b, float(k) / n), "done": false})
	stitch_points.append({"pos": path[path.size() - 1], "done": false})


func _ready() -> void:
	UI.fill_screen(self)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var title := UI.label("Sewing: %s" % item.name, 28, UI.GOLD)
	title.position = Vector2(240, 40)
	add_child(title)
	var how := UI.label("Hold the left mouse button and trace the tear from the green end to the red end. Stay on the line!", 18, UI.MUTED)
	how.position = Vector2(240, 84)
	add_child(how)
	_status = UI.label("", 20)
	_status.position = Vector2(240, 120)
	add_child(_status)


func _process(delta: float) -> void:
	if started and not ended:
		time_left -= delta
		if time_left <= 0.0:
			time_left = 0.0
			finish()
	if _status != null and not ended:
		_status.text = "Time %.1f   Stitched %d%%" % [time_left, int(coverage() * 100)]
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if ended:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		dragging = event.pressed
		if dragging:
			last_mouse = event.position
			trace_to(event.position)
	elif event is InputEventMouseMotion and dragging:
		# Sample along the motion so fast swipes still count.
		var steps := maxi(1, int(last_mouse.distance_to(event.position) / 4.0))
		for i in steps:
			trace_to(last_mouse.lerp(event.position, float(i + 1) / steps))
		last_mouse = event.position


## Process the needle being at `p` while the button is held.
func trace_to(p: Vector2) -> void:
	if ended:
		return
	started = true
	var d := distance_to_path(p)
	if d <= tolerance:
		on_samples += 1
	else:
		off_samples += 1
	for s in stitch_points:
		if not s.done and s.pos.distance_to(p) <= tolerance:
			s.done = true
	if coverage() >= 1.0:
		finish()


func distance_to_path(p: Vector2) -> float:
	var best := INF
	for i in path.size() - 1:
		var q := Geometry2D.get_closest_point_to_segment(p, path[i], path[i + 1])
		best = minf(best, p.distance_to(q))
	return best


func coverage() -> float:
	if stitch_points.is_empty():
		return 0.0
	var n := 0
	for s in stitch_points:
		if s.done:
			n += 1
	return float(n) / stitch_points.size()


func accuracy() -> float:
	var total := on_samples + off_samples
	return 1.0 if total == 0 else float(on_samples) / total


func compute_score() -> float:
	# Coverage is squared so a half-finished seam can't pass as decent work.
	var cov := coverage()
	var speed := time_left / time_limit
	return clampf(cov * cov * (0.6 + 0.4 * accuracy()) + 0.1 * speed * cov, 0.0, 1.0)


func finish() -> void:
	if ended:
		return
	ended = true
	dragging = false
	result_score = compute_score()
	_show_result()


func _show_result() -> void:
	var v := UI.modal(self, 520)
	var failed := result_score < FAIL_SCORE
	if failed:
		v.add_child(UI.label("Disaster!", 30, UI.DANGER))
		v.add_child(UI.label("You sewed it to your own sleeve. It's only good for scrap now.", 18, Color.WHITE, true))
	else:
		var tier := preload("res://scripts/data/item_db.gd").quality_name(result_score)
		v.add_child(UI.label("%s repair!" % tier, 30, UI.GOLD))
	v.add_child(UI.label("Coverage %d%%   Accuracy %d%%   Time left %.1fs" % [int(coverage() * 100), int(accuracy() * 100), time_left], 16, UI.MUTED))
	v.add_child(UI.label("Quality %d%%" % int(result_score * 100), 22))
	v.add_child(UI.button("Continue", func(): finished.emit(result_score), 20))


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.1, 0.08, 0.12, 0.96))
	var col: Color = preload("res://scripts/data/item_db.gd").color_for(item) if not item.is_empty() else Color.GRAY
	draw_rect(fabric_rect, col)
	# Weave texture
	var x := fabric_rect.position.x
	while x < fabric_rect.end.x:
		draw_line(Vector2(x, fabric_rect.position.y), Vector2(x, fabric_rect.end.y), Color(0, 0, 0, 0.08))
		x += 10
	# Tolerance band and tear
	draw_polyline(path, Color(1, 1, 1, 0.08), tolerance * 2.0)
	draw_polyline(path, Color(0.08, 0.05, 0.06), 6)
	draw_circle(path[0], 10, Color(0.3, 0.9, 0.3))
	draw_circle(path[path.size() - 1], 10, Color(0.95, 0.3, 0.3))
	# Stitches
	for s in stitch_points:
		if s.done:
			var p: Vector2 = s.pos
			draw_line(p + Vector2(-6, -6), p + Vector2(6, 6), Color(1, 0.95, 0.8), 2.5)
			draw_line(p + Vector2(-6, 6), p + Vector2(6, -6), Color(1, 0.95, 0.8), 2.5)
	# Timer bar
	var frac := time_left / time_limit
	draw_rect(Rect2(fabric_rect.position.x, fabric_rect.end.y + 20, fabric_rect.size.x, 12), Color(0.2, 0.2, 0.2))
	draw_rect(Rect2(fabric_rect.position.x, fabric_rect.end.y + 20, fabric_rect.size.x * frac, 12), UI.GOLD if frac > 0.3 else UI.DANGER)
	# Needle at the cursor
	if not ended:
		var m := get_local_mouse_position()
		if fabric_rect.grow(40).has_point(m):
			draw_line(m, m + Vector2(18, -18), Color(0.85, 0.85, 0.9), 3)
			draw_circle(m, 3, Color.WHITE)
