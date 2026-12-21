extends Node
## Dev helper: renders screens and saves PNGs to the folder in the SHOT_DIR
## environment variable. Needs a display (not --headless), for example:
##   SHOT_DIR=/tmp/shots xvfb-run godot --path . res://tests/screenshots.tscn

const DungeonScript = preload("res://scripts/dungeon/dungeon.gd")
const MapScript = preload("res://scripts/world/world_map.gd")
const TitleScript = preload("res://scripts/flow/title_screen.gd")

var dir := ""


func _ready() -> void:
	dir = OS.get_environment("SHOT_DIR")
	if dir == "":
		dir = "user://shots"
	DirAccess.make_dir_recursive_absolute(dir)
	Game.new_game(5)
	await _shot(TitleScript.new(), "0_title")
	var m := MapScript.new()
	add_child(m)
	await _frames(3)
	await _save("1_map")
	m.select("dungeon:2")
	await _frames(3)
	await _save("2_map_dungeon")
	m.queue_free()

	var all := ["tripwires", "runes", "pit_trap", "torches", "sleep_darts", "slimes", "mobs", "animated_armor", "spilled_treasure", "gluttony_demon"]
	var n := 3
	for dg in Game.dungeons:
		var d := DungeonScript.new()
		d.setup(dg, 20 + n, all if dg.size == "large" else [])
		add_child(d)
		await _frames(3)
		await _save("%d_%s_intro" % [n, dg.size])
		d._start()
		# Walk into the nearest public room so there's something to see.
		var pub: Array = d.public_rooms()
		d.player.position = pub[0].rect.get_center()
		for i in 10:
			d.step(1.0 / 30.0, Vector2.ZERO, false, false, false, false)
		await _frames(3)
		await _save("%d_%s_play" % [n, dg.size])
		d.queue_free()
		n += 1
	get_tree().quit()


func _shot(node: Node, name: String) -> void:
	add_child(node)
	await _frames(3)
	await _save(name)
	node.queue_free()


func _frames(k: int) -> void:
	for i in k:
		await get_tree().process_frame


func _save(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(dir.path_join(name + ".png"))
	print("saved ", name)
