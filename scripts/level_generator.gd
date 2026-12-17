class_name LevelGenerator
extends RefCounted
## Deterministische Kisten-Generierung + Sternchen-/Belohnungs-Mathe.
## Jede "Kiste N" wird nur aus ihrer Nummer erzeugt (Seed = f(N)) — endlos, replizierbar.
## Typen: crack = Riss-Kiste (3D), rhythm = Klopf-Kiste (Simon), stop = Zeiger-Kiste (Timing).

static func generate(level: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("kistenknacker:%d" % level)
	var data := {"level": level, "seed": rng.seed}
	var roll := rng.randf()
	if level <= 3:
		_gen_crack(data, rng, level)
	elif roll < 0.34:
		_gen_rhythm(data, rng, level)
	elif roll < 0.56:
		_gen_stop(data, rng, level)
	else:
		_gen_crack(data, rng, level)
	return data

static func _gen_crack(data: Dictionary, rng: RandomNumberGenerator, level: int) -> void:
	## Große Zielzellen am Anfang (2x2 pro Fläche = Viertel der Fläche), später feiner.
	var n: int = 2 if level < 16 else (3 if level < 48 else 4)
	data["type"] = "crack"
	data["limit"] = maxf(16.0, 42.0 - level * 0.8)
	data["crack"] = {
		"grid": n,
		"face": rng.randi_range(0, 5),
		"u": rng.randi_range(0, n - 1),
		"v": rng.randi_range(0, n - 1),
	}

static func _gen_rhythm(data: Dictionary, rng: RandomNumberGenerator, level: int) -> void:
	var length: int = clampi(3 + int(float(level - 4) / 10.0), 3, 8)
	var seq: Array = []
	var last := -1
	for i in length:
		var choice := rng.randi_range(0, 3)
		if choice == last:
			choice = (choice + rng.randi_range(1, 3)) % 4
		last = choice
		seq.append(choice)
	data["type"] = "rhythm"
	data["limit"] = maxf(22.0, 55.0 - level * 0.6)
	data["rhythm"] = {"seq": seq}

static func _gen_stop(data: Dictionary, rng: RandomNumberGenerator, level: int) -> void:
	var rounds: int = clampi(2 + int(float(level - 4) / 14.0), 2, 4)
	var zones: Array = []
	for i in rounds:
		zones.append(rng.randf_range(0.22, 0.78))
	data["type"] = "stop"
	data["limit"] = maxf(20.0, 48.0 - level * 0.5)
	data["stop"] = {
		"rounds": rounds,
		"speed": clampf(0.75 + level * 0.025, 0.75, 1.75),
		"zone_half": clampf(0.20 - level * 0.0035, 0.11, 0.20),
		"zones": zones,
	}

# --- Sternchen & Belohnung ------------------------------------------------

static func stars_for(limit: float, time_used: float) -> int:
	if limit <= 0.0:
		return 1
	var ratio := time_used / limit
	if ratio <= 0.5:
		return 3
	if ratio <= 0.8:
		return 2
	return 1

static func reward_for(level: int, stars: int) -> int:
	return int(float(20 + level * 3) * (0.5 + 0.25 * float(stars)))
