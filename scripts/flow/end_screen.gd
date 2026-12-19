extends Control
## Victory or game over.

signal restart

const UI = preload("res://scripts/ui/ui.gd")

var title := ""
var body := ""
var good := true


func _ready() -> void:
	UI.fill_screen(self)
	UI.background(self)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var v := UI.vbox(16)
	v.custom_minimum_size.x = 700
	center.add_child(v)
	v.add_child(UI.label(title, 48, UI.ACCENT if good else UI.DANGER))
	v.add_child(UI.label(body, 20, Color.WHITE, true))
	v.add_child(UI.label("Days worked: %d   Reputation: %d" % [Game.day, Game.reputation], 18, UI.MUTED))
	v.add_child(UI.button("Play again", func(): restart.emit(), 22))
