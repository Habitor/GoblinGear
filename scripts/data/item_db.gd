extends RefCounted
## Static catalogue of every piece of gear the goblin can find.
##
## "repair" names the workshop station needed to fix an item. Only "sew" exists
## in the vertical slice; anything else can only be scrapped for now.

const ITEMS := {
	"cloak": {"name": "Tattered Cloak", "category": "clothing", "set": "cloth", "shape": Vector2i(2, 2), "value": 40, "repair": "sew", "weight": 3},
	"tunic": {"name": "Torn Tunic", "category": "clothing", "set": "cloth", "shape": Vector2i(2, 1), "value": 30, "repair": "sew", "weight": 4},
	"backpack": {"name": "Ripped Backpack", "category": "pack", "set": "leather", "shape": Vector2i(2, 2), "value": 45, "repair": "sew", "weight": 3},
	"satchel": {"name": "Frayed Satchel", "category": "pack", "set": "leather", "shape": Vector2i(1, 2), "value": 28, "repair": "sew", "weight": 4},
	"boots": {"name": "Split Boots", "category": "footwear", "set": "leather", "shape": Vector2i(1, 2), "value": 32, "repair": "sew", "weight": 4},
	"sandals": {"name": "Soggy Sandals", "category": "footwear", "set": "cloth", "shape": Vector2i(1, 1), "value": 18, "repair": "sew", "weight": 3},
	"gloves": {"name": "Holey Gloves", "category": "handwear", "set": "leather", "shape": Vector2i(1, 1), "value": 22, "repair": "sew", "weight": 4},
	"quiver": {"name": "Busted Quiver", "category": "ammo", "set": "leather", "shape": Vector2i(1, 2), "value": 26, "repair": "sew", "weight": 3},
	"bedroll": {"name": "Gnawed Bedroll", "category": "camping", "set": "cloth", "shape": Vector2i(2, 1), "value": 24, "repair": "sew", "weight": 3},
	"sword": {"name": "Snapped Sword", "category": "weapon", "set": "metal", "shape": Vector2i(1, 3), "value": 60, "repair": "smith", "weight": 2},
	"helmet": {"name": "Dented Helmet", "category": "armor", "set": "metal", "shape": Vector2i(2, 2), "value": 50, "repair": "smith", "weight": 2},
	"shield": {"name": "Splintered Shield", "category": "armor", "set": "wood", "shape": Vector2i(2, 2), "value": 38, "repair": "carpentry", "weight": 2},
}

const CATEGORY_LABELS := {
	"clothing": "Clothing",
	"pack": "Pack",
	"footwear": "Footwear",
	"handwear": "Handwear",
	"ammo": "Ammo",
	"camping": "Camping",
	"weapon": "Weapon",
	"armor": "Armor",
}

const SET_COLORS := {
	"cloth": Color(0.55, 0.42, 0.75),
	"leather": Color(0.66, 0.44, 0.25),
	"metal": Color(0.6, 0.64, 0.7),
	"wood": Color(0.5, 0.36, 0.2),
}

const STATION_LABELS := {
	"sew": "Sewing Kit",
	"smith": "Anvil (not yet owned)",
	"carpentry": "Workbench (not yet owned)",
}


static func get_def(id: String) -> Dictionary:
	return ITEMS[id]


static func random_loot_id(rng: RandomNumberGenerator) -> String:
	var total := 0
	for id in ITEMS:
		total += ITEMS[id].weight
	var roll := rng.randi_range(1, total)
	for id in ITEMS:
		roll -= ITEMS[id].weight
		if roll <= 0:
			return id
	return ITEMS.keys()[0]


static func repaired_name(item: Dictionary) -> String:
	# "Tattered Cloak" -> "Cloak" once it has been mended.
	var parts: PackedStringArray = item.name.split(" ")
	var base := parts[parts.size() - 1]
	if item.origin != "":
		return "%s's %s" % [item.origin, base]
	return base


static func display_name(item: Dictionary) -> String:
	if item.state == "repaired":
		return repaired_name(item)
	if item.origin != "":
		return "%s (%s's)" % [item.name, item.origin]
	return item.name


static func quality_name(q: float) -> String:
	if q >= 0.9:
		return "Masterwork"
	if q >= 0.7:
		return "Fine"
	if q >= 0.5:
		return "Decent"
	return "Shoddy"


static func quality_stars(q: float) -> String:
	if q >= 0.9:
		return "***"
	if q >= 0.7:
		return "**"
	if q >= 0.5:
		return "*"
	return "-"


static func scrap_value(item: Dictionary) -> int:
	var mult := 0.3 if item.state == "repaired" else 0.2
	return maxi(2, int(round(item.value * mult)))


static func can_repair(item: Dictionary, stations: Array) -> bool:
	return stations.has(item.repair)


static func color_for(item: Dictionary) -> Color:
	return SET_COLORS.get(item.set, Color.GRAY)
