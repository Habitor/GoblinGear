extends Control
## Title card with the premise and controls.

signal start_pressed
signal skip_tutorial_pressed

const UI = preload("res://scripts/ui/ui.gd")


func _ready() -> void:
	UI.fill_screen(self)
	UI.background(self)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var v := UI.vbox(16)
	v.custom_minimum_size.x = 760
	center.add_child(v)
	v.add_child(UI.label("GOBLIN GEAR", 64, UI.ACCENT))
	v.add_child(UI.label("You are a goblin. You owe %s %d coin. You have until day %d." % [Game.OVERLORD, Game.DEBT_TOTAL, Game.DEADLINE_DAY], 20, Color.WHITE, true))
	v.add_child(UI.label("Pick a job on the World Map: clean up a dungeon the heroes failed, mend the gear they dropped in your Workshop, then put on your cloak and Groucho glasses and sell it back to the next batch of heroes at the market. Sabotaged gear brings them (and their wallets) back to your dungeons. Just don't get caught.", 18, UI.MUTED, true))
	v.add_child(UI.label("Dungeon: WASD move, click to swing the mop, hold click (or Space) to scrub, E interact.   Workshop: trace tears with the mouse.   Market: click to place and recommend, R rotates.", 16, UI.MUTED, true))
	v.add_child(UI.button("Start the job", func(): start_pressed.emit(), 24))
	# Testing shortcut; remove once the tutorial settles.
	v.add_child(UI.button("Skip tutorial", func(): skip_tutorial_pressed.emit(), 16))
