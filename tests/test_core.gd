extends SceneTree
## Headless-Tests: godot --headless --path . -s res://tests/test_core.gd
## Prüft reine Spiellogik (ohne Szenen/Autoloads).

const LG := preload("res://scripts/level_generator.gd")
const CrackCrateScript := preload("res://scripts/crack_crate.gd")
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
	_test_crack_crate()
	_test_hint_ai_crack()
	_test_star_and_reward()
	_test_madness_math()
	_test_idle_and_save()
	_test_autoclicker()
	print("TESTS %s (failures=%d)" % ["PASS" if fails == 0 else "FAIL", fails])
	quit(0 if fails == 0 else 1)

func _test_generator() -> void:
	var a: Dictionary = LG.generate(7)
	var b: Dictionary = LG.generate(7)
	check(str(a["type"]) == "crack" and str(b["type"]) == "crack", "Generator liefert nur Riss-Kisten")
	check(is_equal_approx(float(a["limit"]), float(b["limit"])) and str(a["crack"]) == str(b["crack"]) and int(a["hits"]) == int(b["hits"]), "Kiste 7 deterministisch")
	check(LG.hits_for_level(1) == 1, "Kiste 1: 1 Treffer (crackt sofort)")
	check(LG.hits_for_level(12) == 1, "Kiste 12: 1 Treffer")
	check(LG.hits_for_level(13) == 2, "Kiste 13: 2 Treffer")
	check(LG.hits_for_level(25) == 3, "Kiste 25: 3 Treffer")
	check(LG.hits_for_level(109) == 10 and LG.hits_for_level(999) == 10, "Treffer gedeckelt auf 10")
	var grids := {}
	var last_hits := 0
	for lvl in range(1, 180):
		var d: Dictionary = LG.generate(lvl)
		check(str(d["type"]) == "crack", "Kiste %d ist Riss-Kiste" % lvl) if lvl in [1, 50, 179] else null
		var c: Dictionary = d["crack"]
		var n := int(c["grid"])
		if n < 2 or n > 4 or int(c["face"]) < 0 or int(c["face"]) > 5 or int(c["u"]) < 0 or int(c["u"]) >= n or int(c["v"]) < 0 or int(c["v"]) >= n:
			check(false, "Crack-Daten gültig in Kiste %d" % lvl)
		if int(d["hits"]) != LG.hits_for_level(lvl) or int(d["hits"]) < last_hits:
			check(false, "Trefferzahl steigt/gueltig in Kiste %d" % lvl)
		last_hits = int(d["hits"])
		if float(d["limit"]) <= 5.0:
			check(false, "Limit > 5 in Kiste %d" % lvl)
		grids[n] = true
	check(grids.size() >= 3, "Crack-Raster variieren (%d Größen)" % grids.size())
	check(float(LG.generate(13)["limit"]) > float(LG.generate(12)["limit"]), "Mehr Treffer gibt Zeitbonus (Kiste 13 > 12)")

func _test_crack_crate() -> void:
	for lvl in [1, 7, 20, 60]:
		var c0 = CrackCrateScript.new()
		c0.setup(LG.generate(lvl))
		var cands: Array = c0.candidate_ids()
		if cands.size() != 6 * c0.grid * c0.grid or not cands.has(c0.crack_id):
			check(false, "Kandidaten nur sichtbare Flaechen (Kiste %d)" % lvl)
		for cid in cands:
			if c0.id_to_face(int(cid)) < 0 or c0.id_to_face(int(cid)) > 5:
				check(false, "Zelle auf unsichtbarer Flaeche (Kiste %d)" % lvl)
	check(true, "Kandidaten auf allen 6 Flaechen")
	# Kiste 1: 1 Treffer => sofort gebrochen
	var c1 = CrackCrateScript.new()
	c1.setup(LG.generate(1))
	check(c1.hits_needed == 1, "Kiste 1 braucht 1 Treffer")
	var other := -1
	for cid in c1.candidate_ids():
		if int(cid) != c1.crack_id:
			other = int(cid)
			break
	var miss: Dictionary = c1.strike(other)
	check(not bool(miss["hit"]) and not bool(miss["broken"]) and c1.hits_done == 0, "Fehltreffer zaehlt keinen Hit")
	check(not c1.is_revealed() and c1.probes.has(other), "Fehltreffer speichert Feedback, Riss bleibt verborgen")
	check(c1.feedback_level_for_cell(c1.crack_id) == 0, "Riss-Zelle liefert Level 0")
	check(int(miss["level"]) in [1, 2, 3, 4], "Andere Zelle liefert Feedback 1..4")
	var hit: Dictionary = c1.strike(c1.crack_id)
	check(bool(hit["hit"]) and bool(hit["broken"]) and c1.hits_done == 1, "Erster Treffer bricht Kiste 1 sofort")
	check(c1.is_revealed() and c1.is_solved(), "Kiste 1 nach Treffer revealed + solved")
	# Mehrfach-Treffer: Kiste 30 braucht 3 Treffer
	var c2 = CrackCrateScript.new()
	c2.setup(LG.generate(30))
	var need: int = int(c2.hits_needed)
	check(need == 3, "Kiste 30 braucht 3 Treffer")
	var other2 := -1
	for cid in c2.candidate_ids():
		if int(cid) != c2.crack_id:
			other2 = int(cid)
			break
	for i in need:
		var r: Dictionary = c2.strike(c2.crack_id)
		check(bool(r["hit"]) and c2.hits_done == i + 1, "Treffer %d/%d zaehlt" % [i + 1, need])
		check(bool(r["broken"]) == (i + 1 == need), "Bricht erst beim letzten Treffer (%d/%d)" % [i + 1, need])
		check(c2.is_revealed(), "Riss nach Treffer %d sichtbar" % (i + 1))
		if i == 0:
			c2.strike(other2)
			check(c2.hits_done == 1, "Fehltreffer zwischen Hits setzt Fortschritt nicht zurueck")
	check(c2.is_solved(), "Kiste 30 nach 3 Treffern solved")
	var extra: Dictionary = c2.strike(c2.crack_id)
	check(bool(extra["broken"]) and c2.hits_done == need, "Weiterer Treffer nach Bruch aendert nichts")
	# 3D-Geometrie: gegenueberliegende Flaechen weit auseinander
	var c3 = CrackCrateScript.new()
	c3.setup(LG.generate(1))
	var p_crack: Vector3 = c3.cell_pos_by_id(c3.crack_id)
	var p_far: Vector3 = c3.cell_pos_by_id(c3.cell_id(c3.crack_face ^ 1, 0, 0))
	check(p_crack.distance_to(p_far) > 1.0, "Plankenpositionen auf 3D-Wuerfel plausibel")

func _test_hint_ai_crack() -> void:
	var max_probes := 0
	var max_level := 0
	var solved := 0
	var total := 0
	for lvl in range(1, 80):
		var d: Dictionary = LG.generate(lvl)
		total += 1
		var crate = CrackCrateScript.new()
		crate.setup(d)
		var probes := 0
		while not crate.probes.has(crate.crack_id) and probes < crate.candidate_ids().size() + 1:
			var cell: int = HintAIScript.best_probe(crate)
			if not crate.candidate_ids().has(cell) and not crate.probes.has(cell):
				check(false, "Solver schlaegt sichtbare Zelle vor (Kiste %d)" % lvl)
				break
			if crate.probes.has(cell):
				break
			crate.probe(cell)
			probes += 1
		if crate.probes.has(crate.crack_id):
			solved += 1
		if probes > max_probes:
			max_probes = probes
			max_level = lvl
	check(total > 10, "Riss-Kisten getestet (%d)" % total)
	check(solved == total, "KI-Solver findet jeden Riss (%d/%d)" % [solved, total])
	print("  max Probes: %d (Kiste %d)" % [max_probes, max_level])
	check(max_probes <= 10, "KI-Solver braucht <= 10 Proben (max %d)" % max_probes)
	var c2 = CrackCrateScript.new()
	c2.setup(LG.generate(2))
	var other := -1
	for cid in c2.candidate_ids():
		if int(cid) != c2.crack_id:
			other = int(cid)
			break
	c2.probe(other)
	var cands: Array = HintAIScript.consistent_cells(c2)
	check(cands.has(c2.crack_id) and cands.size() < c2.candidate_ids().size(), "Kandidatenmenge enthaelt Riss und schrumpft")
	check(HintAIScript.best_probe(c2) in c2.candidate_ids(), "best_probe liefert sichtbare Zelle")

func _test_star_and_reward() -> void:
	check(LG.stars_for(40.0, 10.0) == 3, "Sternchen: schnell => 3")
	check(LG.stars_for(40.0, 20.0) == 3, "Sternchen: genau 50% => 3")
	check(LG.stars_for(40.0, 30.0) == 2, "Sternchen: 75% => 2")
	check(LG.stars_for(40.0, 39.0) == 1, "Sternchen: knapp => 1")
	check(LG.reward_for(1, 3) > LG.reward_for(1, 1), "Belohnung: mehr Sterne => mehr Splitters")
	check(LG.reward_for(10, 3) > LG.reward_for(1, 3), "Belohnung: hoehere Kiste => mehr Splitters")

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
	check(not gs.items.has("trick") and not gs.items.has("dietrich") and gs.items.has("sonar") and gs.items.has("frost"), "Nur Sonar/Frost-Items vorhanden (Trick entfernt)")
	gs.free()

func _test_idle_and_save() -> void:
	var gs = GameStateScript.new()
	gs.save_path = "user://test_save.json"
	gs.splitters = 0
	gs.pool = 0.0
	gs.combo = 0
	gs.idle = {"automat": 0, "value": 0, "offline": 0, "autoclicker": 0}
	check(is_equal_approx(gs.automat_crate_rate(), 0.0), "Idle: ohne Automat 0 Kisten/Min")
	gs.idle["automat"] = 2
	gs.idle["value"] = 2
	check(is_equal_approx(gs.automat_crate_rate(), 1.0), "Idle: Automat Lv 2 => 1 Kiste/Min")
	check(is_equal_approx(gs.crate_value(), 15.0), "Idle: Wert Lv 2 => 15 Splitters/Kiste")
	gs.idle["automat"] = 0
	check(gs.upgrade_price("automat") == 120, "Upgrade-Preis Lv 0 = 120")
	gs.splitters = 1000
	check(gs.buy_upgrade("automat"), "Upgrade kaufbar mit genug Splittern")
	check(gs.upgrade_price("automat") == 240, "Upgrade-Preis verdoppelt sich")
	var sonar_before := int(gs.items["sonar"])
	check(gs.buy_item("sonar"), "Item kaufbar mit genug Splittern")
	check(int(gs.items["sonar"]) == sonar_before + 1, "Kauf erhoeht Bestand um 1")
	gs.splitters = 0
	check(not gs.buy_item("sonar"), "Item nicht kaufbar ohne Splitter")
	check(int(gs.items["sonar"]) == sonar_before + 1, "Fehlkauf aendert Bestand nicht")
	gs.items["frost"] = 1
	check(gs.use_item("frost") and int(gs.items["frost"]) == 0, "Item-Nutzung verbraucht Bestand")
	check(not gs.use_item("frost"), "Item-Nutzung bei 0 schlaegt fehl")
	# Save-Roundtrip
	gs.splitters = 4321
	gs.stars = {1: 3, 5: 2}
	gs.max_unlocked = 6
	gs.combo = 4
	gs.pool = 12.5
	gs.idle["autoclicker"] = 3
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
	check(int(gs2.idle["autoclicker"]) == 3, "Save: Auto-Clicker-Level geladen")
	gs2.pool = 30.7
	var collected: int = gs2.collect_pool()
	check(collected == 30 and gs2.splitters == 4321 + 30, "Kasse einsammeln")
	gs2.free()
	gs.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_save.json"))

func _test_autoclicker() -> void:
	var gs = GameStateScript.new()
	gs.max_unlocked = 1
	gs.idle = {"automat": 0, "value": 0, "offline": 0, "autoclicker": 0}
	check(not gs.autoclicker_unlocked(19), "Auto-Clicker gesperrt vor Kiste 20")
	check(gs.autoclicker_unlocked(20), "Auto-Clicker ab Kiste 20 freigeschaltet")
	gs.max_unlocked = 25
	check(gs.autoclicker_unlocked(1), "Freischaltung bleibt ueber max_unlocked erhalten")
	check(is_equal_approx(gs.autoclicker_interval(), 0.0), "Ohne Kauf kein Auto-Intervall")
	check(gs.upgrade_price("autoclicker") == 60, "Auto-Clicker Basispreis 60")
	gs.splitters = 10000
	check(gs.buy_upgrade("autoclicker"), "Auto-Clicker kaufbar")
	var i1: float = gs.autoclicker_interval()
	check(is_equal_approx(i1, 1.5), "Auto-Clicker Lv 1 trifft alle 1.5 s")
	var p1: int = gs.upgrade_price("autoclicker")
	check(gs.buy_upgrade("autoclicker"), "Auto-Clicker Lv 2 kaufbar")
	var i2: float = gs.autoclicker_interval()
	check(i2 < i1, "Auto-Clicker Lv 2 ist schneller (%.2f s)" % i2)
	check(gs.upgrade_price("autoclicker") > p1, "Auto-Clicker-Preis steigt")
	gs.idle["autoclicker"] = 50
	check(gs.autoclicker_interval() >= gs.AUTOCLICKER_MIN_INTERVAL, "Auto-Intervall gedeckelt (%.2f s)" % gs.autoclicker_interval())
	gs.free()
