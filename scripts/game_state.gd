extends Node
## Autoload "GameState": Speicherstand, Währung (Splitter), Items, Idle-Automat.

signal splitters_changed(total: int)

const _DEFAULT_SAVE := "user://save.json"

const ITEM_BASE := {"sonar": 40, "frost": 30}
const UPGRADE_BASE := {"automat": 120, "value": 150, "offline": 100, "autoclicker": 60}
const UPGRADE_GROWTH := {"automat": 2.0, "value": 2.0, "offline": 2.0, "autoclicker": 1.65}
const AUTOCLICKER_UNLOCK_LEVEL := 20
const AUTOCLICKER_BASE_INTERVAL := 1.5
const AUTOCLICKER_MIN_INTERVAL := 0.28

var save_path: String = _DEFAULT_SAVE
var splitters: int = 0
var stars: Dictionary = {}          # Kiste -> 1..3
var max_unlocked: int = 1          # nächste Kiste im endlosen Flow
var combo: int = 0                  # Serie von 3-Sterne-Kisten -> MADNESS
var items := {"sonar": 2, "frost": 2}
var idle := {"automat": 0, "value": 0, "offline": 0, "autoclicker": 0}
var settings := {
	"lang": "en",
	"music": true,
	"sfx": true,
	"llm": false,
	"llm_url": "http://127.0.0.1:11434/v1/chat/completions",
	"llm_model": "llama3.2:3b",
	"llm_key": "",
}
var pool: float = 0.0               # vom Automaten gesammelt, noch nicht abgeholt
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
	p.pitch_scale = pitch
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
	## Globale Menü-Musik: läuft über alle Screens hinweg weiter (Menu, Settings, Werkstatt, Spiel).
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
	var rate := automat_crate_rate() * crate_value() / 60.0   # Splitter pro Sekunde
	if rate > 0.0:
		pool += rate * delta

func _exit_tree() -> void:
	save_now()

# --- Idle-Automat ---------------------------------------------------------

func automat_crate_rate() -> float:
	return float(idle.get("automat", 0)) * 0.5   # Kisten pro Minute

func crate_value() -> float:
	return 10.0 * (1.0 + 0.25 * float(idle.get("value", 0)))

func offline_cap_hours() -> float:
	return 2.0 + float(idle.get("offline", 0))

func collect_pool() -> int:
	var amount := int(pool)
	if amount <= 0:
		return 0
	pool -= float(amount)
	add_splitters(amount)
	save_now()
	return amount

# --- Shop -----------------------------------------------------------------

func item_price(item: String) -> int:
	var base: int = int(ITEM_BASE.get(item, 40))
	return int(float(base) * (1.0 + 0.25 * float(items.get(item, 0))))

func buy_item(item: String) -> bool:
	var price := item_price(item)
	if splitters < price:
		return false
	add_splitters(-price)
	items[item] = int(items.get(item, 0)) + 1
	save_now()
	return true

func upgrade_price(key: String) -> int:
	var base: int = int(UPGRADE_BASE.get(key, 100))
	var growth: float = float(UPGRADE_GROWTH.get(key, 2.0))
	return int(float(base) * pow(growth, float(idle.get(key, 0))))

func autoclicker_interval() -> float:
	## Sekunden zwischen automatischen Treffern auf die Riss-Zelle (sinkt pro Stufe).
	var lv := int(idle.get("autoclicker", 0))
	if lv <= 0:
		return 0.0
	return maxf(AUTOCLICKER_MIN_INTERVAL, AUTOCLICKER_BASE_INTERVAL * pow(0.84, float(lv - 1)))

func autoclicker_unlocked(crate_number: int = 1) -> bool:
	## Auto-Clicker wird ab Kiste 20 im Shop freigeschaltet (höchster Fortschritt zählt).
	return maxi(max_unlocked, crate_number) >= AUTOCLICKER_UNLOCK_LEVEL

func buy_upgrade(key: String) -> bool:
	if not idle.has(key):
		return false
	var price := upgrade_price(key)
	if splitters < price:
		return false
	add_splitters(-price)
	idle[key] = int(idle[key]) + 1
	save_now()
	return true

func use_item(item: String) -> bool:
	if int(items.get(item, 0)) <= 0:
		return false
	items[item] = int(items[item]) - 1
	return true

# --- Fortschritt ----------------------------------------------------------

func add_splitters(amount: int) -> void:
	splitters = maxi(0, splitters + amount)
	splitters_changed.emit(splitters)

func get_stars(level: int) -> int:
	return int(stars.get(level, 0))

func record_level(level: int, got_stars: int, reward: int) -> void:
	stars[level] = maxi(get_stars(level), got_stars)
	max_unlocked = maxi(max_unlocked, level + 1)
	add_splitters(reward)
	save_now()

func madness_multiplier() -> int:
	## Combo >= 2 -> Splitter-Multiplikator 1+Combo (max x8)
	return 1 + mini(combo, 7) if combo >= 2 else 1

func madness_tier() -> int:
	## Fortschritt = Madness: steigt alle 4 Kisten, max Tier 8 (Menü-Chaos, Explosionen).
	return clampi(int(float(max_unlocked - 1) / 4.0), 0, 8)

# --- Persistenz -----------------------------------------------------------

func save_now() -> void:
	_last_seen = Time.get_unix_time_from_system()
	var data := {
		"version": 1,
		"splitters": splitters,
		"stars": stars,
		"max_unlocked": max_unlocked,
		"combo": combo,
		"items": items,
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
	splitters = int(data.get("splitters", 0))
	stars = {}
	var saved_stars: Dictionary = data.get("stars", {})
	for k in saved_stars.keys():
		stars[int(k)] = int(saved_stars[k])
	max_unlocked = maxi(1, int(data.get("max_unlocked", 1)))
	combo = maxi(0, int(data.get("combo", 0)))
	var saved_items: Dictionary = data.get("items", {})
	for k in items.keys():
		items[k] = int(saved_items.get(k, items[k]))
	var saved_idle: Dictionary = data.get("idle", {})
	for k in idle.keys():
		idle[k] = int(saved_idle.get(k, idle[k]))
	var saved_settings: Dictionary = data.get("settings", {})
	for k in settings.keys():
		if saved_settings.has(k):
			settings[k] = saved_settings[k]
	pool = float(data.get("pool", 0.0))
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

func item_info(item: String) -> String:
	return Loc.t("item_info_" + item)

func reset_all() -> void:
	splitters = 0
	stars = {}
	max_unlocked = 1
	combo = 0
	items = {"sonar": 2, "frost": 2}
	idle = {"automat": 0, "value": 0, "offline": 0, "autoclicker": 0}
	pool = 0.0
	pending_offline = 0
	save_now()
	splitters_changed.emit(splitters)
