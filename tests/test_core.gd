extends SceneTree
## Headless-Tests: godot --headless --path . -s res://tests/test_core.gd
## Prueft reine Spiellogik (ohne Szenen/Autoloads) fuer Clicker-Version A'.

const LG := preload("res://scripts/level_generator.gd")
const CrackCrateScript := preload("res://scripts/crack_crate.gd")
const GameStateScript := preload("res://scripts/game_state.gd")
const CrateLibraryScript := preload("res://scripts/crate_library.gd")

var fails: int = 0

func check(cond: bool, name: String) -> void:
	if cond:
		print("PASS  %s" % name)
	else:
		fails += 1
		print("FAIL  %s" % name)

func _init() -> void:
	_test_generator()
	_test_milestones()
	_test_crack_crate()
	_test_coin_math()
	_test_upgrades()
	_test_momentum()
	_test_starter_economy()
	_test_progress_and_collection()
	_test_idle_and_save()
	_test_autoclicker()
	_test_auto_hammer_modules()
	_test_auto_batch()
	_test_glitches()
	_test_crate_styles()
	print("TESTS %s (failures=%d)" % ["PASS" if fails == 0 else "FAIL", fails])
	quit(0 if fails == 0 else 1)

func _test_generator() -> void:
	check(str(LG.generate(1)["type"]) == "normal", "Kiste 1 ist normale Kiste")
	check(int(LG.generate(1)["hp"]) == 3, "Kiste 1: 3 HP (bricht in 3 Taps)")
	check(LG.tier_for(1) == 0 and LG.tier_for(5) == 0, "Kiste 1-5 = Tier 0")
	check(LG.tier_for(6) == 1 and LG.tier_for(10) == 1, "Kiste 6-10 = Tier 1")
	check(LG.tier_for(26) == 5, "Kiste 26 = Tier 5")
	var a: Dictionary = LG.generate(9)
	var b: Dictionary = LG.generate(9)
	check(str(a) == str(b), "Kiste 9 deterministisch")
	check(str(LG.generate(7)["type"]) == "golden" and str(LG.generate(14)["type"]) == "golden", "Alle 7 Kisten golden")
	check(str(LG.generate(6)["type"]) == "fragile" and str(LG.generate(12)["type"]) == "fragile", "Alle 6 Kisten fragile")
	check(str(LG.generate(11)["type"]) == "tnt" and str(LG.generate(22)["type"]) == "tnt", "Alle 11 Kisten TNT")
	check(str(LG.generate(13)["type"]) == "normal", "Kiste 13 normal")
	# Fragile = halbe HP (aufgerundet), mind. 1
	var f6: Dictionary = LG.generate(6)
	check(int(f6["hp"]) == maxi(1, int(ceil(float(LG.base_hp_for(6)) * 0.5))), "Fragile-Kiste hat halbe HP (%d)" % int(f6["hp"]))
	# HP waechst ueberlinear mit Tieren; Kiste 1 bleibt 3
	check(int(LG.generate(1)["hp"]) == 3 and int(LG.generate(2)["hp"]) == 3, "Tier-0-Kisten bleiben bei 3 HP")
	check(LG.base_hp_for(51) > 3 * LG.base_hp_for(26), "HP waechst ueberlinear (Tier 10 > 3x Tier 5)")
	var d5: Dictionary = LG.generate(5)
	var d26: Dictionary = LG.generate(26)
	check(int(d26["coins_per_hit"]) > int(d5["coins_per_hit"]), "Coins pro Hit steigen mit Tier")
	check(int(d26["break_bonus"]) > int(d5["break_bonus"]), "Break-Bonus steigt mit Tier")

func _test_milestones() -> void:
	var m1: Dictionary = LG.next_milestone(1, 6)
	check(str(m1["kind"]) == "autoclicker" and int(m1["crate"]) == 6, "Meilenstein ab Kiste 1: Auto-Hammer bei 6")
	var m6: Dictionary = LG.next_milestone(6, 6)
	check(str(m6["kind"]) == "type" and str(m6["value"]) == "golden" and int(m6["crate"]) == 7, "Meilenstein ab Kiste 6: goldene Kiste 7")
	var m10: Dictionary = LG.next_milestone(10, 6)
	check(str(m10["kind"]) == "type" and str(m10["value"]) == "tnt" and int(m10["crate"]) == 11, "Meilenstein ab Kiste 10: TNT 11")
	var m15: Dictionary = LG.next_milestone(15, 6)
	check(str(m15["kind"]) == "tier" and int(m15["crate"]) == 16 and int(m15["value"]) == 4, "Meilenstein ab Kiste 15: Tier 4 bei 16")

func _test_crack_crate() -> void:
	var c = CrackCrateScript.new()
	c.setup(LG.generate(1))
	check(c.hp_max == 3 and c.hp == 3 and not c.is_solved(), "CrackCrate Start: 3 HP")
	var r1: Dictionary = c.apply_hit(1)
	check(int(r1["hp"]) == 2 and not bool(r1["broken"]) and c.damage_done == 1, "Hit 1: 2 HP, nicht gebrochen")
	check(is_equal_approx(float(r1["progress"]), 1.0 / 3.0), "Hit 1: Progress 1/3")
	var r2: Dictionary = c.apply_hit(1)
	check(int(r2["hp"]) == 1 and not bool(r2["broken"]) and c.damage_done == 2, "Hit 2: 1 HP")
	var r3: Dictionary = c.apply_hit(1)
	check(int(r3["hp"]) == 0 and bool(r3["broken"]) and c.is_solved(), "Hit 3: gebrochen")
	check(is_equal_approx(float(r3["progress"]), 1.0), "Progress nach Bruch = 1")
	var after: Dictionary = c.apply_hit(1)
	check(bool(after["broken"]) and c.damage_done == 3, "Hit nach Bruch aendert nichts")
	# Ueberkill / grosser Schaden
	var c2 = CrackCrateScript.new()
	c2.setup(LG.generate(10))
	var rd: Dictionary = c2.apply_hit(99)
	check(bool(rd["broken"]) and int(rd["hp"]) == 0, "Grosser Schaden bricht sofort")
	check(int(rd["damage_done"]) == 99 and is_equal_approx(float(rd["progress"]), 1.0), "Progress gedeckelt bei 1")
	# Mindestschaden 1
	var c3 = CrackCrateScript.new()
	c3.setup(LG.generate(1))
	var rmin: Dictionary = c3.apply_hit(0)
	check(int(rmin["hp"]) == 2, "Schaden 0 zaehlt als 1")

func _test_coin_math() -> void:
	var data := {"coins_per_hit": 2, "break_bonus": 6, "type": "normal"}
	check(LG.hit_coins(data, 1.0, 1.0, false, false) == 2, "Hit-Coins Basis 2")
	check(LG.hit_coins(data, 1.0, 1.0, true, false) == 6, "Crit verdreifacht Hit-Coins")
	check(LG.hit_coins(data, 1.0, 1.0, false, true) == 1, "Auto-Hammer halbiert Coins")
	check(LG.hit_coins(data, 1.5, 1.0, false, false) == 3, "Coin-Upgrade multipliziert")
	check(LG.hit_coins(data, 1.0, 1.5, false, false) == 3, "Momentum-Multiplikator wirkt")
	check(LG.hit_coins(data, 1.0, 1.0, false, false) >= 1, "Hit-Coins nie unter 1")
	check(LG.break_coins(data, 1.0) == 6, "Break-Bonus normal 6")
	check(LG.break_coins(data, 1.5) == 9, "Break-Bonus mit Coin-Upgrade")
	check(LG.break_coins({"break_bonus": 6, "type": "golden"}, 1.0) == 18, "Goldene Kiste: 3x Break-Bonus")
	check(LG.break_coins({"break_bonus": 6, "type": "tnt"}, 1.0) == 12, "TNT-Kiste: 2x Break-Bonus")

func _test_upgrades() -> void:
	var gs = GameStateScript.new()
	gs.save_path = "user://test_save.json"
	check(gs.damage_per_hit() == 1, "Startschaden 1 pro Tap")
	check(is_equal_approx(gs.coin_multiplier(), 1.0), "Start-Coin-Multiplikator x1.0")
	check(gs.upgrade_price("damage") == 15, "Hammer-Upgrade Basispreis 15")
	check(not gs.buy_upgrade("damage"), "Kauf ohne Splitter schlaegt fehl")
	check(gs.cheapest_upgrade_price(1) == 15, "Billigstes Upgrade initial 15")
	check(not gs.can_buy_any(1), "Ohne Splitter kein kaufbares Upgrade")
	gs.splitters = 15
	check(gs.can_buy_any(1), "Mit 15 Splittern ist ein Upgrade kaufbar")
	check(gs.buy_upgrade("damage"), "Hammer-Upgrade kaufbar mit 15")
	check(gs.damage_per_hit() == 2 and gs.splitters == 0, "Kauf: +1 Schaden, 15 weg")
	check(gs.upgrade_price("damage") == 23, "Hammer-Preis steigt (23)")
	gs.splitters = 25
	check(gs.upgrade_price("coin") == 25, "Späne-Upgrade Basispreis 25")
	check(gs.buy_upgrade("coin"), "Späne-Upgrade kaufbar")
	check(is_equal_approx(gs.coin_multiplier(), 1.25), "Coin-Upgrade: x1.25 pro Stufe")
	gs.splitters = 100
	check(gs.upgrade_price("autoclicker") == 25, "Auto-Hammer Basispreis 25")
	check(not gs.buy_upgrade("autoclicker", 5), "Auto-Hammer gesperrt vor Kiste 6")
	check(gs.buy_upgrade("autoclicker", 6), "Auto-Hammer ab Kiste 6 kaufbar")
	check(is_equal_approx(gs.autoclicker_interval(), 1.0), "Auto-Hammer Lv 1: alle 1.0 s")
	gs.splitters = 1000
	check(gs.buy_upgrade("autoclicker", 6), "Auto-Hammer Lv 2 kaufbar")
	check(gs.autoclicker_interval() < 1.0, "Auto-Hammer Lv 2 schneller")
	gs.upgrades["autoclicker"] = 60
	check(gs.autoclicker_interval() > 0.0 and gs.autoclicker_interval() < 0.001, "Auto-Intervall sinkt endlos (Lv 60)")
	check(gs.upgrade_price("autoclicker") > 25, "Auto-Hammer-Preis steigt")
	check(not gs.buy_upgrade("gibtsnicht", 99), "Unbekannter Upgrade-Key schlaegt fehl")
	gs.free()

func _test_momentum() -> void:
	var gs = GameStateScript.new()
	check(is_equal_approx(gs.momentum_multiplier(0.0), 1.0), "Momentum 0 => x1.0")
	check(is_equal_approx(gs.momentum_multiplier(2.5), 1.5), "Momentum 2.5 => x1.5")
	check(is_equal_approx(gs.momentum_multiplier(5.0), 2.0), "Momentum 5 => x2.0")
	check(is_equal_approx(gs.momentum_multiplier(99.0), 2.0), "Momentum gedeckelt auf x2.0")
	check(gs.MOMENTUM_DECAY > 0.0 and gs.MOMENTUM_DECAY < 1.0, "Momentum klingt langsam ab")
	gs.free()

func _test_starter_economy() -> void:
	## Erste sinnvolle Entscheidung (Hammer-Upgrade) muss nach wenigen Kisten moeglich sein.
	var gs = GameStateScript.new()
	gs.save_path = "user://test_save.json"
	var mom := 0.0
	var coins := 0
	for lvl in [1, 2]:
		var data: Dictionary = LG.generate(lvl)
		var c = CrackCrateScript.new()
		c.setup(data)
		while not c.is_solved():
			mom = clampf(mom + gs.MOMENTUM_MANUAL_GAIN, 0.0, gs.MOMENTUM_MAX)
			coins += LG.hit_coins(data, gs.coin_multiplier(), gs.momentum_multiplier(mom), false, false)
			c.apply_hit(gs.damage_per_hit())
		coins += LG.break_coins(data, gs.coin_multiplier())
	check(coins >= gs.upgrade_price("damage"), "Nach Kiste 2 ist das erste Upgrade bezahlbar (%d >= %d)" % [coins, gs.upgrade_price("damage")])
	gs.free()

func _test_progress_and_collection() -> void:
	var gs = GameStateScript.new()
	gs.save_path = "user://test_save.json"
	gs.max_unlocked = 1
	gs.collected = {}
	check(gs.max_unlocked == 1, "Start: naechste Kiste 1")
	gs.record_break(1, 0)
	check(gs.max_unlocked == 2, "Kiste 1 gebrochen => weiter mit Kiste 2")
	check(gs.collection_count() == 1 and gs.collected.has(0), "Sammlung zaehlt Modell 0")
	gs.record_break(1, 0)
	check(gs.max_unlocked == 2 and gs.collection_count() == 1, "Wiederholung aendert Fortschritt/Sammlung nicht")
	gs.max_unlocked = 6
	check(gs.autoclicker_unlocked(1), "Auto-Hammer ab Kiste 6 (max_unlocked 6) freigeschaltet")
	gs.max_unlocked = 1
	check(not gs.autoclicker_unlocked(5) and gs.autoclicker_unlocked(6), "Auto-Hammer: Kiste 5 nein, Kiste 6 ja")
	gs.max_unlocked = 9
	check(gs.madness_tier() == 2, "Fortschritt 9 => Madness-Tier 2")
	gs.max_unlocked = 999
	check(gs.madness_tier() == 8, "Fortschritt 999 => Madness-Tier max 8")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_save.json"))
	gs.free()

func _test_idle_and_save() -> void:
	var gs = GameStateScript.new()
	gs.save_path = "user://test_save.json"
	gs.splitters = 0
	gs.pool = 0.0
	gs.upgrades = {"damage": 0, "coin": 0, "autoclicker": 0}
	gs.idle = {"automat": 0, "value": 0, "offline": 0}
	check(is_equal_approx(gs.automat_crate_rate(), 0.0), "Idle: ohne Automat 0 Kisten/Min")
	gs.idle["automat"] = 2
	gs.idle["value"] = 2
	check(is_equal_approx(gs.automat_crate_rate(), 2.0), "Idle: Automat Lv 2 => 2 Kisten/Min")
	check(is_equal_approx(gs.crate_value(), 20.0), "Idle: Wert Lv 2 => 20 Splitters/Kiste (Tier 0)")
	gs.max_unlocked = 100
	check(gs.idle_progress_tier() == 19, "Idle: Kiste 100 => Progress-Tier 19")
	check(is_equal_approx(gs.crate_value(), 172.0), "Idle: Wert skaliert mit Tier (Lv 2 @ Tier 19 => 172)")
	gs.max_unlocked = 1
	gs.idle["automat"] = 0
	gs.idle["value"] = 0
	check(gs.upgrade_price("automat") == 120, "Idle-Upgrade Preis Lv 0 = 120")
	gs.splitters = 1000
	check(gs.buy_upgrade("automat"), "Idle-Upgrade kaufbar")
	check(gs.upgrade_price("automat") == 240, "Idle-Upgrade-Preis verdoppelt sich")
	check(is_equal_approx(gs.offline_cap_hours(), 2.0), "Offline-Kappe Basis 2 h")
	gs.pool = 30.7
	gs.pending_offline = 5
	var collected_pool: int = gs.collect_pool()
	check(collected_pool == 30 and int(gs.pool) == 0, "Kasse einsammeln")
	check(gs.pending_offline == 0, "Kasse einsammeln loescht Offline-Hinweis")
	# Save-Roundtrip v2
	gs.splitters = 4321
	gs.max_unlocked = 7
	gs.collected = {3: true, 5: true}
	gs.upgrades = {"damage": 2, "coin": 1, "autoclicker": 2}
	gs.idle = {"automat": 1, "value": 2, "offline": 1}
	gs.settings["lang"] = "de"
	gs.pool = 12.5
	gs.save_now()
	var gs2 = GameStateScript.new()
	gs2.save_path = "user://test_save.json"
	gs2.pool = 0.0
	gs2._load()
	check(gs2.splitters == 4321, "Save: Splitters geladen")
	check(gs2.max_unlocked == 7, "Save: Fortschritt geladen")
	check(gs2.collection_count() == 2 and gs2.collected.has(3) and gs2.collected.has(5), "Save: Sammlung geladen")
	check(int(gs2.upgrades["damage"]) == 2 and int(gs2.upgrades["coin"]) == 1 and int(gs2.upgrades["autoclicker"]) == 2, "Save: Upgrades geladen")
	check(int(gs2.idle["automat"]) == 1 and int(gs2.idle["value"]) == 2 and int(gs2.idle["offline"]) == 1, "Save: Idle geladen")
	check(is_equal_approx(gs2.pool, 12.5), "Save: Kasse geladen")
	check(bool(gs2.settings.get("vibration", false)) and not bool(gs2.settings.get("reduce_motion", true)), "Save: Accessibility-Defaults vorhanden")
	# Reset
	gs2.reset_all()
	check(gs2.splitters == 0 and gs2.max_unlocked == 1 and gs2.collection_count() == 0, "Reset setzt Fortschritt zurueck")
	check(gs2.damage_per_hit() == 1 and int(gs2.upgrades["autoclicker"]) == 0, "Reset setzt Upgrades zurueck")
	gs2.free()
	gs.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_save.json"))
	# Migration alter v1-Save (auto-clicker in idle, keine collected/upgrades)
	var f := FileAccess.open("user://test_save_v1.json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": 1, "splitters": 77, "max_unlocked": 4, "idle": {"automat": 0, "value": 0, "offline": 0, "autoclicker": 2}, "settings": {"lang": "en"}}))
	f.close()
	var gs3 = GameStateScript.new()
	gs3.save_path = "user://test_save_v1.json"
	gs3._load()
	check(gs3.splitters == 77 and gs3.max_unlocked == 4, "v1-Save: Basiswerte geladen")
	check(int(gs3.upgrades["autoclicker"]) == 2, "v1-Save: Auto-Clicker-Level migriert")
	check(gs3.collection_count() == 3 and gs3.collected.has(2), "v1-Save: Sammlung aus Fortschritt gefuellt (3/25)")
	check(bool(gs3.settings.get("vibration", false)) and not bool(gs3.settings.get("reduce_motion", true)), "v1-Save: neue Settings-Defaults")
	gs3.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_save_v1.json"))

func _test_auto_hammer_modules() -> void:
	var gs = GameStateScript.new()
	gs.save_path = "user://test_save.json"
	# --- Speed: wirklich endlos, kein 0.05-s-Cap; Intervall sinkt mit jeder Stufe ---
	gs.upgrades["autoclicker"] = 23
	var i23: float = gs.autoclicker_interval()
	gs.upgrades["autoclicker"] = 24
	var i24: float = gs.autoclicker_interval()
	gs.upgrades["autoclicker"] = 25
	var i25: float = gs.autoclicker_interval()
	check(i23 > 0.012 and i23 < 0.013, "Auto-Hammer Lv 23: 0.0127 s")
	check(i24 < i23 and i24 > 0.010, "Auto-Hammer Lv 24: 0.0104 s (schneller als Lv 23)")
	check(i25 < i24 and i25 > 0.008, "Auto-Hammer Lv 25: 0.00854 s (weiter schneller)")
	gs.splitters = gs.upgrade_price("autoclicker")
	var lv_before_speed: int = gs.upgrade_level("autoclicker")
	check(gs.buy_upgrade("autoclicker", 6) and gs.upgrade_level("autoclicker") == lv_before_speed + 1, "Auto-Hammer endlos kaufbar (Lv 26)")
	gs.upgrades["autoclicker"] = 60
	check(gs.autoclicker_interval() > 0.0 and gs.autoclicker_interval() < 0.001, "Lv 60: Intervall weiter gesunken, kein 0.05-s-Cap")
	gs.upgrades["autoclicker"] = 58
	var i58: float = gs.autoclicker_interval()
	gs.upgrades["autoclicker"] = 59
	var i59: float = gs.autoclicker_interval()
	gs.upgrades["autoclicker"] = 60
	var i60: float = gs.autoclicker_interval()
	check(i58 > i59 and i59 > i60 and i58 < 0.0005 and i60 > 0.0, "Speed sinkt jenseits Lv 58 weiter (kein 0.0005-s-Floor)")
	check(gs.auto_damage_per_hit() == gs.damage_per_hit(), "Speed gibt keinen versteckten Schadensbonus (nur Tempo)")
	# --- Heavy Auto-Hammer ---
	gs.upgrades["autoclicker"] = 0
	gs.upgrades["auto_power"] = 0
	check(gs.auto_damage_per_hit() == gs.damage_per_hit(), "Auto-Schaden = Hammer-Schaden initial")
	check(not gs.buy_upgrade("auto_power", 5), "Heavy Auto-Hammer gesperrt vor Kiste 6")
	gs.splitters = 99999999
	check(gs.buy_upgrade("auto_power", 6), "Heavy Auto-Hammer ab Kiste 6 kaufbar")
	check(gs.auto_power_bonus() == 1 and gs.auto_damage_per_hit() == gs.damage_per_hit() + 1, "Heavy Auto-Hammer: +1 Auto-Schaden")
	check(gs.upgrade_price("auto_power") == 51, "Heavy Auto-Hammer Preis steigt (51)")
	gs.upgrades["damage"] = 10
	gs.upgrades["auto_power"] = 10
	check(gs.auto_damage_per_hit() == 102, "Heavy skaliert x1,25 pro Stufe (Lv 10: 102)")
	gs.upgrades["damage"] = 0
	gs.upgrades["auto_power"] = 0
	# --- Auto Glint: endlos, Lv4 jeder Hit Crit, danach +1x Multiplikator ---
	gs.upgrades["auto_crit"] = 0
	check(gs.auto_crit_every() == 0 and gs.auto_crit_mult() == 3, "Auto-Glint initial aus (x3)")
	check(not gs.buy_upgrade("auto_crit", 5), "Auto-Glint gesperrt vor Kiste 6")
	check(gs.buy_upgrade("auto_crit", 6) and gs.auto_crit_every() == 4, "Auto-Glint Lv 1: jeder 4. Hit Crit")
	check(gs.buy_upgrade("auto_crit", 6) and gs.auto_crit_every() == 3, "Auto-Glint Lv 2: jeder 3. Hit Crit")
	check(gs.buy_upgrade("auto_crit", 6) and gs.auto_crit_every() == 2, "Auto-Glint Lv 3: jeder 2. Hit Crit")
	check(gs.buy_upgrade("auto_crit", 6) and gs.auto_crit_every() == 1 and gs.auto_crit_mult() == 3, "Auto-Glint Lv 4: jeder Hit Crit x3")
	check(gs.buy_upgrade("auto_crit", 6) and gs.auto_crit_every() == 1 and gs.auto_crit_mult() == 4, "Auto-Glint Lv 5: jeder Hit Crit x4 (kein MAX)")
	check(gs.buy_upgrade("auto_crit", 6) and gs.auto_crit_mult() == 5, "Auto-Glint Lv 6: Crit x5 (endlos)")
	check(gs.upgrade_price("auto_crit") > 290, "Auto-Glint-Preis steigt ueber Lv 3 hinaus")
	gs.upgrades["auto_crit"] = 15
	check(gs.auto_crit_mult() > 20, "Auto-Glint skaliert endlos (Lv 15: x81)")
	# --- Twin Hammers: endlos +1 Extra-Treffer pro Stufe ---
	gs.upgrades["auto_twin"] = 0
	check(gs.auto_twin_hits() == 0, "Twin Hammers initial 0")
	check(not gs.buy_upgrade("auto_twin", 5), "Twin Hammers gesperrt vor Kiste 6")
	check(gs.buy_upgrade("auto_twin", 6) and gs.auto_twin_hits() == 1, "Twin Hammers Lv 1: +1 Extra-Hit")
	check(gs.buy_upgrade("auto_twin", 6) and gs.auto_twin_hits() == 2, "Twin Hammers Lv 2: +2 Extra-Hits")
	check(gs.buy_upgrade("auto_twin", 6) and gs.auto_twin_hits() == 3, "Twin Hammers Lv 3: +3 Extra-Hits (kein MAX)")
	check(gs.auto_twin_hits() == gs.upgrade_level("auto_twin"), "Twin-Hits = Level (endlos)")
	check(gs.upgrade_price("auto_twin") > 225, "Twin-Hammers-Preis steigt nach Lv 2")
	# --- Alte Saves bekommen neue Modul-Keys mit 0 ---
	var saved_up: Dictionary = {"damage": 1, "coin": 0, "autoclicker": 4}
	gs.save_path = "user://test_save_auto.json"
	gs.upgrades = saved_up.duplicate()
	gs.save_now()
	var gs2 = GameStateScript.new()
	gs2.save_path = "user://test_save_auto.json"
	gs2._load()
	check(int(gs2.upgrades.get("auto_power", -1)) == 0 and int(gs2.upgrades.get("auto_crit", -1)) == 0 and int(gs2.upgrades.get("auto_twin", -1)) == 0, "Alter Save: neue Auto-Module starten auf 0")
	gs2.free()
	gs.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_save_auto.json"))

func _test_auto_batch() -> void:
	var gs = GameStateScript.new()
	gs.save_path = "user://test_save.json"
	gs.upgrades = {"damage": 0, "coin": 0, "autoclicker": 58, "auto_power": 0, "auto_crit": 0, "auto_twin": 0}
	check(is_equal_approx(gs.auto_batch_damage(0, 10), 10.0), "Batch-Schaden 10 Schwünge ohne Crit/Twin = 10")
	gs.upgrades["auto_crit"] = 1
	check(is_equal_approx(gs.auto_batch_damage(0, 8), 12.0), "Batch-Schaden Crit-Muster: 2 Crits + 6 normal = 12")
	check(is_equal_approx(gs.auto_batch_damage(3, 1), 3.0), "Batch-Schaden Crit-Phase ab Schwung 3 = Crit")
	gs.upgrades["auto_crit"] = 4
	check(is_equal_approx(gs.auto_batch_damage(0, 10), 30.0), "Batch-Schaden Lv 4: jeder Hit Crit x3 = 30")
	gs.upgrades["auto_crit"] = 0
	gs.upgrades["auto_twin"] = 2
	check(is_equal_approx(gs.auto_batch_damage(0, 5), 15.0), "Batch-Schaden Twin Lv 2: 1 + 2*1 je Schwung = 15")
	gs.free()

func _test_glitches() -> void:
	check(is_equal_approx(LG.weirdness_for(10), 0.0), "Weirdness Kiste 10 = 0")
	check(LG.weirdness_for(20) > 0.0 and LG.weirdness_for(20) < 0.2, "Weirdness Kiste 20 niedrig")
	check(is_equal_approx(LG.weirdness_for(140), 1.0), "Weirdness ab Kiste 140 = 1")
	check(is_equal_approx(LG.weirdness_for(190), 1.0), "Weirdness Kiste 190 bleibt 1")
	check(is_equal_approx(LG.crate_flow_delay_for(1), 1.04), "Kisten-Flow frueh: 1.04 s")
	check(is_equal_approx(LG.crate_flow_delay_for(140), 0.26), "Kisten-Flow Kiste 140: 0.26 s")
	check(LG.crate_flow_delay_for(200) < 0.26 and LG.crate_flow_delay_for(200) > 0.12, "Kisten-Flow sinkt ab Kiste 140 weiter")
	check(LG.crate_flow_delay_for(360) >= 0.12 and LG.crate_flow_delay_for(360) < 0.125, "Kisten-Flow Kiste 360: ~0.12 s")
	check(is_equal_approx(LG.crate_flow_delay_for(999), 0.12), "Kisten-Flow bleibt am 0.12-s-Floor")
	var gs = GameStateScript.new()
	gs.save_path = "user://test_save.json"
	check(bool(gs.settings.get("glitches", false)), "Visual-Glitch-Setting default an")
	gs.free()

func _test_crate_styles() -> void:
	check(CrateLibraryScript.count() == 25, "25 Kisten-Modelle")
	check(CrateLibraryScript.style_for_index(0) == "default", "Present = Default-Stil")
	check(CrateLibraryScript.style_for_index(2) == "realistic", "Wooden = Photo-Real")
	check(CrateLibraryScript.style_for_index(4) == "comic", "Medic = Comic")
	check(CrateLibraryScript.style_for_index(7) == "blueprint", "Safe = Blueprint")
	check(CrateLibraryScript.style_for_index(9) == "pencil", "Cardboard = Pencil")
	check(CrateLibraryScript.style_for_index(14) == "neon", "Neon = Neon")
	check(CrateLibraryScript.style_for_index(15) == "pixel", "Toy Box = Pixel")
	check(CrateLibraryScript.style_for_index(23) == "hologram", "Crystal = Hologram")
	check(CrateLibraryScript.style_for_index(24) == "default", "Mystery = Default-Stil")

func _test_autoclicker() -> void:
	var gs = GameStateScript.new()
	gs.save_path = "user://test_save.json"
	gs.max_unlocked = 1
	gs.upgrades = {"damage": 0, "coin": 0, "autoclicker": 0}
	check(not gs.autoclicker_unlocked(5), "Auto-Hammer gesperrt vor Kiste 6")
	check(gs.autoclicker_unlocked(6), "Auto-Hammer ab Kiste 6 freigeschaltet")
	check(is_equal_approx(gs.autoclicker_interval(), 0.0), "Ohne Kauf kein Auto-Intervall")
	gs.free()
