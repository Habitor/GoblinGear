extends Node
## Headless smoke test that plays one full day of the slice by calling into
## each phase directly. Run with:
##   godot --headless --path . res://tests/smoke_test.tscn

const DungeonScript = preload("res://scripts/dungeon/dungeon.gd")
const WorkshopScript = preload("res://scripts/workshop/workshop.gd")
const MarketScript = preload("res://scripts/market/market.gd")
const SummaryScript = preload("res://scripts/flow/day_summary.gd")
const SewingScript = preload("res://scripts/workshop/sewing_minigame.gd")
const ItemDB = preload("res://scripts/data/item_db.gd")
const MainScene = preload("res://scenes/main.tscn")

var failures = 0


func check(cond: bool, what: String) -> void:
	if cond:
		print("  ok   ", what)
	else:
		failures += 1
		print("  FAIL ", what)


func _ready() -> void:
	await get_tree().process_frame
	Game.new_game(42)
	print("== Main scene")
	var main = MainScene.instantiate()
	add_child(main)
	await get_tree().process_frame
	check(main.current != null, "title screen shows")
	main.queue_free()

	Game.new_game(42)
	print("== Dungeon")
	await test_dungeon()
	print("== Workshop")
	await test_workshop()
	print("== Market")
	await test_market()
	print("== Summary and next day")
	await test_next_day()
	print("== Sewing scoring")
	await test_sewing_scores()
	print("")
	print("RESULT: %s (%d failure(s))" % ["PASS" if failures == 0 else "FAIL", failures])
	get_tree().quit(1 if failures > 0 else 0)


func test_dungeon() -> void:
	var d = DungeonScript.new()
	add_child(d)
	await get_tree().process_frame
	d._start()
	check(d.running, "dungeon starts")
	check(not d.is_walkable(Vector2(400, 400)), "void between rooms is not walkable")
	check(_reachable(d), "every room is reachable from the supply closet")
	var before = d.cleanliness().score
	check(before < 0.5, "dungeon starts dirty (%.2f)" % before)

	var dt = 1.0 / 30.0
	var guard = 0
	while not d.ended and guard < 6000:
		guard += 1
		if d.slimes.size() > 0:
			var s: Node2D = d.slimes[0]
			d.player.position = s.position + Vector2(20, 0)
			d.stun = 0.0
			d.bonk_cooldown = 0.0
			d.step(dt, Vector2.ZERO, false, true, false)
			continue
		if d.carried_corpse != null:
			d.player.position = d.chute_pos + Vector2(0, -20)
			d.step(dt, Vector2.ZERO, false, true, false)
			continue
		var target: Node2D = null
		for t in d.tasks:
			if not t.done:
				target = t
				break
		if target == null:
			d.step(dt, Vector2.ZERO, false, false, false)
			continue
		d.player.position = target.position
		d.stun = 0.0
		match target.kind:
			"blood", "puddle":
				d.step(dt, Vector2.ZERO, true, false, false)
			"trap":
				d.step(dt, Vector2.ZERO, false, false, true)
			"corpse":
				d.step(dt, Vector2.ZERO, false, true, false)
			"gear":
				d.step(dt, Vector2.ZERO, false, false, false)
	check(d.ended, "dungeon finishes")
	var c = d.cleanliness()
	check(c.score > 0.99, "everything got cleaned (%.2f)" % c.score)
	check(d.collected.size() >= 6, "collected gear (%d)" % d.collected.size())
	check(Game.coin >= 80, "paid for cleaning (%d)" % Game.coin)
	check(Game.inventory.size() == d.collected.size(), "gear went into inventory")
	d.queue_free()
	await get_tree().process_frame


func _reachable(d) -> bool:
	# Flood fill on a coarse grid from the start position.
	var step = 10
	var start = Vector2i(d.player.position / step)
	var seen = {start: true}
	var queue = [start]
	while not queue.is_empty():
		var p: Vector2i = queue.pop_back()
		for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = p + o
			if not seen.has(n) and d.is_walkable(Vector2(n * step), d.PLAYER_RADIUS):
				seen[n] = true
				queue.append(n)
	for r in d.rooms:
		var c = Vector2i(r.rect.get_center() / step)
		if not seen.has(c):
			print("    unreachable: ", r.name)
			return false
	return true


func test_workshop() -> void:
	# Make sure we have a known set of sewable gear to sell.
	for id in ["cloak", "boots", "backpack", "gloves", "quiver", "bedroll", "sword"]:
		Game.add_item(Game.make_item(id))
	var w = WorkshopScript.new()
	add_child(w)
	await get_tree().process_frame
	var coin_before = Game.coin
	var sewn = 0
	for item in Game.items_in_state("broken"):
		if not ItemDB.can_repair(item, Game.stations):
			continue
		w.start_sewing(item)
		var mg = w._minigame
		await get_tree().process_frame
		for s in mg.stitch_points:
			mg.trace_to(s.pos)
		check(mg.ended, "%s: tracing the whole tear finishes the minigame" % item.name)
		var score: float = mg.result_score
		w._on_sewn(item, score)
		sewn += 1
	check(sewn >= 6, "sewed %d items" % sewn)
	check(Game.items_in_state("repaired").size() >= 6, "repaired items in inventory")
	var good = Game.items_in_state("repaired")
	check(good.all(func(it): return it.quality >= 0.9), "clean traces give Masterwork quality")
	w.sabotage(good[0])
	check(good[0].sabotaged, "sabotage marks the item")
	w._scrap_all_broken()
	check(Game.items_in_state("broken").is_empty(), "unrepairable gear scrapped")
	check(Game.coin > coin_before, "scrap paid out")
	w.queue_free()
	await get_tree().process_frame


func test_market() -> void:
	var m = MarketScript.new()
	add_child(m)
	await get_tree().process_frame
	var to_place = m.unplaced_items().size()
	m.auto_arrange()
	check(m.grid.placed.size() > 0, "auto-arrange placed %d/%d items" % [m.grid.placed.size(), to_place])
	# Grid rules
	var e: Dictionary = m.grid.placed[0]
	check(not m.grid.can_place(e.pos, Vector2i(1, 1)), "can't stack items")
	check(not m.grid.can_place(Vector2i(m.grid.cols - 1, 0), Vector2i(2, 1)), "can't hang off the table")

	var exact = {"needs": ["footwear"], "kind": "Quest"}
	var boots = {"category": "footwear"}
	var cloak = {"category": "clothing"}
	check(m.evaluate(exact, [boots]).verdict == "exact", "exact match")
	check(m.evaluate(exact, [boots, cloak]).verdict == "partial", "extra item is a mismatch")
	check(m.evaluate({"needs": ["footwear", "clothing"]}, [boots]).verdict == "partial", "missing item is a mismatch")
	check(m.evaluate(exact, [cloak]).verdict == "none", "wrong item is no sale")

	var coin_before = Game.coin
	m.enter_sales()
	var served = 0
	var guard = 0
	while m.stage == m.Stage.SALES and guard < 20:
		guard += 1
		served += 1
		var picks: Array = []
		var needs: Array = m.current.needs.duplicate()
		for it in m.grid.items():
			if needs.has(it.category):
				needs.erase(it.category)
				picks.append(it)
		for it in picks:
			m.grid.toggle_selected(it)
		if picks.is_empty():
			m.turn_away()
		else:
			m.recommend_selected()
			if not m.haggle_offer.is_empty():
				m.accept_haggle()
	check(m.stage == m.Stage.SHOP, "sales end in the shop (served %d)" % served)
	check(Game.coin > coin_before, "made sales (%d -> %d)" % [coin_before, Game.coin])
	print("    log: ", m.sales_log)
	var had = Game.coin
	Game.coin = 1000
	check(Game.buy_upgrade("mop"), "can buy the mop")
	check(not Game.buy_upgrade("mop"), "can't buy it twice")
	Game.coin = had
	m.queue_free()
	await get_tree().process_frame


func test_next_day() -> void:
	# Force a doomed buyer so the next dungeon shows the sabotage payoff.
	var cust = {"name": "Sir Testalot", "title": "Rookie Knight", "kind": "Delve", "wealth": 1.0}
	var it = Game.make_item("cloak")
	it.state = "repaired"
	it.quality = 0.1
	it.sabotaged = true
	Game.rng.seed = 7
	Game.buyers_today = [{"customer": cust, "items": [it]}]
	var s = SummaryScript.new()
	add_child(s)
	await get_tree().process_frame
	check(Game.news.size() >= 1, "gossip about buyers")
	var paid = Game.pay_debt(25)
	check(paid > 0 and Game.debt == Game.DEBT_TOTAL - paid, "paying the overlord")
	s.queue_free()
	Game.fallen = [{"name": "Sir Testalot", "title": "Rookie Knight", "wealth": 1.0, "items": [it]}]
	Game.advance_day()
	check(Game.day == 2, "day advances")
	var d = DungeonScript.new()
	add_child(d)
	await get_tree().process_frame
	var found = d.tasks.filter(func(t): return t.kind == "corpse" and t.who == "Sir Testalot")
	check(found.size() == 1, "a fallen buyer's body is in the next dungeon")
	check(found.size() == 1 and found[0].items.any(func(x): return x.id == "cloak" and x.origin == "Sir Testalot"), "...carrying the gear you sold them")
	check(d.recognitions.size() == 1, "intro mentions them")
	d.queue_free()
	await get_tree().process_frame


func test_sewing_scores() -> void:
	var mg = SewingScript.new()
	mg.setup(Game.make_item("tunic"), 3)
	add_child(mg)
	await get_tree().process_frame
	# Scribble far from the line and only touch half the tear.
	for i in 40:
		mg.trace_to(Vector2(300 + i * 10, 200))
	var half = mg.stitch_points.size() / 3
	for i in half:
		mg.trace_to(mg.stitch_points[i].pos)
	mg.finish()
	check(mg.result_score < SewingScript.FAIL_SCORE, "sloppy sewing fails (%.2f)" % mg.result_score)
	mg.queue_free()
