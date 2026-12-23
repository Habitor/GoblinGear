extends Node2D
## Base class for everything in a dungeon the goblin can clean, reset,
## carry or bump into. The dungeon calls these hooks; subclasses override.

## The dungeon that owns this feature (scripts/dungeon/dungeon.gd).
var d
## Which design feature spawned this ("blood", "tripwires", "slimes", ...).
var feature_id := ""
## Feature tag from the design doc: "puddle", "trap", "monster", "disposal" or "".
var tag := ""
var reach := 36.0
var _t := 0.0


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


## Does this count towards the dungeon's cleanliness score?
func counts() -> bool:
	return false


## How much this mess matters relative to a blood stain (before the
## public/private room multiplier).
func mess_weight() -> float:
	return 1.0


## 1.0 = untouched mess, 0.0 = clean / reset.
func remaining() -> float:
	return 0.0


## Where the feature "is" for reach checks and for deciding which room it's in.
func anchor() -> Vector2:
	return position


func in_reach(p: Vector2) -> bool:
	return anchor().distance_to(p) <= reach


func can_interact() -> bool:
	return false


func interact() -> void:
	pass


func can_hold() -> bool:
	return false


func hold(_delta: float) -> void:
	pass


func hint() -> String:
	return ""


## Called whenever the goblin or a monster moves. Traps trigger here.
func on_creature_moved(_creature, _from: Vector2, _to: Vector2) -> void:
	pass


## Called whenever a loose object (a rolling head, pushed furniture) moves.
func on_object_moved(_p: Vector2, _radius: float) -> void:
	pass


## Return true to stop a monster walking into this spot (pits).
func blocks_monster(_p: Vector2) -> bool:
	return false


func tick(_delta: float) -> void:
	pass


func progress_arc(progress: float, at: Vector2 = Vector2.ZERO, radius: float = 24.0) -> void:
	if progress > 0.0 and progress < 1.0:
		draw_arc(at, radius, -PI / 2, -PI / 2 + TAU * progress, 24, Color.WHITE, 3)
