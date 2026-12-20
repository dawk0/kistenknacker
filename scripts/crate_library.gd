class_name CrateLibrary
extends RefCounted
## Lädt die 25 Blender-Kisten-Modelle (GLB, res://assets/crates/) und wählt sie deterministisch pro Kiste.

const DIR := "res://assets/crates/"
const MODEL_COUNT := 25
## Special graphical styles per model name (default = candy/glossy).
## Stil-Kisten: Kiste 3 (wooden/realistic), 5 (medic/comic), 8 (safe/blueprint), 10 (cardboard/pencil),
## 15 (neon), 16 (toy_box/pixel), 24 (crystal/hologram; zugleich fragile).
const STYLES := {
	"wooden": "realistic",
	"medic": "comic",
	"cardboard": "pencil",
	"neon": "neon",
	"toy_box": "pixel",
	"safe": "blueprint",
	"crystal": "hologram",
}

static var _scenes: Dictionary = {}
static var _names: Array = []
static var _loaded: bool = false

static func _ensure() -> void:
	if _loaded:
		return
	_loaded = true
	var f := FileAccess.open(DIR + "manifest.json", FileAccess.READ)
	if f == null:
		return
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_ARRAY:
		return
	for entry in parsed:
		if typeof(entry) == TYPE_DICTIONARY:
			_names.append(str(entry.get("name", "")))

static func count() -> int:
	_ensure()
	return maxi(MODEL_COUNT, _names.size())

static func name_of(idx: int) -> String:
	_ensure()
	if idx >= 0 and idx < _names.size():
		return str(_names[idx])
	return "crate_%d" % idx

static func display_name(idx: int) -> String:
	## Anzeigename für die Sammlung/Neue-Kiste-Feier (z. B. "weapon_box" -> "WEAPON BOX").
	return name_of(idx).replace("_", " ").to_upper()

static func scene_for(idx: int) -> PackedScene:
	_ensure()
	var n := count()
	var i := ((idx % n) + n) % n
	if _scenes.has(i):
		return _scenes[i]
	var path := DIR + name_of(i) + ".glb"
	var sc: PackedScene = null
	if ResourceLoader.exists(path):
		sc = load(path) as PackedScene
	_scenes[i] = sc
	return sc

static func style_for_index(idx: int) -> String:
	_ensure()
	return str(STYLES.get(name_of(idx), "default"))

static func index_for_level(level: int) -> int:
	## Deterministisch sequenziell durch alle 25 Modelle: Kiste 1 = present, 2 = santa,
	## 3 = wooden, 4 = weapon_box, 5 = medic, ... Kiste 26 = wieder present.
	## So fuellt sich die Sammlung von Anfang an und alle 25 Modelle kommen garantiert.
	return posmod(maxi(1, level) - 1, count())

static func instantiate(idx: int) -> Node3D:
	var sc := scene_for(idx)
	if sc == null:
		return null
	return sc.instantiate() as Node3D
