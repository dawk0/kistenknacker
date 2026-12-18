class_name CrackCrate
extends RefCounted
## Kisten-Zustand (Clicker, Version A'): HP + kumulierter Schaden. Jeder Tap zaehlt.

var hp_max: int = 3
var hp: int = 3
var damage_done: int = 0
var broken: bool = false

func setup(data: Dictionary) -> void:
	hp_max = maxi(1, int(data.get("hp", 3)))
	hp = hp_max
	damage_done = 0
	broken = false

func apply_hit(damage: int) -> Dictionary:
	if broken:
		return {"broken": true, "hp": hp, "hp_max": hp_max, "damage_done": damage_done, "progress": 1.0}
	var dmg := maxi(1, damage)
	damage_done += dmg
	hp = maxi(0, hp_max - damage_done)
	broken = hp <= 0
	return {
		"broken": broken,
		"hp": hp,
		"hp_max": hp_max,
		"damage_done": damage_done,
		"progress": clampf(float(damage_done) / float(hp_max), 0.0, 1.0),
	}

func is_solved() -> bool:
	return broken
