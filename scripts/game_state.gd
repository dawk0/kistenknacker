extends Node
## Autoload "GameState": Speicherstand, Splitters, Upgrades, Sammlung, Idle-Automat.
## Version A': kein Timer/Sterne/Items; Fortschritt = Kisten + Upgrades + Sammlung.

signal splitters_changed(total: int)

const _DEFAULT_SAVE := "user://save.json"

# Upgrade-Kosten: Basis * Wachstum^Level (exponentiell)
const UPGRADE_BASE := {
	"damage": 15, "coin": 25, "autoclicker": 25,
	"auto_power": 35, "auto_crit": 60, "auto_twin": 90,
	"automat": 120, "value": 150, "offline": 100,
}
const UPGRADE_GROWTH := {
	"damage": 1.5, "coin": 1.65, "autoclicker": 1.4,
	"auto_power": 1.45, "auto_crit": 1.6, "auto_twin": 1.5,
	"automat": 2.0, "value": 2.0, "offline": 2.0,
}
const AUTO_UPGRADE_KEYS := ["autoclicker", "auto_power", "auto_crit", "auto_twin"]
const AUTOCLICKER_UNLOCK_LEVEL := 6
const AUTOCLICKER_BASE_INTERVAL := 1.0
const AUTOCLICKER_SPEEDUP := 0.82
const AUTOCLICKER_INTERVAL_FLOOR := 1e-12    # reine Gleitpunkt-/Loop-Bremse (~Lv 140); extrem hohe Raten werden gebuendelt
const AUTO_TWIN_DAMAGE_MULT := 0.5
const COIN_UPGRADE_STEP := 0.25
const MOMENTUM_MAX := 5.0
const MOMENTUM_DECAY := 0.55
const MOMENTUM_MANUAL_GAIN := 1.0
const MOMENTUM_AUTO_GAIN := 0.15
const MOMENTUM_CRIT_BONUS := 0.5
const MOMENTUM_STEP := 0.2

var save_path: String = _DEFAULT_SAVE
var splitters: int = 0
var max_unlocked: int = 1          # naechste Kiste im endlosen Flow (hoechste Kiste + 1)
var collected: Dictionary = {}     # Modell-Index -> true (25er-Sammlung)
var upgrades := {"damage": 0, "coin": 0, "autoclicker": 0, "auto_power": 0, "auto_crit": 0, "auto_twin": 0}
var idle := {"automat": 0, "value": 0, "offline": 0}
var settings := {
	"lang": "en",
	"music": true,
	"sfx": true,
	"reduce_motion": false,
	"vibration": true,
	"glitches": true,
	"llm": false,
	"llm_url": "http://127.0.0.1:11434/v1/chat/completions",
	"llm_model": "llama3.2:3b",
	"llm_key": "",
}
var pool: float = 0.0               # vom Auto-Cracker gesammelt, noch nicht abgeholt
var pending_offline: int = 0

var _last_seen: float = 0.0
var _save_timer: Timer
var _sfx_cache: Dictionary = {}
var _music_player: AudioStreamPlayer

func play_sfx(sfx: String, pitch: float = 1.0, vol_db: float = 0.0) -> void:
	## Spielt einen prozedural generierten Soundeffekt aus res://assets/sfx/ ab.
	if not bool(settings.get("sfx", true)):
		return
	if not _sfx_cache.has(sfx):
		var path := "res://assets/sfx/%s.wav" % sfx
		if not ResourceLoader.exists(path):
			return
		_sfx_cache[sfx] = load(path)
	var stream: AudioStream = _sfx_cache[sfx]
	if stream == null:
		return
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.pitch_scale = maxf(0.05, pitch)
	p.volume_db = vol_db
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()

func _ready() -> void:
	_load()
	Loc.set_lang(str(settings.get("lang", "en")))
	_setup_music()
	update_music()
	_save_timer = Timer.new()
	_save_timer.wait_time = 10.0
	_save_timer.timeout.connect(save_now)
	add_child(_save_timer)
	_save_timer.start()

func _setup_music() -> void:
	## Globale Menue-Musik: laeuft ueber alle Screens hinweg weiter und bleibt in den Settings an.
	var path := "res://assets/music/menu_loop.ogg"
	if not ResourceLoader.exists(path):
		return
	var stream: AudioStream = load(path)
	if stream == null:
		return
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	_music_player = AudioStreamPlayer.new()
	_music_player.name = "Music"
	_music_player.stream = stream
	_music_player.volume_db = -7.0
	add_child(_music_player)

func update_music() -> void:
	if _music_player == null:
		return
	if bool(settings.get("music", true)):
		if not _music_player.playing:
			_music_player.play()
	elif _music_player.playing:
		_music_player.stop()

func _process(delta: float) -> void:
	var rate := automat_crate_rate() * crate_value() / 60.0   # Splitters pro Sekunde (Idle)
	if rate > 0.0:
		pool += rate * delta

func _exit_tree() -> void:
	save_now()

# --- Upgrades / Kampfwerte -------------------------------------------------

func upgrade_level(key: String) -> int:
	if upgrades.has(key):
		return int(upgrades[key])
	return int(idle.get(key, 0))

func _set_level(key: String, value: int) -> void:
	if upgrades.has(key):
		upgrades[key] = value
	elif idle.has(key):
		idle[key] = value

func has_upgrade(key: String) -> bool:
	return upgrades.has(key) or idle.has(key)

func is_auto_upgrade(key: String) -> bool:
	return AUTO_UPGRADE_KEYS.has(key)

func upgrade_price(key: String) -> int:
	var base: int = int(UPGRADE_BASE.get(key, 100))
	var growth: float = float(UPGRADE_GROWTH.get(key, 2.0))
	return maxi(1, int(round(float(base) * pow(growth, float(upgrade_level(key))))))

func buy_upgrade(key: String, current_crate: int = 0) -> bool:
	if not has_upgrade(key):
		return false
	if is_auto_upgrade(key) and not autoclicker_unlocked(current_crate):
		return false
	var price := upgrade_price(key)
	if splitters < price:
		return false
	add_splitters(-price)
	_set_level(key, upgrade_level(key) + 1)
	save_now()
	return true

func cheapest_upgrade_price(current_crate: int = 1) -> int:
	## Billigstes aktuell verfügbares Upgrade (für den "SHOP · BUY!"-Hinweis im HUD).
	var best := mini(upgrade_price("damage"), upgrade_price("coin"))
	if autoclicker_unlocked(current_crate):
		for key in AUTO_UPGRADE_KEYS:
			best = mini(best, upgrade_price(key))
	best = mini(best, upgrade_price("automat"))
	best = mini(best, upgrade_price("value"))
	best = mini(best, upgrade_price("offline"))
	return best

func can_buy_any(current_crate: int = 1) -> bool:
	var best := cheapest_upgrade_price(current_crate)
	return best > 0 and splitters >= best

func damage_per_hit() -> int:
	return 1 + int(upgrades.get("damage", 0))

func auto_damage_per_hit() -> int:
	## Auto-Schaden: Hammer-Schaden × 1,25 pro Heavy-Stufe (mind. +1 pro Stufe), endlos.
	var base := damage_per_hit()
	var lv := int(upgrades.get("auto_power", 0))
	if lv <= 0:
		return base
	return maxi(base + lv, int(round(float(base) * pow(1.25, float(lv)))))

func auto_power_bonus() -> int:
	## Zusatzschaden ueber dem normalen Hammer-Schaden (fuer Crate3DView.auto_hit).
	return maxi(0, auto_damage_per_hit() - damage_per_hit())

func auto_crit_every() -> int:
	## Jeder N-te Auto-Hit wird zum Crit: Lv1=4, Lv2=3, Lv3=2, Lv4+=1 (jeder Hit); 0 = aus.
	var lv := int(upgrades.get("auto_crit", 0))
	if lv <= 0:
		return 0
	return maxi(1, 5 - lv)

func auto_crit_mult() -> int:
	## Crit-Multiplikator der Auto-Glints: x3 bis Lv4, danach ×1,35 pro Stufe (endlos).
	var lv := int(upgrades.get("auto_crit", 0))
	if lv <= 4:
		return 3
	return maxi(3, int(round(3.0 * pow(1.35, float(lv - 4)))))

func auto_twin_hits() -> int:
	## Zusaetzliche Auto-Treffer pro Schwung (Twin Hammers), endlos +1 pro Stufe, je 50 % Schaden.
	return maxi(0, int(upgrades.get("auto_twin", 0)))

func coin_multiplier() -> float:
	return 1.0 + COIN_UPGRADE_STEP * float(upgrades.get("coin", 0))

func momentum_multiplier(momentum: float) -> float:
	## Kontinuierlicher Momentum-Bonus: x1.0 bei 0 bis x2.0 bei vollem Balken.
	return 1.0 + clampf(momentum, 0.0, MOMENTUM_MAX) * MOMENTUM_STEP

func autoclicker_interval() -> float:
	## Sekunden zwischen automatischen Treffern; sinkt endlos pro Stufe (kein Cap, kein MAX).
	## Beispiel: Lv 10 = 0,168 s, Lv 20 = 0,0230 s, Lv 25 = 0,00854 s, Lv 35 = 0,00117 s.
	var lv := int(upgrades.get("autoclicker", 0))
	if lv <= 0:
		return 0.0
	return maxf(AUTOCLICKER_INTERVAL_FLOOR, AUTOCLICKER_BASE_INTERVAL * pow(AUTOCLICKER_SPEEDUP, float(lv - 1)))

func autoclicker_unlocked(crate_number: int = 1) -> bool:
	## Auto-Hammer wird ab Kiste 6 im Shop freigeschaltet (hoechster Fortschritt zaehlt).
	return maxi(max_unlocked, crate_number) >= AUTOCLICKER_UNLOCK_LEVEL

func auto_batch_damage(start_swing: int, swings: int) -> float:
	## Aggregierter Auto-Hammer-Schaden fuer `swings` Schwuerge ab Schwungzaehler `start_swing`
	## (gleiches Crit-Muster wie der Einzel-Loop inkl. Twin-Hits). Fuer sehr hohe Late-Game-Raten.
	if swings <= 0:
		return 0.0
	var every := auto_crit_every()
	var crit_hits := 0
	if every > 0:
		crit_hits = int(floor(float(start_swing + swings) / float(every))) - int(floor(float(start_swing) / float(every)))
	var base := float(maxi(1, auto_damage_per_hit()))
	var twin_each := float(maxi(1, int(round(base * AUTO_TWIN_DAMAGE_MULT))))
	var twin_sum := float(auto_twin_hits()) * twin_each
	var normal_dmg := base + twin_sum
	var crit_dmg := base * float(maxi(1, auto_crit_mult())) + twin_sum
	return float(crit_hits) * crit_dmg + float(swings - crit_hits) * normal_dmg

# --- Idle-Automat (Auto-Cracker) ------------------------------------------

func idle_progress_tier() -> int:
	## Kisten-Tier des hoechsten bereits geknackten Levels (skaliert den Auto-Cracker-Wert).
	var beaten := maxi(0, max_unlocked - 1)
	if beaten <= 1:
		return 0
	return int(float(beaten - 1) / 5.0)

func automat_crate_rate() -> float:
	return float(idle.get("automat", 0)) * 1.0   # +1 Kiste/Min pro Stufe (statt 0.5)

func crate_value() -> float:
	## Auto-Cracker-Wert: Grundwert (10 + 4×Kisten-Tier) × (1 + 0,5×Wert-Stufe).
	return (10.0 + 4.0 * float(idle_progress_tier())) * (1.0 + 0.5 * float(idle.get("value", 0)))

func offline_cap_hours() -> float:
	return 2.0 + float(idle.get("offline", 0))

func collect_pool() -> int:
	var amount := int(pool)
	if amount <= 0:
		return 0
	pool -= float(amount)
	pending_offline = 0
	add_splitters(amount)
	save_now()
	return amount

# --- Fortschritt -----------------------------------------------------------

func add_splitters(amount: int) -> void:
	splitters = maxi(0, splitters + amount)
	splitters_changed.emit(splitters)

func record_break(crate_number: int, model_index: int) -> void:
	max_unlocked = maxi(max_unlocked, crate_number + 1)
	collected[int(model_index)] = true
	save_now()

func collection_count() -> int:
	return collected.size()

func madness_tier() -> int:
	## Fortschritt = Madness: steigt alle 4 Kisten, max Tier 8 (Menue-Chaos, Explosionen).
	return clampi(int(float(max_unlocked - 1) / 4.0), 0, 8)

# --- Persistenz -----------------------------------------------------------

func save_now() -> void:
	_last_seen = Time.get_unix_time_from_system()
	var data := {
		"version": 2,
		"splitters": splitters,
		"max_unlocked": max_unlocked,
		"collected": collected,
		"upgrades": upgrades,
		"idle": idle,
		"settings": settings,
		"pool": pool,
		"last_seen": _last_seen,
	}
	var f := FileAccess.open(save_path, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(data, "\t"))
	f.close()

func _load() -> void:
	if not FileAccess.file_exists(save_path):
		return
	var f := FileAccess.open(save_path, FileAccess.READ)
	if f == null:
		return
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var data: Dictionary = parsed
	splitters = maxi(0, int(data.get("splitters", 0)))
	max_unlocked = maxi(1, int(data.get("max_unlocked", 1)))
	collected = {}
	var saved_col: Dictionary = data.get("collected", {})
	for k in saved_col.keys():
		if bool(saved_col[k]):
			collected[int(k)] = true
	# Migration/Reparatur: alter Save ohne Sammlung -> bereits geknackte Kisten zaehlen als gesammelt.
	if collected.is_empty() and max_unlocked > 1:
		var beaten := mini(25, max_unlocked - 1)
		for i in beaten:
			collected[i] = true
	var saved_up: Dictionary = data.get("upgrades", {})
	for k in upgrades.keys():
		upgrades[k] = maxi(0, int(saved_up.get(k, upgrades[k])))
	var saved_idle: Dictionary = data.get("idle", {})
	for k in idle.keys():
		idle[k] = maxi(0, int(saved_idle.get(k, idle[k])))
	# Migration alter v1-Saves: auto-clicker lag in idle["autoclicker"].
	if saved_up.is_empty() and int(saved_idle.get("autoclicker", 0)) > 0 and int(upgrades["autoclicker"]) == 0:
		upgrades["autoclicker"] = int(saved_idle.get("autoclicker", 0))
	var saved_settings: Dictionary = data.get("settings", {})
	for k in settings.keys():
		if saved_settings.has(k):
			settings[k] = saved_settings[k]
	pool = maxf(0.0, float(data.get("pool", 0.0)))
	_last_seen = float(data.get("last_seen", 0.0))
	_apply_offline()

func _apply_offline() -> void:
	if _last_seen <= 0.0:
		return
	var minutes: float = (Time.get_unix_time_from_system() - _last_seen) / 60.0
	minutes = minf(minutes, offline_cap_hours() * 60.0)
	if minutes <= 0.0:
		return
	var gain := automat_crate_rate() * crate_value() * minutes
	if gain < 1.0:
		return
	pool += gain
	pending_offline = int(gain)

func set_language(l: String) -> void:
	## Sprache umschalten (en = Default, de optional) + speichern.
	settings["lang"] = l if Loc.LANGS.has(l) else "en"
	Loc.set_lang(str(settings["lang"]))
	save_now()

func reset_all() -> void:
	splitters = 0
	max_unlocked = 1
	collected = {}
	upgrades = {"damage": 0, "coin": 0, "autoclicker": 0, "auto_power": 0, "auto_crit": 0, "auto_twin": 0}
	idle = {"automat": 0, "value": 0, "offline": 0}
	pool = 0.0
	pending_offline = 0
	save_now()
	splitters_changed.emit(splitters)
