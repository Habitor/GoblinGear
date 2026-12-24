extends Node
## Dev helper: renders screens and saves PNGs to the folder in the SHOT_DIR
## environment variable. Needs a display (not --headless), for example:
##   SHOT_DIR=/tmp/shots xvfb-run godot --path . res://tests/screenshots.tscn

const DungeonScript = preload("res://scripts/dungeon/dungeon.gd")
const MapScript = preload("res://scripts/world/world_map.gd")
const MenuScript = preload("res://scripts/flow/main_menu.gd")

var dir := ""


func _ready() -> void:
	dir = OS.get_environment("SHOT_DIR")
	if dir == "":
		dir = "user://shots"
	DirAccess.make_dir_recursive_absolute(dir)
	Game.new_game(5)
	var menu := MenuScript.new()
	add_child(menu)
	await _frames(3)
	await _save("0_main_menu")
	menu.show_options(true)
	await _frames(3)
	await _save("0_options")
	menu.queue_free()
	var m := MapScript.new()
	add_child(m)
	await _frames(3)
	await _save("1_map")
	m.select("dungeon:2")
	await _frames(3)
	await _save("2_map_dungeon")
	Game.custom_dungeon = {"public_rooms": 9, "features": ["blood", "corpses", "breakable_pots", "head_golf", "rats", "furniture", "flamethrowers", "sentient_mold", "unbound_spirits"]}
	m.select("custom")
	await _frames(3)
	await _save("2_map_custom")
	m.queue_free()
	await _new_features()

	var all := ["tripwires", "runes", "pit_trap", "torches", "sleep_darts", "slimes", "mobs", "animated_armor", "spilled_treasure", "gluttony_demon", "breakable_pots", "head_golf", "rats", "furniture", "flamethrowers", "sentient_mold", "unbound_spirits"]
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


## A custom dungeon with only the newest features, one shot per feature.
func _new_features() -> void:
	var d := DungeonScript.new()
	d.setup({"name": "Custom Dungeon", "overlord": "You", "mob": "Gremlin", "custom": Game.custom_dungeon}, 77)
	add_child(d)
	await _frames(3)
	await _save("2_custom_intro")
	d._start()
	d.running = false  # hold still for the camera
	for f in d.features.duplicate():
		var file: String = f.get_script().resource_path.get_file().get_basename()
		if file == "puddle" and f.kind == "mold":
			file = "mold"
		elif file == "monster":
			file = f.kind
		elif not file in ["pot", "golf_head", "furniture", "flamethrower", "spirit", "totem", "rat_cage"]:
			continue
		if FileAccess.file_exists(dir.path_join("new_%s.png" % file)):
			continue
		d.player.position = f.anchor() + Vector2(-30, 12)
		if file == "golf_head":
			f.power = 0.6
		if file == "flamethrower":
			while not f.is_lit(1):
				f.clock += 0.05
		if file == "rat":
			var cage = d.CageScript.new()
			d._spawn(cage, f.position + Vector2(60, 0))
		d._update_hud()
		await _frames(4)
		await _save("new_%s" % file)
	d.cheer("HEAD IN THE HOLE! 4 strokes\nThe crowd goes mild!")
	await _frames(2)
	await _save("new_cheer")
	d.queue_free()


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
