extends Control
## End-of-day summary: the ledger, news of adventurers, paying the overlord.

signal next_day
signal restart

const UI = preload("res://scripts/ui/ui.gd")

var _box: VBoxContainer
var _coin: Label
var _debt: Label


func _ready() -> void:
	UI.fill_screen(self)
	UI.background(self, Color(0.1, 0.09, 0.13))
	Game.resolve_adventures()
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var card := UI.panel(UI.PANEL, 24)
	card.custom_minimum_size.x = 820
	center.add_child(card)
	_box = UI.vbox(10)
	card.add_child(_box)
	_build()


func _build() -> void:
	var l: Dictionary = Game.ledger
	_box.add_child(UI.label("End of day %d" % Game.day, 32, UI.GOLD))
	_box.add_child(UI.label("Cleaning pay %d   |   Scrap %d   |   Sales %d   |   Spent %d" % [l.cleaning, l.scrap, l.sales, l.spent], 18))
	_box.add_child(UI.label("Suspicion %d / %d (cools off by %d overnight)" % [int(Game.suspicion), int(Game.SUSPICION_LIMIT), int(Game.SUSPICION_DECAY)], 16, UI.DANGER if Game.suspicion > 50 else UI.MUTED))
	_box.add_child(UI.label("Town gossip", 20, UI.ACCENT))
	if Game.news.is_empty():
		_box.add_child(UI.label("Nobody bought anything today, so nobody has anything to say about you.", 16, UI.MUTED, true))
	for n in Game.news:
		_box.add_child(UI.label("- " + n, 16, Color.WHITE, true))
	_box.add_child(HSeparator.new())
	_coin = UI.label("", 20, UI.GOLD)
	_debt = UI.label("", 20, UI.DANGER)
	_box.add_child(_coin)
	_box.add_child(_debt)
	var pay := UI.hbox(10)
	pay.add_child(UI.button("Pay 25", func(): _pay(25)))
	pay.add_child(UI.button("Pay 100", func(): _pay(100)))
	pay.add_child(UI.button("Pay everything", func(): _pay(Game.coin)))
	_box.add_child(pay)
	_box.add_child(UI.label("Coin you keep can buy upgrades at the market, but %s wants paying by day %d." % [Game.OVERLORD, Game.DEADLINE_DAY], 14, UI.MUTED, true))
	_box.add_child(UI.button("Sleep  >", _sleep, 22))
	_refresh()


func _refresh() -> void:
	_coin.text = "Coin in your sack: %d" % Game.coin
	_debt.text = "Still owed to Grimbald: %d  (deadline: day %d)" % [Game.debt, Game.DEADLINE_DAY]


func _pay(amount: int) -> void:
	Game.pay_debt(amount)
	_refresh()


func _sleep() -> void:
	next_day.emit()
