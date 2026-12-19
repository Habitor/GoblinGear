extends Node
## Runs the day loop: Dungeon -> Workshop -> Market -> Summary -> next day.

const TitleScript = preload("res://scripts/flow/title_screen.gd")
const DungeonScript = preload("res://scripts/dungeon/dungeon.gd")
const WorkshopScript = preload("res://scripts/workshop/workshop.gd")
const MarketScript = preload("res://scripts/market/market.gd")
const SummaryScript = preload("res://scripts/flow/day_summary.gd")
const EndScript = preload("res://scripts/flow/end_screen.gd")

var current: Node


func _ready() -> void:
	show_title()


func _swap(node: Node) -> void:
	if current != null:
		current.queue_free()
	current = node
	add_child(node)


func show_title() -> void:
	var t := TitleScript.new()
	t.start_pressed.connect(start_game)
	_swap(t)


func start_game() -> void:
	Game.new_game()
	start_dungeon()


func start_dungeon() -> void:
	var d := DungeonScript.new()
	d.finished.connect(func(_result): start_workshop())
	_swap(d)


func start_workshop() -> void:
	var w := WorkshopScript.new()
	w.finished.connect(start_market)
	_swap(w)


func start_market() -> void:
	var m := MarketScript.new()
	m.finished.connect(_after_market)
	_swap(m)


func _after_market() -> void:
	if Game.is_run_out_of_town():
		show_end(false, "Run out of town", "Word spread about your 'creative' stitching. You'll need a much better disguise than Groucho glasses now.")
		return
	var s := SummaryScript.new()
	s.next_day.connect(_after_summary)
	_swap(s)


func _after_summary() -> void:
	if Game.is_victory():
		show_end(true, "Debt paid!", "%s grudgingly tears up your contract. You are a free goblin, with a very particular set of cleaning skills." % Game.OVERLORD)
		return
	if Game.is_deadline_missed():
		show_end(false, "Out of time", "%s has run out of patience. You are now the dungeon's newest decorative doorstop." % Game.OVERLORD)
		return
	Game.advance_day()
	start_dungeon()


func show_end(good: bool, title: String, body: String) -> void:
	var e := EndScript.new()
	e.good = good
	e.title = title
	e.body = body
	e.restart.connect(show_title)
	_swap(e)
