class_name StopCrate
extends RefCounted
## Zeiger-Kiste: N mal den pendelnden Zeiger in der bunten Zone stoppen.

var rounds: int = 2
var hits: int = 0
var base_speed: float = 0.9
var zone_half: float = 0.16
var zones: Array = []
var pointer: float = 0.0
var direction: int = 1
var running: bool = true

func setup(data: Dictionary) -> void:
	var d: Dictionary = data["stop"]
	rounds = int(d["rounds"])
	base_speed = float(d["speed"])
	zone_half = float(d["zone_half"])
	zones = (d["zones"] as Array).duplicate()
	hits = 0
	pointer = 0.0
	direction = 1
	running = true

func current_speed() -> float:
	return base_speed * (1.0 + 0.12 * float(hits))

func zone_center() -> float:
	return float(zones[clampi(hits, 0, zones.size() - 1)])

func advance(delta: float, time_scale: float = 1.0) -> void:
	if not running:
		return
	pointer += float(direction) * current_speed() * delta * time_scale
	if pointer >= 1.0:
		pointer = 1.0 - (pointer - 1.0)
		direction = -1
	elif pointer <= 0.0:
		pointer = -pointer
		direction = 1

func stop() -> Dictionary:
	## -> {"hit": bool, "done": bool, "hits": int, "rounds": int}
	if not running:
		return {"hit": false, "done": false, "hits": hits, "rounds": rounds}
	var hit := absf(pointer - zone_center()) <= zone_half
	if hit:
		hits += 1
		if hits >= rounds:
			running = false
			return {"hit": true, "done": true, "hits": hits, "rounds": rounds}
		pointer = 0.0
		direction = 1
		return {"hit": true, "done": false, "hits": hits, "rounds": rounds}
	pointer = 0.0
	direction = 1
	return {"hit": false, "done": false, "hits": hits, "rounds": rounds}
