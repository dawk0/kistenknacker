extends SceneTree
## Headless-Tests: godot --headless --path . -s res://tests/test_core.gd
## Prüft reine Spiellogik (ohne Szenen/Autoloads).

const LG := preload("res://scripts/level_generator.gd")
const CrackCrateScript := preload("res://scripts/crack_crate.gd")
const RhythmCrateScript := preload("res://scripts/rhythm_crate.gd")
const StopCrateScript := preload("res://scripts/stop_crate.gd")
const HintAIScript := preload("res://scripts/hint_ai.gd")
const GameStateScript := preload("res://scripts/game_state.gd")

var fails: int = 0

func check(cond: bool, name: String) -> void:
	if cond:
		print("PASS  %s" % name)
	else:
		fails += 1
		print("FAIL  %s" % name)

func _init() -> void:
	_test_generator()
	_test_hint_ai_crack()
	_test_rhythm_crate()
	_test_stop_crate()
	_test_star_and_reward()
	_test_madness_math()
	_test_idle_and_save()
	print("TESTS %s (failures=%d)" % ["PASS" if fails == 0 else "FAIL", fails])
	quit(0 if fails == 0 else 1)

func _test_generator() -> void:
	var a: Dictionary = LG.generate(7)
	var b: Dictionary = LG.generate(7)
	check(str(a["type"]) == str(b["type"]) and is_equal_approx(float(a["limit"]), float(b["limit"])), "Kiste 7 deterministisch")
	for key in ["crack", "rhythm", "stop"]:
		if a.has(key):
			check(str(a[key]) == str(b[key]), "Payload deterministisch (%s)" % key)
	var has := {"crack": false, "rhythm": false, "stop": false}
	for lvl in range(1, 90):
		var d: Dictionary = LG.generate(lvl)
		var typ := str(d["type"])
		if not has.has(typ):
			check(false, "Typ gültig in Kiste %d" % lvl)
			continue
		has[typ] = true
		if lvl <= 3:
			check(typ == "crack", "Kiste %d ist Riss-Kiste" % lvl)
		match typ:
			"crack":
				var c: Dictionary = d["crack"]
				var n := int(c["grid"])
				if n < 2 or n > 4 or int(c["face"]) < 0 or int(c["face"]) > 5 or int(c["u"]) < 0 or int(c["u"]) >= n or int(c["v"]) < 0 or int(c["v"]) >= n:
					check(false, "Crack-Daten gültig in Kiste %d" % lvl)
			"rhythm":
				var r: Dictionary = d["rhythm"]
				var seq: Array = r["seq"]
				var ok := seq.size() >= 3 and seq.size() <= 8
				for ch in seq:
					if int(ch) < 0 or int(ch) > 3:
						ok = false
				if not ok:
					check(false, "Rhythm-Daten gültig in Kiste %d" % lvl)
			"stop":
				var s: Dictionary = d["stop"]
				var rounds := int(s["rounds"])
				var zones: Array = s["zones"]
				var ok2 := rounds >= 2 and rounds <= 4 and zones.size() == rounds and float(s["speed"]) > 0.0 and float(s["zone_half"]) > 0.05
				for z in zones:
					if float(z) < 0.2 or float(z) > 0.8:
						ok2 = false
				if not ok2:
					check(false, "Stop-Daten gültig in Kiste %d" % lvl)
		if float(d["limit"]) <= 5.0:
			check(false, "Limit > 5 in Kiste %d" % lvl)
	check(has["crack"] and has["rhythm"] and has["stop"], "Alle 3 Kistentypen kommen vor (1..89)")
	# Varianz: nicht nur ein Crack-Raster
	var grids := {}
	for lvl in range(1, 120):
		var d: Dictionary = LG.generate(lvl)
		if str(d["type"]) == "crack":
			grids[int(d["crack"]["grid"])] = true
	check(grids.size() >= 3, "Crack-Raster variieren (%d Größen)" % grids.size())

func _test_hint_ai_crack() -> void:
	var max_probes := 0
	var max_level := 0
	var solved := 0
	var total := 0
	for lvl in range(1, 80):
		var d: Dictionary = LG.generate(lvl)
		if str(d["type"]) != "crack":
			continue
		total += 1
		var crate = CrackCrateScript.new()
		crate.setup(d)
		var probes := 0
		while not crate.is_solved() and probes < 6 * crate.grid * crate.grid + 1:
			var cell: int = HintAIScript.best_probe(crate)
			if crate.probes.has(cell):
				break
			crate.probe(cell)
			probes += 1
		if crate.is_solved():
			solved += 1
		if probes > max_probes:
			max_probes = probes
			max_level = lvl
	check(total > 10, "Riss-Kisten getestet (%d)" % total)
	check(solved == total, "KI-Solver löst jede Riss-Kiste (%d/%d)" % [solved, total])
	print("  max Probes: %d (Kiste %d)" % [max_probes, max_level])
	check(max_probes <= 14, "KI-Solver braucht <= 14 Proben (max %d)" % max_probes)
	var d2: Dictionary = LG.generate(2)
	var c2 = CrackCrateScript.new()
	c2.setup(d2)
	var other := 0
	if c2.crack_id == 0:
		other = 1
	check(c2.feedback_level_for_cell(c2.crack_id) == 0, "Riss-Planke liefert Level 0")
	check(c2.feedback_level_for_cell(other) in [1, 2, 3, 4], "Andere Planke liefert Feedback 1..4")
	c2.probe(other)
	var cands: Array = HintAIScript.consistent_cells(c2)
	check(cands.has(c2.crack_id) and cands.size() < 6 * c2.grid * c2.grid, "Kandidatenmenge enthält Riss und schrumpft")
	var res: Dictionary = c2.probe(c2.crack_id)
	check(bool(res["hit"]) and c2.is_solved(), "Treffer beendet Riss-Kiste")
	# 3D-Geometrie: gegenüberliegende Flächen liegen weit auseinander
	var c3 = CrackCrateScript.new()
	c3.setup(LG.generate(1))
	var p_crack: Vector3 = c3.cell_pos_by_id(c3.crack_id)
	var p_far: Vector3 = c3.cell_pos_by_id(c3.cell_id(c3.crack_face ^ 1, 0, 0))
	check(p_crack.distance_to(p_far) > 1.0, "Plankenpositionen auf 3D-Würfel plausibel")

func _test_rhythm_crate() -> void:
	var d: Dictionary = {}
	for lvl in range(1, 40):
		var cand: Dictionary = LG.generate(lvl)
		if str(cand["type"]) == "rhythm":
			d = cand
			break
	check(not d.is_empty(), "Klopf-Kiste im Generator gefunden")
	if d.is_empty():
		return
	var rc = RhythmCrateScript.new()
	rc.setup(d)
	var seq: Array = d["rhythm"]["seq"]
	var wrong_choice := (int(seq[0]) + 1) % 4
	var bad: Dictionary = rc.push(wrong_choice)
	check(not bool(bad["correct"]) and bool(bad["reset"]) and rc.progress == 0, "Falscher Ton setzt Klopf-Kiste zurück")
	for i in seq.size():
		var res: Dictionary = rc.push(int(seq[i]))
		check(bool(res["correct"]), "Richtiger Ton %d/%d akzeptiert" % [i + 1, seq.size()])
		if i < seq.size() - 1:
			check(not bool(res["done"]), "Noch nicht fertig nach %d/%d" % [i + 1, seq.size()])
		else:
			check(bool(res["done"]) and rc.is_solved(), "Komplette Sequenz knackt Klopf-Kiste")
	check(is_equal_approx(rc.progress_ratio(), 1.0), "Fortschritt 100% nach Lösung")

func _test_stop_crate() -> void:
	var d: Dictionary = {}
	for lvl in range(1, 40):
		var cand: Dictionary = LG.generate(lvl)
		if str(cand["type"]) == "stop":
			d = cand
			break
	check(not d.is_empty(), "Zeiger-Kiste im Generator gefunden")
	if d.is_empty():
		return
	var sc = StopCrateScript.new()
	sc.setup(d)
	var rounds := int(d["stop"]["rounds"])
	check(sc.rounds == rounds and sc.hits == 0 and sc.running, "Zeiger-Kiste initialisiert")
	# Vor dem ersten Treffer: weit weg von der Zone stoppen -> Miss
	var far := 0.0 if sc.zone_center() > 0.5 else 1.0
	sc.pointer = far
	var miss: Dictionary = sc.stop()
	check(not bool(miss["hit"]) and sc.hits == 0, "Stopp außerhalb der Zone zählt nicht")
	# Runden korrekt treffen
	for r in rounds:
		sc.pointer = sc.zone_center()
		var res: Dictionary = sc.stop()
		check(bool(res["hit"]), "Treffer in Runde %d" % (r + 1))
		if r < rounds - 1:
			check(not bool(res["done"]) and sc.hits == r + 1, "Nach Treffer %d noch nicht fertig" % (r + 1))
		else:
			check(bool(res["done"]) and not sc.running, "Letzte Runde knackt Zeiger-Kiste")
	check(sc.current_speed() > sc.base_speed * 1.1, "Zeiger wird mit Hits schneller")
	# Zeiger bleibt in [0,1] und pendelt
	var sc2 = StopCrateScript.new()
	sc2.setup(d)
	for i in 400:
		sc2.advance(0.03)
		if sc2.pointer < 0.0 or sc2.pointer > 1.0:
			check(false, "Zeiger bleibt im Bereich 0..1")
			break
	check(sc2.pointer >= 0.0 and sc2.pointer <= 1.0, "Zeiger pendelt sauber in 0..1")

func _test_star_and_reward() -> void:
	check(LG.stars_for(40.0, 10.0) == 3, "Sternchen: schnell => 3")
	check(LG.stars_for(40.0, 20.0) == 3, "Sternchen: genau 50% => 3")
	check(LG.stars_for(40.0, 30.0) == 2, "Sternchen: 75% => 2")
	check(LG.stars_for(40.0, 39.0) == 1, "Sternchen: knapp => 1")
	check(LG.reward_for(1, 3) > LG.reward_for(1, 1), "Belohnung: mehr Sterne => mehr Splitter")
	check(LG.reward_for(10, 3) > LG.reward_for(1, 3), "Belohnung: höhere Kiste => mehr Splitter")

func _test_madness_math() -> void:
	var gs = GameStateScript.new()
	gs.combo = 0
	check(gs.madness_multiplier() == 1, "Combo 0 => Multiplikator x1")
	gs.combo = 1
	check(gs.madness_multiplier() == 1, "Combo 1 => Multiplikator x1")
	gs.combo = 2
	check(gs.madness_multiplier() == 3, "Combo 2 => MADNESS x3")
	gs.combo = 7
	check(gs.madness_multiplier() == 8, "Combo 7 => MADNESS x8")
	gs.combo = 30
	check(gs.madness_multiplier() == 8, "Combo 30 => gedeckelt auf x8")
	gs.max_unlocked = 1
	check(gs.madness_tier() == 0, "Fortschritt 1 => Madness-Tier 0")
	gs.max_unlocked = 9
	check(gs.madness_tier() == 2, "Fortschritt 9 => Madness-Tier 2")
	gs.max_unlocked = 999
	check(gs.madness_tier() == 8, "Fortschritt 999 => Madness-Tier max 8")
	check(not gs.items.has("dietrich") and gs.items.has("trick"), "Zahlenschloss-Item entfernt, Trick-Item vorhanden")
	gs.free()

func _test_idle_and_save() -> void:
	var gs = GameStateScript.new()
	gs.save_path = "user://test_save.json"
	gs.splitters = 0
	gs.pool = 0.0
	gs.combo = 0
	gs.idle = {"automat": 0, "value": 0, "offline": 0}
	check(is_equal_approx(gs.automat_crate_rate(), 0.0), "Idle: ohne Automat 0 Kisten/Min")
	gs.idle["automat"] = 2
	gs.idle["value"] = 2
	check(is_equal_approx(gs.automat_crate_rate(), 1.0), "Idle: Automat Lv 2 => 1 Kiste/Min")
	check(is_equal_approx(gs.crate_value(), 15.0), "Idle: Wert Lv 2 => 15 Splitter/Kiste")
	gs.idle["automat"] = 0
	check(gs.upgrade_price("automat") == 120, "Upgrade-Preis Lv 0 = 120")
	gs.splitters = 1000
	check(gs.buy_upgrade("automat"), "Upgrade kaufbar mit genug Splittern")
	check(gs.upgrade_price("automat") == 240, "Upgrade-Preis verdoppelt sich")
	var sonar_before := int(gs.items["sonar"])
	check(gs.buy_item("sonar"), "Item kaufbar mit genug Splittern")
	check(int(gs.items["sonar"]) == sonar_before + 1, "Kauf erhöht Bestand um 1")
	gs.splitters = 0
	check(not gs.buy_item("sonar"), "Item nicht kaufbar ohne Splitter")
	check(int(gs.items["sonar"]) == sonar_before + 1, "Fehlkauf ändert Bestand nicht")
	gs.items["frost"] = 1
	check(gs.use_item("frost") and int(gs.items["frost"]) == 0, "Item-Nutzung verbraucht Bestand")
	check(not gs.use_item("frost"), "Item-Nutzung bei 0 schlägt fehl")
	# Save-Roundtrip
	gs.splitters = 4321
	gs.stars = {1: 3, 5: 2}
	gs.max_unlocked = 6
	gs.combo = 4
	gs.pool = 12.5
	gs.save_now()
	var gs2 = GameStateScript.new()
	gs2.save_path = "user://test_save.json"
	gs2.pool = 0.0
	gs2._load()
	check(gs2.splitters == 4321, "Save: Splitter geladen")
	check(gs2.get_stars(5) == 2 and gs2.get_stars(1) == 3, "Save: Sterne geladen")
	check(gs2.max_unlocked == 6, "Save: Fortschritt geladen")
	check(gs2.combo == 4, "Save: Combo geladen")
	check(is_equal_approx(gs2.pool, 12.5), "Save: Kasse geladen")
	check(int(gs2.items["sonar"]) == int(gs.items["sonar"]), "Save: Items geladen")
	gs2.pool = 30.7
	var collected: int = gs2.collect_pool()
	check(collected == 30 and gs2.splitters == 4321 + 30, "Kasse einsammeln")
	gs2.free()
	gs.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_save.json"))
