class_name CrateLibrary
extends RefCounted
## Lädt die 25 Blender-Kisten-Modelle (GLB, res://assets/crates/) und wählt sie deterministisch pro Kiste.

const DIR := "res://assets/crates/"
const MODEL_COUNT := 25
const SHOWCASE := [0, 1, 2, 3, 4]     # present, santa, wooden, weapon_box, medic zuerst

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

static func index_for_level(level: int) -> int:
	## Deterministischer Modellwechsel pro Kistennummer; 1..5 zeigen die Showcase-Modelle.
	if level >= 1 and level <= SHOWCASE.size():
		return int(SHOWCASE[level - 1])
	var h := hash("crate-model:%d" % level)
	return absi(h) % count()

static func instantiate(idx: int) -> Node3D:
	var sc := scene_for(idx)
	if sc == null:
		return null
	return sc.instantiate() as Node3D
