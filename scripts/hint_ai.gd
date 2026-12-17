class_name HintAI
extends RefCounted
## Lokaler Solver (kein LLM nötig) für die Riss-Kiste:
## Der Riss sitzt auf einer der 6 Flächen (crate.candidate_ids()); der Spieler dreht die Kiste.
## best_probe() minimiert per Minimax-Partitionierung die Worst-Case-Restkandidaten
## (Sonar-Item / KI-Tipp).

static func _level_between(crate: CrackCrate, a: int, b: int) -> int:
	if a == b:
		return 0
	return crate.level_for_distance(crate.cell_pos_by_id(a).distance_to(crate.cell_pos_by_id(b)))

static func best_probe(crate: CrackCrate) -> int:
	var cands: Array = consistent_cells(crate)
	if cands.is_empty():
		var open_cells: Array = crate.unprobed()
		return int(open_cells[0]) if not open_cells.is_empty() else crate.crack_id
	if cands.size() == 1:
		return int(cands[0])
	var best := -1
	var best_score := 1 << 30
	for p in crate.candidate_ids():
		if crate.probes.has(p):
			continue
		var groups := {}
		for c in cands:
			var lvl: int = _level_between(crate, int(c), int(p))
			groups[lvl] = int(groups.get(lvl, 0)) + 1
		var worst := 0
		for g in groups.values():
			worst = maxi(worst, int(g))
		var score := worst * 100 - groups.size()
		if score < best_score:
			best_score = score
			best = int(p)
	return best if best >= 0 else crate.crack_id

static func consistent_cells(crate: CrackCrate) -> Array:
	var out: Array = []
	for c in crate.candidate_ids():
		if crate.probes.has(c):
			continue
		var ok := true
		for p in crate.probes.keys():
			if _level_between(crate, int(c), int(p)) != int(crate.probes[p]):
				ok = false
				break
		if ok:
			out.append(c)
	return out
