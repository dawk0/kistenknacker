class_name CrackCrate
extends RefCounted
## Logik der 3D-Riss-Kiste (Clicker): 6 Flächen x n x n Zellen, ein verborgener Riss
## sitzt auf einer der sichtbaren Flächen (feste Kamera: vorne +Z, links -X, oben +Y).
## Treffer auf die Riss-Zelle zählen Hits; ab `hits_needed` bricht die Kiste.
## Fehltreffer liefern Distanz-Feedback 1..4 (HEISS/WARM/KÜHL/EISKALT).

const FACES := [
	{"n": Vector3(0, 0, 1), "r": Vector3(1, 0, 0), "u": Vector3(0, 1, 0)},    # 0 +Z (vorne)
	{"n": Vector3(0, 0, -1), "r": Vector3(-1, 0, 0), "u": Vector3(0, 1, 0)},  # 1 -Z (hinten)
	{"n": Vector3(1, 0, 0), "r": Vector3(0, 0, -1), "u": Vector3(0, 1, 0)},   # 2 +X (rechts)
	{"n": Vector3(-1, 0, 0), "r": Vector3(0, 0, 1), "u": Vector3(0, 1, 0)},   # 3 -X (links)
	{"n": Vector3(0, 1, 0), "r": Vector3(1, 0, 0), "u": Vector3(0, 0, -1)},   # 4 +Y (oben)
	{"n": Vector3(0, -1, 0), "r": Vector3(1, 0, 0), "u": Vector3(0, 0, 1)},   # 5 -Y (unten)
]

var grid: int = 2
var crack_face: int = 0
var crack_u: int = 0
var crack_v: int = 0
var crack_id: int = 0
var hits_needed: int = 1
var hits_done: int = 0
var revealed: bool = false
var probes: Dictionary = {}     # id -> Feedback-Level (0..4; 0 an der Riss-Zelle)

func setup(data: Dictionary) -> void:
	var c: Dictionary = data["crack"]
	grid = int(c["grid"])
	crack_face = int(c["face"])
	crack_u = int(c["u"])
	crack_v = int(c["v"])
	crack_id = cell_id(crack_face, crack_u, crack_v)
	hits_needed = maxi(1, int(data.get("hits", 1)))
	hits_done = 0
	revealed = false
	probes = {}

func cell_id(face: int, u: int, v: int) -> int:
	return face * grid * grid + v * grid + u

func id_to_face(id: int) -> int:
	return int(float(id) / float(grid * grid))

func id_to_u(id: int) -> int:
	return id % grid

func id_to_v(id: int) -> int:
	return int(float(id % (grid * grid)) / float(grid))

func cell_position(face: int, u: int, v: int) -> Vector3:
	## Mittelpunkt der Zelle in normalisierten Würfel-Koordinaten (Kantenlänge 1, zentriert).
	var f: Dictionary = FACES[face]
	var half := 0.5
	var n: Vector3 = f["n"]
	var r: Vector3 = f["r"]
	var up: Vector3 = f["u"]
	return n * half + r * ((float(u) + 0.5) / float(grid) - half) + up * ((float(v) + 0.5) / float(grid) - half)

func cell_pos_by_id(id: int) -> Vector3:
	return cell_position(id_to_face(id), id_to_u(id), id_to_v(id))

func level_for_distance(d: float) -> int:
	## 1 HEISS, 2 WARM, 3 KÜHL, 4 EISKALT — skaliert mit der Zellgröße.
	var cell := 1.0 / float(grid)
	if d <= 1.06 * cell:
		return 1
	if d <= 1.65 * cell:
		return 2
	if d <= 2.45 * cell:
		return 3
	return 4

func feedback_level_for_cell(cell: int) -> int:
	if cell == crack_id:
		return 0
	return level_for_distance(cell_pos_by_id(cell).distance_to(cell_pos_by_id(crack_id)))

func probe(cell: int) -> Dictionary:
	## Info-Probe (Solver/Tests): liefert Distanz-Feedback, ohne Hits zu zählen.
	var level := feedback_level_for_cell(cell)
	probes[cell] = level
	return {"hit": level == 0, "level": level, "label": label_for(level), "color": color_for(level)}

func strike(cell: int) -> Dictionary:
	## Echter Klick: Treffer auf die Riss-Zelle zählt einen Hit; Fehltreffer gibt nur Feedback.
	if is_solved():
		return {"hit": true, "broken": true, "hits_done": hits_done, "hits_needed": hits_needed, "level": 0}
	if cell != crack_id:
		var level := feedback_level_for_cell(cell)
		probes[cell] = level
		return {"hit": false, "broken": false, "hits_done": hits_done, "hits_needed": hits_needed, "level": level, "label": label_for(level), "color": color_for(level)}
	probes[crack_id] = 0
	revealed = true
	hits_done += 1
	var broken := hits_done >= hits_needed
	return {"hit": true, "broken": broken, "hits_done": hits_done, "hits_needed": hits_needed, "level": 0, "label": label_for(0), "color": color_for(0)}

static func label_for(level: int) -> String:
	return Loc.t("hint_%d" % clampi(level, 0, 4))

static func color_for(level: int) -> Color:
	match level:
		0:
			return Color(1.0, 0.78, 0.1)
		1:
			return Color(1.0, 0.28, 0.08)
		2:
			return Color(1.0, 0.56, 0.08)
		3:
			return Color(0.14, 0.70, 1.0)
	return Color(0.40, 0.44, 0.95)

func is_revealed() -> bool:
	return revealed

func is_solved() -> bool:
	return hits_done >= hits_needed

func all_ids() -> Array:
	var out: Array = []
	for i in 6 * grid * grid:
		out.append(i)
	return out

func candidate_ids() -> Array:
	## Alle Zellen auf allen 6 Flaechen — der Spieler dreht die Kiste zum Suchen.
	return all_ids()

func unprobed() -> Array:
	var out: Array = []
	for i in candidate_ids():
		if not probes.has(i):
			out.append(int(i))
	return out
