class_name LevelGenerator
extends RefCounted
## Deterministische Kisten-Generierung + Sternchen-/Belohnungs-Mathe.
## Jede "Kiste N" wird nur aus ihrer Nummer erzeugt (Seed = f(N)) — endlos, replizierbar.
## Clicker-Progression: mehr benötigte Treffer auf die Riss-Zelle, Zeitlimit skaliert mit.

const HIT_EVERY := 12          # alle 12 Kisten +1 benötigter Treffer
const MAX_HITS := 10

static func hits_for_level(level: int) -> int:
	## Kiste 1–12: 1 Treffer (crackt sofort), 13–24: 2, 25–36: 3, ... max 10.
	return clampi(1 + int(float(maxi(0, level - 1)) / float(HIT_EVERY)), 1, MAX_HITS)

static func generate(level: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("kistenknacker:%d" % level)
	var data := {"level": level, "seed": rng.seed, "type": "crack"}
	## Große Zielzellen am Anfang (2x2 pro Fläche = Viertel der Fläche), später feiner.
	var n: int = 2 if level < 16 else (3 if level < 48 else 4)
	var hits := hits_for_level(level)
	data["hits"] = hits
	data["limit"] = maxf(14.0, 38.0 - level * 0.5) + float(hits - 1) * 4.5
	var face: int = rng.randi_range(0, 5)
	data["crack"] = {
		"grid": n,
		"face": face,
		"u": rng.randi_range(0, n - 1),
		"v": rng.randi_range(0, n - 1),
	}
	return data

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
