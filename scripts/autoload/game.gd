extends Node
## Global run state for one playthrough (autoloaded as "Game").
##
## Time structure: each day is one full loop (Dungeon -> Workshop -> Market).
## The goblin owes Overlord Grimbald DEBT_TOTAL coin and has until
## DEADLINE_DAY to pay it off. Suspicion rises when customers catch
## sabotaged gear; at 100 the goblin is run out of town.

signal coin_changed(value: int)
signal suspicion_changed(value: float)

const ItemDB = preload("res://scripts/data/item_db.gd")

const DEBT_TOTAL := 600
const DEADLINE_DAY := 7
const OVERLORD := "Overlord Grimbald the Moderately Terrible"
const SUSPICION_LIMIT := 100.0
const SUSPICION_DECAY := 10.0
const SUSPICION_PER_CATCH := 30.0

const UPGRADES := {
	"mop": {"name": "Industrial Mop", "cost": 60, "desc": "Scrub messes 60% faster."},
	"needle": {"name": "Silver Needle", "cost": 50, "desc": "Wider stitching tolerance and +3s in sewing."},
	"table": {"name": "Folding Table Extension", "cost": 70, "desc": "Display grid grows from 6x4 to 7x5."},
}

var day := 1
var coin := 0
var debt := DEBT_TOTAL
var suspicion := 0.0
var reputation := 0
var inventory: Array = []
var upgrades := {}
var stations: Array = ["sew"]
## Adventurers who fell; their bodies (and gear) show up in the next dungeon.
var fallen: Array = []
## Customers who bought something today, resolved at end of day.
var buyers_today: Array = []
var news: Array = []
var ledger := {}
var rng := RandomNumberGenerator.new()
var _uid := 0


func _ready() -> void:
	_setup_input()
	new_game()


func new_game(seed_value: int = -1) -> void:
	if seed_value >= 0:
		rng.seed = seed_value
	else:
		rng.randomize()
	day = 1
	coin = 0
	debt = DEBT_TOTAL
	suspicion = 0.0
	reputation = 0
	inventory.clear()
	fallen.clear()
	buyers_today.clear()
	news.clear()
	upgrades = {"mop": false, "needle": false, "table": false}
	stations = ["sew"]
	_uid = 0
	reset_ledger()


func reset_ledger() -> void:
	ledger = {"cleaning": 0, "scrap": 0, "sales": 0, "spent": 0, "debt_paid": 0}


# --- Items -----------------------------------------------------------------

func make_item(id: String, origin: String = "") -> Dictionary:
	var def := ItemDB.get_def(id)
	_uid += 1
	return {
		"uid": _uid,
		"id": id,
		"name": def.name,
		"category": def.category,
		"set": def.set,
		"shape": def.shape,
		"value": def.value,
		"repair": def.repair,
		"state": "broken",
		"quality": 0.0,
		"sabotaged": false,
		"origin": origin,
	}


func add_item(item: Dictionary) -> void:
	inventory.append(item)


func remove_item(item: Dictionary) -> void:
	for i in inventory.size():
		if inventory[i].uid == item.uid:
			inventory.remove_at(i)
			return


func items_in_state(state: String) -> Array:
	return inventory.filter(func(it): return it.state == state)


func scrap_item(item: Dictionary) -> int:
	var amount := ItemDB.scrap_value(item)
	remove_item(item)
	add_coin(amount, "scrap")
	return amount


# --- Money -----------------------------------------------------------------

func add_coin(amount: int, source: String) -> void:
	coin += amount
	if ledger.has(source):
		ledger[source] += amount
	coin_changed.emit(coin)


func spend(amount: int) -> bool:
	if amount > coin:
		return false
	coin -= amount
	ledger.spent += amount
	coin_changed.emit(coin)
	return true


func pay_debt(amount: int) -> int:
	var paid := mini(mini(amount, coin), debt)
	coin -= paid
	debt -= paid
	ledger.debt_paid += paid
	coin_changed.emit(coin)
	return paid


func buy_upgrade(id: String) -> bool:
	if upgrades.get(id, true):
		return false
	if not spend(UPGRADES[id].cost):
		return false
	upgrades[id] = true
	return true


# --- Suspicion -------------------------------------------------------------

func add_suspicion(amount: float) -> void:
	suspicion = clampf(suspicion + amount, 0.0, SUSPICION_LIMIT)
	suspicion_changed.emit(suspicion)


func is_run_out_of_town() -> bool:
	return suspicion >= SUSPICION_LIMIT


# --- Pricing ---------------------------------------------------------------

## What a customer pays for an item. Quest-goers care more about quality.
func price_for(item: Dictionary, customer: Dictionary, adjacency_bonus: float) -> int:
	var q: float = item.quality
	var quality_mult := (0.3 + q * 1.0) if customer.kind == "Quest" else (0.5 + q * 0.6)
	return maxi(1, int(round(item.value * quality_mult * (1.0 + adjacency_bonus) * customer.wealth)))


# --- Day flow --------------------------------------------------------------

func record_sale(customer: Dictionary, items: Array) -> void:
	buyers_today.append({"customer": customer, "items": items.duplicate(true)})


## Rolls whether today's buyers survive. Fallen buyers drop their gear in the
## next dungeon, which is the payoff for sabotage.
func resolve_adventures() -> void:
	news.clear()
	for b in buyers_today:
		var c: Dictionary = b.customer
		var items: Array = b.items
		var chance := 0.15 if c.kind == "Quest" else 0.3
		var avg_q := 0.0
		var any_sabotage := false
		for it in items:
			avg_q += it.quality
			any_sabotage = any_sabotage or it.sabotaged
		avg_q /= maxf(1.0, items.size())
		chance += (1.0 - avg_q) * 0.2
		if any_sabotage:
			chance += 0.55
		chance = clampf(chance, 0.0, 0.95)
		if rng.randf() < chance:
			fallen.append({"name": c.name, "title": c.title, "wealth": c.wealth, "items": items})
			var cause := "a strap that 'mysteriously' snapped" if any_sabotage else "an unfortunate encounter with a mimic"
			news.append("%s the %s never came back from their %s. Something about %s. Their gear might turn up in a dungeon soon..." % [c.name, c.title, c.kind.to_lower(), cause])
		else:
			reputation += 1
			news.append("%s the %s returned from their %s and told everyone about your stall. (+1 reputation)" % [c.name, c.title, c.kind.to_lower()])
	buyers_today.clear()


func advance_day() -> void:
	day += 1
	suspicion = maxf(0.0, suspicion - SUSPICION_DECAY)
	reset_ledger()


func is_victory() -> bool:
	return debt <= 0


func is_deadline_missed() -> bool:
	return debt > 0 and day >= DEADLINE_DAY


func customers_per_day() -> int:
	return mini(4 + reputation / 2, 7)


# --- Input -----------------------------------------------------------------

func _setup_input() -> void:
	_bind("move_up", [KEY_W, KEY_UP])
	_bind("move_down", [KEY_S, KEY_DOWN])
	_bind("move_left", [KEY_A, KEY_LEFT])
	_bind("move_right", [KEY_D, KEY_RIGHT])
	_bind("scrub", [KEY_SPACE])
	_bind("interact", [KEY_E])
	_bind("rotate", [KEY_R])


func _bind(action: String, keys: Array) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		InputMap.action_add_event(action, ev)
