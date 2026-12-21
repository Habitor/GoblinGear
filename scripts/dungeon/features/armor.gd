extends "res://scripts/dungeon/features/feature.gd"
## Animated Armor. The stand counts as mess until every piece of its suit is
## back on it. Pieces are carried one at a time (E to pick up, E at the stand).

const PIECES := ["Helm", "Breastplate", "Gauntlets", "Greaves"]

var is_stand := true
var suit := 0
var piece := ""
var stand  # for pieces: the stand they belong to
var needed: Array = []
var attached: Array = []
var carried := false


func counts() -> bool:
	return is_stand


func remaining() -> float:
	if not is_stand or needed.is_empty():
		return 0.0
	return 1.0 - float(attached.size()) / needed.size()


func anchor() -> Vector2:
	if not is_stand and carried:
		return d.player.position
	return position


func can_interact() -> bool:
	if is_stand:
		return d.carry != null and d.carry.get("stand") == self
	return not carried and d.carry == null


func interact() -> void:
	if is_stand:
		var p = d.carry
		attached.append(p.piece)
		d.dispose_carried()
		if remaining() <= 0.0:
			d.toast("The armor creaks back to (un)life. Lovely.")
		else:
			d.toast("Attached the %s." % p.piece)
	else:
		carried = true
		d.carry = self
		d.toast("Picked up the %s. Bring it to the armor stand." % piece)


func hint() -> String:
	if is_stand:
		var missing := needed.filter(func(n): return not attached.has(n))
		if missing.is_empty():
			return ""
		if d.carry != null and d.carry.get("stand") == self:
			return "E: attach the %s" % d.carry.piece
		return "Armor stand. Missing: %s" % ", ".join(missing)
	return "E: pick up the %s" % piece


func _draw() -> void:
	var steel := Color(0.7, 0.72, 0.8)
	if is_stand:
		draw_line(Vector2(0, 30), Vector2(0, -30), Color(0.45, 0.32, 0.2), 4)
		draw_line(Vector2(-16, 30), Vector2(16, 30), Color(0.45, 0.32, 0.2), 4)
		var bob := sin(_t * 2.0) * 1.5 if remaining() <= 0.0 else 0.0
		if attached.has("Helm"):
			draw_circle(Vector2(0, -32 + bob), 10, steel)
			draw_line(Vector2(-6, -32 + bob), Vector2(6, -32 + bob), Color.BLACK, 2)
		if attached.has("Breastplate"):
			draw_rect(Rect2(-14, -20 + bob, 28, 26), steel)
		if attached.has("Gauntlets"):
			draw_circle(Vector2(-20, -4 + bob), 6, steel)
			draw_circle(Vector2(20, -4 + bob), 6, steel)
		if attached.has("Greaves"):
			draw_rect(Rect2(-12, 8 + bob, 9, 20), steel)
			draw_rect(Rect2(3, 8 + bob, 9, 20), steel)
		draw_string(ThemeDB.fallback_font, Vector2(-50, 48), "ARMOR STAND", HORIZONTAL_ALIGNMENT_CENTER, 100, 11, Color(1, 1, 1, 0.8))
	elif not carried:
		draw_circle(Vector2.ZERO, 16, Color(1, 1, 1, 0.08))
		match piece:
			"Helm":
				draw_circle(Vector2.ZERO, 10, steel)
			"Breastplate":
				draw_rect(Rect2(-12, -12, 24, 24), steel)
			"Gauntlets":
				draw_circle(Vector2(-6, 0), 6, steel)
				draw_circle(Vector2(6, 0), 6, steel)
			"Greaves":
				draw_rect(Rect2(-10, -10, 8, 20), steel)
				draw_rect(Rect2(2, -10, 8, 20), steel)
