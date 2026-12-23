extends Node
## Runs the game flow around the World Map hub:
##   Map -> Dungeon -> Workshop -> Map
##   Map -> Market -> Map
##   Map -> Workshop -> Map
##   Map -> Custom dungeon -> Map
## A new game opens with the story card and the tutorial, then the World Map.

const TitleScript = preload("res://scripts/flow/title_screen.gd")
const MapScript = preload("res://scripts/world/world_map.gd")
const DungeonScript = preload("res://scripts/dungeon/dungeon.gd")
const WorkshopScript = preload("res://scripts/workshop/workshop.gd")
const MarketScript = preload("res://scripts/market/market.gd")
const EndScript = preload("res://scripts/flow/end_screen.gd")
const IntroScript = preload("res://scripts/flow/intro_story.gd")
const TutorialScript = preload("res://scripts/tutorial/tutorial.gd")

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
	t.skip_tutorial_pressed.connect(skip_tutorial)
	_swap(t)


func start_game() -> void:
	Game.new_game()
	var intro := IntroScript.new()
	intro.finished.connect(start_tutorial)
	_swap(intro)


func start_tutorial(hero_name: String) -> void:
	Game.hero_name = hero_name
	var t := TutorialScript.new()
	t.setup_tutorial(hero_name)
	t.finished.connect(func(_result): show_map())
	_swap(t)


## Testing shortcut: straight to the World Map. Remove once the tutorial settles.
func skip_tutorial() -> void:
	Game.new_game()
	show_map()


func show_map(select := "") -> void:
	if _check_game_over():
		return
	var m := MapScript.new()
	m.dungeon_chosen.connect(start_dungeon)
	m.market_chosen.connect(start_market)
	m.workshop_chosen.connect(start_workshop)
	m.custom_chosen.connect(start_custom_dungeon)
	_swap(m)
	if select != "":
		m.select(select)


func start_dungeon(dg: Dictionary) -> void:
	Game.take_dungeon_job(dg)
	var d := DungeonScript.new()
	d.setup(dg)
	d.finished.connect(func(_result): start_workshop())
	_swap(d)


## Practice in a dungeon of the player's own design. Free: no day, no pay.
func start_custom_dungeon() -> void:
	var d := DungeonScript.new()
	d.setup({"name": "Custom Dungeon", "overlord": "You", "mob": "Gremlin", "custom": Game.custom_dungeon.duplicate(true)})
	d.finished.connect(func(_result): show_map("custom"))
	_swap(d)


func start_workshop() -> void:
	var w := WorkshopScript.new()
	w.finished.connect(show_map)
	_swap(w)


func start_market() -> void:
	Game.pass_day()
	var m := MarketScript.new()
	m.finished.connect(show_map)
	_swap(m)


func _check_game_over() -> bool:
	if Game.is_run_out_of_town():
		show_end(false, "Run out of town", "Word spread about your 'creative' stitching. You'll need a much better disguise than Groucho glasses now.")
		return true
	if Game.is_victory():
		show_end(true, "Debt paid!", "%s grudgingly tears up your contract. You are a free goblin, with a very particular set of cleaning skills." % Game.OVERLORD)
		return true
	if Game.is_deadline_missed():
		show_end(false, "Out of time", "%s has run out of patience. You are now the dungeon's newest decorative doorstop." % Game.OVERLORD)
		return true
	return false


func show_end(good: bool, title: String, body: String) -> void:
	var e := EndScript.new()
	e.good = good
	e.title = title
	e.body = body
	e.restart.connect(show_title)
	_swap(e)
