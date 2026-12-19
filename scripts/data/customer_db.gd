extends RefCounted
## The four adventurer archetypes that visit the stall in the vertical slice.
##
## kind:      "Quest" (long trip, cares a lot about quality) or
##            "Delve" (short and deadly, higher base chance of never coming back).
## wealth:    multiplier on what they pay.
## savvy:     chance per sabotaged item that they notice it.
## patience:  chance they haggle instead of walking off after a bad recommendation.

const TYPES := {
	"rookie": {
		"title": "Rookie Knight",
		"kind": "Quest",
		"wealth": 1.0,
		"savvy": 0.15,
		"patience": 0.75,
		"need_pool": ["clothing", "footwear", "camping", "pack"],
		"need_count": [1, 2],
		"color": Color(0.85, 0.75, 0.35),
		"names": ["Sir Reginald", "Sir Pip", "Dame Wobblesworth", "Sir Clank", "Squire Tod"],
		"greeting": ["Hail, strange cloaked merchant! I ride forth on my very first quest!", "Mother says I need proper gear before I slay anything."],
	},
	"ranger": {
		"title": "Grizzled Ranger",
		"kind": "Delve",
		"wealth": 1.1,
		"savvy": 0.35,
		"patience": 0.5,
		"need_pool": ["pack", "ammo", "footwear", "camping"],
		"need_count": [2, 2],
		"color": Color(0.35, 0.6, 0.3),
		"names": ["Hawkeye Marge", "Old Fennick", "Thorn", "Brambleback Jo"],
		"greeting": ["Heading down the Mucky Mines. Don't waste my time.", "Hrm. You smell like a dungeon. Good. You'll know what I need."],
	},
	"rogue": {
		"title": "Shifty Rogue",
		"kind": "Delve",
		"wealth": 0.9,
		"savvy": 0.6,
		"patience": 0.4,
		"need_pool": ["handwear", "clothing", "pack", "footwear"],
		"need_count": [1, 2],
		"color": Color(0.45, 0.45, 0.6),
		"names": ["Nix", "Slippery Sal", "The Whisper", "Two-Knives Kev"],
		"greeting": ["Psst. Nice glasses. Real nose? Never mind. I'm doing a delve.", "I know a sabotaged strap when I see one, friend. Show me the good stuff."],
	},
	"noble": {
		"title": "Pampered Paladin",
		"kind": "Quest",
		"wealth": 1.5,
		"savvy": 0.1,
		"patience": 0.9,
		"need_pool": ["clothing", "pack", "footwear", "camping", "handwear"],
		"need_count": [2, 3],
		"color": Color(0.9, 0.9, 1.0),
		"names": ["Lord Fancington", "Lady Glimmerbottom", "Prince Aldous the Adequate"],
		"greeting": ["Merchant! I require only the finest. Money is no object. Truly, I have so much of it.", "Father is paying for this quest, so do show me your priciest wares."],
	},
}

## One line per need, so the customer "tells" the goblin what they want.
const NEED_LINES := {
	"clothing": ["Something to keep the rain off my shoulders.", "I need something to wear. Preferably without holes."],
	"footwear": ["My feet are... aromatic. New footwear, please.", "Something for my feet. The last pair dissolved."],
	"pack": ["I'll need somewhere to stash all the loot.", "Something to carry my sandwiches in."],
	"handwear": ["Something for my hands. It gets sticky down there.", "My fingers keep getting bitten. Cover them."],
	"ammo": ["I need somewhere to keep my arrows.", "Something to hold arrows. Not my teeth again."],
	"camping": ["Something to sleep on. The ground is lumpy.", "I need to nap between fights. Something comfy."],
}


static func random_type(rng: RandomNumberGenerator) -> String:
	var keys := TYPES.keys()
	return keys[rng.randi_range(0, keys.size() - 1)]


static func make_customer(type_id: String, rng: RandomNumberGenerator) -> Dictionary:
	var t: Dictionary = TYPES[type_id]
	var pool: Array = t.need_pool.duplicate()
	var count := rng.randi_range(t.need_count[0], t.need_count[1])
	var needs: Array = []
	while needs.size() < count and pool.size() > 0:
		var idx := rng.randi_range(0, pool.size() - 1)
		needs.append(pool[idx])
		pool.remove_at(idx)
	var lines: Array = [t.greeting[rng.randi_range(0, t.greeting.size() - 1)]]
	for n in needs:
		var options: Array = NEED_LINES[n]
		lines.append(options[rng.randi_range(0, options.size() - 1)])
	return {
		"type": type_id,
		"title": t.title,
		"name": t.names[rng.randi_range(0, t.names.size() - 1)],
		"kind": t.kind,
		"wealth": t.wealth,
		"savvy": t.savvy,
		"patience": t.patience,
		"needs": needs,
		"lines": lines,
		"color": t.color,
	}
