extends Node
## Dev helper: renders each phase and saves PNGs to the folder in the
## SHOT_DIR environment variable. Needs a display (not --headless).

const DungeonScript = preload("res://scripts/dungeon/dungeon.gd")
const WorkshopScript = preload("res://scripts/workshop/workshop.gd")
const MarketScript = preload("res://scripts/market/market.gd")
const SummaryScript = preload("res://scripts/flow/day_summary.gd")
const TitleScript = preload("res://scripts/flow/title_screen.gd")

var dir := ""


func _ready() -> void:
	dir = OS.get_environment("SHOT_DIR")
	if dir == "":
		dir = "user://shots"
	DirAccess.make_dir_recursive_absolute(dir)
	Game.new_game(5)
	await _shot(TitleScript.new(), "0_title")

	var d := DungeonScript.new()
	add_child(d)
	await _frames(3)
	await _save("1_dungeon_intro")
	d._start()
	d.player.position = d.tasks[0].position
	for i in 20:
		d.step(1.0 / 30.0, Vector2.ZERO, true, false, false)
	await _frames(3)
	await _save("2_dungeon_play")
	d.finish()
	await _frames(3)
	await _save("3_dungeon_results")
	d.queue_free()

	for id in ["cloak", "boots", "backpack", "gloves", "quiver", "sword"]:
		Game.add_item(Game.make_item(id))
	var w := WorkshopScript.new()
	add_child(w)
	await _frames(3)
	await _save("4_workshop")
	var item = Game.items_in_state("broken").filter(func(it): return it.repair == "sew")[0]
	w.start_sewing(item)
	var mg = w._minigame
	for i in mg.stitch_points.size() * 2 / 3:
		mg.trace_to(mg.stitch_points[i].pos + Vector2(0, 6))
	await _frames(3)
	await _save("5_sewing")
	mg.finish()
	await _frames(3)
	await _save("6_sewing_result")
	w._on_sewn(item, mg.result_score)
	for it in Game.items_in_state("broken"):
		if it.repair == "sew":
			it.state = "repaired"
			it.quality = randf_range(0.5, 1.0)
	w.sabotage(Game.items_in_state("repaired")[0])
	await _frames(3)
	await _save("7_workshop_after")
	w.queue_free()

	var m := MarketScript.new()
	add_child(m)
	await _frames(3)
	m.pick_up(m.unplaced_items()[0])
	m.grid.ghost_cell = Vector2i(2, 1)
	await _frames(3)
	await _save("8_market_prep")
	m.auto_arrange()
	m.enter_sales()
	if m.grid.placed.size() > 0:
		m.grid.toggle_selected(m.grid.placed[0].item)
	await _frames(3)
	await _save("9_market_sales")
	m.enter_shop()
	await _frames(3)
	await _save("10_market_shop")
	m.queue_free()
	Game.buyers_today = []
	await _shot(SummaryScript.new(), "11_summary")
	get_tree().quit()


func _shot(node: Node, name: String) -> void:
	add_child(node)
	await _frames(3)
	await _save(name)
	node.queue_free()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _save(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(dir.path_join(name + ".png"))
	print("saved ", name)
