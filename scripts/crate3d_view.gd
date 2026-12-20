class_name Crate3DView
extends Control
## 3D-Kiste (Clicker, Version A'): Drag dreht nur per User (kein Autospin, keine Auto-Rotation).
## - Jeder Tap (schon bei Pointer-Down!) ist ein Hammerschlag an der echten Modell-Oberflaeche:
##   Crack-Decal waechst an der Tap-Stelle, Kiste ruckt, Label "-N" / "CRIT! x3".
## - Sichtbarer goldener Glint (Gluehstern) erscheint periodisch auf einer zugewandten Flaeche:
##   Treffer darauf = 3x Schaden (Crit) + Gold-Effekt.
## - auto_hit() fuer den Auto-Hammer: trifft automatisch, nie Crit, halbe Splitters.
## - Bei 0 HP zerfaellt das Modell in seine Einzelteile (Explosion).
## Kein Timer, keine versteckten Zellen, kein HEISS/KALT.

signal struck(info: Dictionary)      # {auto, crit, damage, broken, hp, hp_max, damage_done, progress}
signal glint_appeared                # goldener Glint ist neu erschienen (SFX)

const VIEW_SIZE := 660
const YAW := 0.55
const PITCH := 0.25
const PALETTES := [
	{"rim": Color("7cf2ff")},
	{"rim": Color("ff7ad9")},
	{"rim": Color("ffe45e")},
	{"rim": Color("ffa94f")},
]
const TYPE_PALETTES := {
	"golden": {"rim": Color("ffd23f")},
	"fragile": {"rim": Color("7cf2ff")},
	"tnt": {"rim": Color("ff5a3c")},
}
const STYLE_IDS := {
	"default": 0, "comic": 1, "pencil": 2, "neon": 3, "pixel": 4,
	"blueprint": 5, "realistic": 6, "hologram": 7,
}
const HINT_FONT := "res://assets/fonts/TitanOne-Regular.ttf"
const FACES := [
	{"n": Vector3(0, 0, 1), "r": Vector3(1, 0, 0), "u": Vector3(0, 1, 0)},    # 0 +Z
	{"n": Vector3(0, 0, -1), "r": Vector3(-1, 0, 0), "u": Vector3(0, 1, 0)},  # 1 -Z
	{"n": Vector3(1, 0, 0), "r": Vector3(0, 0, -1), "u": Vector3(0, 1, 0)},   # 2 +X
	{"n": Vector3(-1, 0, 0), "r": Vector3(0, 0, 1), "u": Vector3(0, 1, 0)},   # 3 -X
	{"n": Vector3(0, 1, 0), "r": Vector3(1, 0, 0), "u": Vector3(0, 0, -1)},   # 4 +Y
	{"n": Vector3(0, -1, 0), "r": Vector3(1, 0, 0), "u": Vector3(0, 0, 1)},   # 5 -Y
]
const GLINT_DURATION := 4.8
const GLINT_FIRST_DELAY := 1.0
const BASE_CAMERA_DIST := 5.8
const AUTO_FX_INTERVAL := 0.18
const ZOOM_MIN := 0.72
const ZOOM_MAX := 1.9
const ZOOM_STEP := 0.12
const ZOOM_SMOOTH := 14.0
static var remembered_zoom: float = 1.0

static var _glint_tex: ImageTexture

var crate: CrackCrate
var model_index: int = 0
var crate_type: String = "normal"
var style: String = "default"
var palette: Dictionary = PALETTES[0]
var yaw: float = YAW
var pitch: float = PITCH
var manual_damage: int = 1
var auto_damage: int = 1
var explode_duration: float = 0.92
var weirdness: float = 0.0
var _weird_seed: int = 1
var _weird_scale: Vector3 = Vector3.ONE
var _weird_tilt: Vector3 = Vector3.ZERO
var _weird_offset: Vector3 = Vector3.ZERO
var _ghost_root: Node3D
var _ghost_mat: StandardMaterial3D
var _ghost_base_pos: Vector3 = Vector3.ZERO

var _container: SubViewportContainer
var _viewport: SubViewport
var _camera: Camera3D
var _root: Node3D
var _half: Vector3 = Vector3.ONE         # halbe Modell-AABB (lokal, Godot-Achsen)
var _parts: Array = []                   # [{node, home_pos, home_rot}]
var _opened: bool = false
var _t: float = 0.0
var _pressing: bool = false
var _touch_mode: bool = false
var _pointer_index: int = 0
var _last_pos: Vector2 = Vector2.ZERO
var _yaw_vel: float = 0.0
var _pitch_vel: float = 0.0
var _zoom: float = 1.0
var _zoom_target: float = 1.0
var _touches: Dictionary = {}
var _pinch_dist: float = 0.0
var _pinch_zoom_start: float = 1.0
var _pinch_active: bool = false
var _madness: bool = false
var _glow: OmniLight3D
var _font: Font
var _jolt_amp: float = 0.0
var _jolt_t: float = 0.0
var _crack_decals: Array = []            # [{node, anchor}]
var _glint_node: Sprite3D
var _glint_active: bool = false
var _glint_enabled: bool = true
var _glint_anchor: Vector3 = Vector3.ZERO
var _glint_radius: float = 0.45
var _glint_time: float = 0.0
var _glint_cooldown: float = GLINT_FIRST_DELAY
var _auto_fx_cd: float = 0.0
var _hit_labels: Array = []
var _env: Environment
var _key_light: DirectionalLight3D
var _post_rect: ColorRect

func _init(c: CrackCrate) -> void:
	crate = c
	custom_minimum_size = Vector2(VIEW_SIZE, VIEW_SIZE)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_touch_mode = OS.has_feature("mobile")

func set_palette_index(i: int, ctype: String = "normal") -> void:
	## Waehlt Modell (deterministisch pro Kistennummer) + Rim-Licht-Palette (Typ faerbt).
	model_index = CrateLibrary.index_for_level(i)
	crate_type = ctype
	if TYPE_PALETTES.has(ctype):
		palette = TYPE_PALETTES[ctype]
	else:
		palette = PALETTES[abs(i) % PALETTES.size()]

func set_style(s: String) -> void:
	## Grafischer Stil dieser Kiste: default, realistic, comic, pencil, neon, pixel, blueprint, hologram.
	style = s if STYLE_IDS.has(s) else "default"

func set_madness(on: bool) -> void:
	## Madness-Modus: Regenbogen-Gluehen pulsiert (Kiste dreht sich NICHT von allein).
	_madness = on

func set_weirdness(w: float, level_seed: int = 1) -> void:
	## Late-Game: die Kiste selbst wird kaputt — verzerrte Proportionen, Schieflage,
	## Versatz und (ab ~0,25) ein flackerndes Neon-Ghost-Echo. Rein visuell, Raycast/Drag bleiben intakt.
	weirdness = clampf(w, 0.0, 1.0)
	_weird_seed = level_seed
	if weirdness <= 0.02:
		_weird_scale = Vector3.ONE
		_weird_tilt = Vector3.ZERO
		_weird_offset = Vector3.ZERO
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = level_seed * 7919 + 131
	var s := weirdness * 0.38
	_weird_scale = Vector3(
		clampf(1.0 + rng.randf_range(-s, s), 0.62, 1.55),
		clampf(1.0 + rng.randf_range(-s, s), 0.62, 1.55),
		clampf(1.0 + rng.randf_range(-s, s), 0.62, 1.55))
	_weird_tilt = Vector3(
		rng.randf_range(-0.18, 0.18) * weirdness,
		rng.randf_range(-0.18, 0.18) * weirdness,
		rng.randf_range(-0.28, 0.28) * weirdness)
	_weird_offset = Vector3(
		rng.randf_range(-0.10, 0.10) * weirdness,
		rng.randf_range(-0.08, 0.08) * weirdness,
		0.0)

func _ready() -> void:
	_zoom = clampf(remembered_zoom, ZOOM_MIN, ZOOM_MAX)
	_zoom_target = _zoom
	_build_viewport()
	_build_environment()
	_build_model()
	if _root != null:
		_root.scale = _weird_scale
	_apply_style()

# --- Szenenaufbau ---------------------------------------------------------

func _build_viewport() -> void:
	_container = SubViewportContainer.new()
	_container.stretch = true
	_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_container)
	_container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_viewport = SubViewport.new()
	_viewport.size = Vector2i(VIEW_SIZE, VIEW_SIZE)
	_viewport.own_world_3d = true
	_viewport.transparent_bg = true
	_viewport.msaa_3d = Viewport.MSAA_4X
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_container.add_child(_viewport)
	_camera = Camera3D.new()
	_camera.fov = 34.0
	_camera.position = Vector3(0, 0, BASE_CAMERA_DIST / _zoom)
	_camera.current = true
	_viewport.add_child(_camera)

func _build_environment() -> void:
	var env := Environment.new()
	_env = env
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1.0, 0.96, 1.0)
	env.ambient_light_energy = 0.5
	var we := WorldEnvironment.new()
	we.environment = env
	_viewport.add_child(we)
	var key := DirectionalLight3D.new()
	_key_light = key
	key.rotation_degrees = Vector3(-38, 30, 0)
	key.light_energy = 1.15
	key.light_color = Color(1.0, 0.97, 0.93)
	_viewport.add_child(key)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(26, -140, 0)
	fill.light_energy = 0.55
	fill.light_color = palette.get("rim", Color(0.49, 0.95, 1.0))
	_viewport.add_child(fill)
	var back := DirectionalLight3D.new()
	back.rotation_degrees = Vector3(-10, 180, 0)
	back.light_energy = 0.4
	back.light_color = Color(1.0, 0.6, 0.9)
	_viewport.add_child(back)
	_glow = OmniLight3D.new()
	_glow.position = Vector3(0, 0.3, 1.8)
	_glow.light_energy = 0.0
	_glow.omni_range = 6.0
	_viewport.add_child(_glow)

func _build_model() -> void:
	_root = Node3D.new()
	_root.rotation = Vector3(PITCH, YAW, 0.0)
	_viewport.add_child(_root)
	var inst: Node3D = CrateLibrary.instantiate(model_index)
	if inst == null:
		inst = Node3D.new()
		var fb := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(1.7, 1.5, 1.7)
		fb.mesh = bm
		var fm := StandardMaterial3D.new()
		fm.albedo_color = Color("ff5fa8")
		fm.roughness = 0.2
		fb.material_override = fm
		inst.add_child(fb)
	var collected: Array = []
	_collect_meshes(inst, Transform3D.IDENTITY, collected)
	if collected.is_empty():
		inst.free()
		return
	var acc := AABB()
	var first := true
	for item in collected:
		var mi: MeshInstance3D = item["mi"]
		var t: Transform3D = item["xf"]
		var a: AABB = t * mi.mesh.get_aabb()
		if first:
			acc = a
			first = false
		else:
			acc = acc.merge(a)
	var center := acc.get_center()
	_half = Vector3(maxf(acc.size.x * 0.5, 0.15), maxf(acc.size.y * 0.5, 0.15), maxf(acc.size.z * 0.5, 0.15))
	for item in collected:
		var mi0: MeshInstance3D = item["mi"]
		mi0.owner = null
		var par := mi0.get_parent()
		if par != null:
			par.remove_child(mi0)
	for item in collected:
		var mi: MeshInstance3D = item["mi"]
		var t: Transform3D = item["xf"]
		t.origin -= center
		var c: Vector3 = mi.mesh.get_aabb().get_center()
		var pivot := Node3D.new()
		var ppos: Vector3 = t.origin + t.basis * c
		pivot.position = ppos
		_root.add_child(pivot)
		pivot.add_child(mi)
		mi.transform = Transform3D(t.basis, -c)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_parts.append({"node": pivot, "home_pos": ppos, "home_rot": Vector3.ZERO})
		var shape: Shape3D = mi.mesh.create_trimesh_shape()
		if shape != null:
			var body := StaticBody3D.new()
			body.collision_layer = 1
			body.collision_mask = 0
			var cs := CollisionShape3D.new()
			cs.shape = shape
			body.add_child(cs)
			mi.add_child(body)
	if weirdness > 0.25:
		_build_ghost_echo(collected, center)
	inst.free()

func _build_ghost_echo(collected: Array, center: Vector3) -> void:
	## Kaputtes Neon-Echo der Kiste: leicht versetzt/verkippt, flackert und verschwindet beim Bruch mit.
	if _root == null or collected.is_empty():
		return
	_ghost_root = Node3D.new()
	_root.add_child(_ghost_root)
	_ghost_mat = StandardMaterial3D.new()
	_ghost_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var hue := 0.52 if (_weird_seed % 2 == 0) else 0.88
	_ghost_mat.albedo_color = Color.from_hsv(hue, 0.78, 1.0, 0.18 + 0.20 * weirdness)
	_ghost_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ghost_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	for item in collected:
		var src: MeshInstance3D = item["mi"]
		if src == null or src.mesh == null:
			continue
		var gm := MeshInstance3D.new()
		gm.mesh = src.mesh
		gm.material_override = _ghost_mat
		gm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var t: Transform3D = item["xf"]
		gm.transform = Transform3D(t.basis, t.origin - center)
		_ghost_root.add_child(gm)
	var echo := 0.12 + 0.18 * weirdness
	var side := 1.0 if (_weird_seed % 2 == 0) else -1.0
	_ghost_base_pos = Vector3(echo * side, -echo * 0.45, echo * 0.35)
	_ghost_root.position = _ghost_base_pos
	_ghost_root.rotation = Vector3(0.16 * weirdness, 0.24 * weirdness * side, 0.20 * weirdness)
	_ghost_root.scale = Vector3(1.0 + 0.04 * weirdness, 1.0 - 0.03 * weirdness, 1.0)

func _collect_meshes(node: Node, xf: Transform3D, out: Array) -> void:
	var cur := xf
	if node is Node3D:
		cur = xf * (node as Node3D).transform
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		out.append({"mi": node, "xf": cur})
	for ch in node.get_children():
		_collect_meshes(ch, cur, out)

func _apply_style() -> void:
	## Wendet den grafischen Stil an: Post-Process-Shader + (bei realistic) PBR-Holz/Metall-Materialien.
	if style == "default":
		return
	if style == "realistic":
		# Kein Overlay: PBR-Holz/Metall + echte Schatten, Hintergrund bleibt der Candy-Gradient.
		_apply_realistic_materials()
		if _key_light != null:
			_key_light.shadow_enabled = true
			_key_light.shadow_blur = 1.5
		if _env != null:
			_env.ambient_light_energy = 0.35
		return
	# Stil-Panels: SubViewport mit Chroma-Key-Gruen als Hintergrund (nicht transparent),
	# damit der Post-Shader Kiste und Hintergrund sicher trennt; das Panel ist deckend.
	_viewport.transparent_bg = false
	if _env != null:
		_env.background_mode = Environment.BG_COLOR
		_env.background_color = Color(0.0, 1.0, 0.0, 1.0)
	_build_style_post()

func _build_style_post() -> void:
	var shader_path := "res://assets/shaders/crate_style.gdshader"
	if not ResourceLoader.exists(shader_path):
		return
	var shader: Shader = load(shader_path)
	if shader == null or _viewport == null:
		return
	var layer := CanvasLayer.new()
	layer.layer = 10
	_viewport.add_child(layer)
	var rect := ColorRect.new()
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.position = Vector2.ZERO
	rect.size = Vector2(VIEW_SIZE, VIEW_SIZE)
	rect.color = Color.WHITE
	var sm := ShaderMaterial.new()
	sm.shader = shader
	sm.set_shader_parameter("style", int(STYLE_IDS.get(style, 0)))
	sm.set_shader_parameter("resolution", Vector2(VIEW_SIZE, VIEW_SIZE))
	rect.material = sm
	layer.add_child(rect)
	_post_rect = rect

func _apply_realistic_materials() -> void:
	var shader_path := "res://assets/shaders/realistic_material.gdshader"
	if not ResourceLoader.exists(shader_path) or _root == null:
		return
	var shader: Shader = load(shader_path)
	if shader == null:
		return
	var meshes: Array = []
	_collect_mesh_instances(_root, meshes)
	for item in meshes:
		var mi: MeshInstance3D = item
		if mi.mesh == null or mi.mesh.get_surface_count() <= 0:
			continue
		var src: Material = mi.mesh.surface_get_material(0)
		var tint := Color(0.52, 0.31, 0.16)
		var metal := false
		if src is StandardMaterial3D:
			var smat: StandardMaterial3D = src
			tint = Color(smat.albedo_color.r, smat.albedo_color.g, smat.albedo_color.b)
			metal = smat.metallic > 0.35 or String(src.resource_name).to_lower().contains("nail")
		if metal:
			tint = Color(0.62, 0.64, 0.68)
		var sm := ShaderMaterial.new()
		sm.shader = shader
		sm.set_shader_parameter("tint", tint)
		sm.set_shader_parameter("woodiness", 0.0 if metal else 1.0)
		sm.set_shader_parameter("metallic", 1.0 if metal else 0.0)
		sm.set_shader_parameter("roughness_base", 0.32 if metal else 0.58)
		mi.material_override = sm

func _collect_mesh_instances(node: Node, out: Array) -> void:
	if node is MeshInstance3D:
		out.append(node)
	for ch in node.get_children():
		_collect_mesh_instances(ch, out)

func _hint_font() -> Font:
	if _font == null:
		if ResourceLoader.exists(HINT_FONT):
			_font = load(HINT_FONT)
		else:
			_font = ThemeDB.fallback_font
	return _font

# --- Kamera-/Billboard-Helfer ---------------------------------------------

func _camera_offset_point(anchor_local: Vector3, dist: float) -> Vector3:
	## Schiebt einen lokalen Ankerpunkt um `dist` in Kamerarichtung vor die Oberflaeche.
	if _root == null or _camera == null:
		return anchor_local
	var world_anchor: Vector3 = _root.transform * anchor_local
	var dir_w: Vector3 = _camera.global_position - world_anchor
	if dir_w.length() < 0.001:
		return anchor_local
	dir_w = dir_w.normalized()
	return _root.transform.affine_inverse() * (world_anchor + dir_w * dist)

func _surface_point(sample_local: Vector3, n_local: Vector3) -> Vector3:
	## Sucht per Physik-Raycast die echte Modelloberflaeche nahe `sample_local`.
	if _camera == null or _root == null:
		return sample_local
	var world := _camera.get_world_3d()
	if world == null:
		return sample_local
	var space := world.direct_space_state
	if space == null:
		return sample_local
	var inv := _root.transform.affine_inverse()
	var n_world: Vector3 = (_root.transform.basis * n_local).normalized()
	var origin_w: Vector3 = _root.transform * (sample_local + n_local * 0.9)
	var q := PhysicsRayQueryParameters3D.create(origin_w, origin_w - n_world * 1.8, 1)
	var hit: Dictionary = space.intersect_ray(q)
	if not hit.is_empty():
		return inv * (hit["position"] as Vector3)
	return sample_local

func _face_sample_local(face: int, u: int, v: int) -> Vector3:
	## Mittelpunkt einer 2x2-Zelle auf der AABB-Flaeche (normalisiert, Kantenlaenge 1).
	var f: Dictionary = FACES[face]
	var n: Vector3 = f["n"]
	var r: Vector3 = f["r"]
	var upv: Vector3 = f["u"]
	var cp: Vector3 = n * 0.5 + r * ((float(u) + 0.5) * 0.5 - 0.5) + upv * ((float(v) + 0.5) * 0.5 - 0.5)
	return Vector3(cp.x * 2.0 * _half.x, cp.y * 2.0 * _half.y, cp.z * 2.0 * _half.z)

func _visible_faces() -> Array:
	var out: Array = []
	if _root == null or _camera == null:
		return [0]
	var center_world: Vector3 = _root.transform * Vector3.ZERO
	var to_cam: Vector3 = _camera.global_position - center_world
	if to_cam.length() < 0.001:
		return [0]
	to_cam = to_cam.normalized()
	for i in 6:
		var n: Vector3 = FACES[i]["n"]
		var nw: Vector3 = (_root.transform.basis * n).normalized()
		if nw.dot(to_cam) > 0.12:
			out.append(i)
	if out.is_empty():
		out.append(0)
	return out

# --- Animation ------------------------------------------------------------

func jolt(strength: float = 1.0) -> void:
	## Kisten-Ruckler bei einem Treffer. Kleine Werte fuer normale Hits, grosse fuer Crit/Bruch.
	if _opened:
		return
	_jolt_amp = maxf(_jolt_amp, strength)
	_jolt_t = 0.22

func _process(delta: float) -> void:
	_t += delta
	if _auto_fx_cd > 0.0:
		_auto_fx_cd = maxf(0.0, _auto_fx_cd - delta)
	if _camera != null and not is_equal_approx(_zoom, _zoom_target):
		_zoom = lerpf(_zoom, _zoom_target, minf(1.0, delta * ZOOM_SMOOTH))
		if absf(_zoom - _zoom_target) < 0.001:
			_zoom = _zoom_target
		_camera.position.z = BASE_CAMERA_DIST / _zoom
	if not _opened:
		if not _pressing:
			yaw += _yaw_vel * delta
			pitch = clampf(pitch + _pitch_vel * delta, -1.5, 1.5)
		else:
			_yaw_vel = lerpf(_yaw_vel, 0.0, minf(1.0, delta * 10.0))
			_pitch_vel = lerpf(_pitch_vel, 0.0, minf(1.0, delta * 10.0))
		var damp := pow(0.05, delta)
		_yaw_vel *= damp
		_pitch_vel *= damp
	# kein Autospin — nur Jolt-Shake + sanftes Bobben
	var jitter := Vector3.ZERO
	var jpos := Vector3.ZERO
	if _jolt_t > 0.0 and not _opened:
		_jolt_t = maxf(0.0, _jolt_t - delta)
		var k := (_jolt_t / 0.22) * _jolt_amp
		jitter = Vector3(randf_range(-1.0, 1.0) * 0.045 * k, randf_range(-1.0, 1.0) * 0.055 * k, randf_range(-1.0, 1.0) * 0.03 * k)
		jpos = Vector3(randf_range(-1.0, 1.0) * 0.04 * k, randf_range(-1.0, 1.0) * 0.05 * k, 0.0)
	elif _jolt_t <= 0.0:
		_jolt_amp = 0.0
	if _root != null:
		if _opened:
			_root.rotation = Vector3(pitch + _weird_tilt.x, yaw + _weird_tilt.y, _weird_tilt.z)
			_root.position = _weird_offset
		else:
			var wob := 0.0
			if weirdness > 0.02:
				wob = sin(_t * (2.4 + weirdness * 4.0) + float(_weird_seed) * 0.7) * 0.04 * weirdness
			_root.rotation = Vector3(pitch + jitter.x + _weird_tilt.x, yaw + jitter.y + _weird_tilt.y, jitter.z + _weird_tilt.z)
			_root.position = Vector3(_weird_offset.x + jpos.x, _weird_offset.y + jpos.y + sin(_t * 1.2) * 0.04 + wob, _weird_offset.z)
	if _ghost_root != null and is_instance_valid(_ghost_root) and _ghost_mat != null and not _opened and weirdness > 0.25:
		var flick := 0.55 + 0.45 * sin(_t * (8.0 + weirdness * 10.0) + float(_weird_seed) * 0.9)
		_ghost_mat.albedo_color.a = (0.18 + 0.22 * weirdness) * flick
		_ghost_root.position = _ghost_base_pos * (0.72 + 0.28 * flick)
	if _madness and not _opened and _glow != null:
		_glow.light_color = Color.from_hsv(fmod(_t * 0.35, 1.0), 0.7, 1.0)
		_glow.light_energy = 2.2 + 1.0 * sin(_t * 9.0)
	elif _glow != null:
		_glow.light_energy = 0.0
	_update_billboards()
	_update_glint(delta)

# --- Glint (goldener Schwachpunkt) ---------------------------------------

static func _get_glint_texture() -> ImageTexture:
	if _glint_tex == null:
		var n := 64
		var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 0, 0, 0))
		for y in n:
			for x in n:
				var px := (float(x) - 31.5) / 31.5
				var py := (float(y) - 31.5) / 31.5
				var r := sqrt(px * px + py * py)
				var core := clampf(1.0 - r * 3.0, 0.0, 1.0)
				var hsp := clampf(1.0 - absf(px) * 7.5, 0.0, 1.0) * clampf(1.0 - absf(py) * 1.15, 0.0, 1.0)
				var vsp := clampf(1.0 - absf(py) * 7.5, 0.0, 1.0) * clampf(1.0 - absf(px) * 1.15, 0.0, 1.0)
				var a := clampf(maxf(core, maxf(hsp, vsp)) * 1.45, 0.0, 1.0)
				if a > 0.0:
					var warm := clampf(core * 1.2, 0.0, 1.0)
					img.set_pixel(x, y, Color(1.0, 0.86 + 0.14 * warm, 0.35 + 0.55 * warm, a))
		_glint_tex = ImageTexture.create_from_image(img)
	return _glint_tex

func _update_glint(delta: float) -> void:
	if _opened or not _glint_enabled or crate == null:
		if _glint_node != null and is_instance_valid(_glint_node):
			_clear_glint()
		return
	if _glint_active:
		_glint_time -= delta
		if _glint_time <= 0.0:
			_clear_glint()
			_glint_cooldown = randf_range(2.8, 4.5)
			return
		if _glint_node != null and is_instance_valid(_glint_node):
			var pulse := 0.9 + 0.16 * sin(_t * 10.0)
			_glint_node.scale = Vector3.ONE * pulse
			_glint_node.modulate = Color(1.0, 0.93, 0.38, 0.86 + 0.14 * sin(_t * 10.0))
			_glint_node.position = _camera_offset_point(_glint_anchor, 0.10)
	else:
		_glint_cooldown -= delta
		if _glint_cooldown <= 0.0:
			_spawn_glint()

func _spawn_glint() -> void:
	if _root == null or _opened:
		return
	var faces := _visible_faces()
	var face: int = int(faces[randi() % faces.size()])
	var u := randi() % 2
	var v := randi() % 2
	var n: Vector3 = FACES[face]["n"]
	var sample := _face_sample_local(face, u, v)
	_glint_anchor = _surface_point(sample, n)
	_glint_radius = maxf(0.30, minf(_half.x, minf(_half.y, _half.z)) * 0.55)
	if _glint_node == null or not is_instance_valid(_glint_node):
		_glint_node = Sprite3D.new()
		_glint_node.texture = _get_glint_texture()
		_glint_node.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_glint_node.shaded = false
		_glint_node.no_depth_test = false
		_glint_node.double_sided = true
		_glint_node.pixel_size = 0.0058
		_glint_node.render_priority = 2
		_glint_node.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		_root.add_child(_glint_node)
	_glint_node.position = _camera_offset_point(_glint_anchor, 0.10)
	_glint_node.scale = Vector3.ONE
	_glint_node.modulate = Color(1.0, 0.93, 0.38, 1.0)
	_glint_active = true
	_glint_time = GLINT_DURATION
	glint_appeared.emit()

func _clear_glint() -> void:
	if _glint_node != null and is_instance_valid(_glint_node):
		_glint_node.queue_free()
	_glint_node = null
	_glint_active = false

# --- Crack-Decals + Labels ------------------------------------------------

func _add_crack_decal(anchor_local: Vector3, progress: float, crit: bool) -> void:
	if _root == null:
		return
	var stage := clampi(int(ceil(clampf(progress, 0.01, 1.0) * 3.0)), 1, 3)
	var base_size := maxf(minf(_half.x, minf(_half.y, _half.z)) * 1.18, 0.44)
	var sizes := [0.95, 1.4, 1.85]
	var qs: float = base_size * float(sizes[stage - 1]) * (1.25 if crit else 1.0)
	var q := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(qs, qs)
	q.mesh = qm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var tex_path := "res://assets/decals/crack_stage%d.png" % stage
	if ResourceLoader.exists(tex_path):
		mat.albedo_texture = load(tex_path)
	mat.albedo_color = Color.WHITE if not crit else Color(1.0, 0.95, 0.78)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.billboard_keep_scale = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.render_priority = 1
	q.material_override = mat
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_root.add_child(q)
	_crack_decals.append({"node": q, "anchor": anchor_local})
	# max. 7 Decals gleichzeitig (Performance + lesbar)
	while _crack_decals.size() > 7:
		var old: Dictionary = _crack_decals.pop_front()
		var on: Node = old.get("node", null)
		if on != null and is_instance_valid(on):
			on.queue_free()

func _update_billboards() -> void:
	var alive: Array = []
	for d in _crack_decals:
		var n: Node = d.get("node", null)
		if n != null and is_instance_valid(n):
			(n as Node3D).position = _camera_offset_point(d["anchor"], 0.07)
			alive.append(d)
	_crack_decals = alive

func _clear_decals() -> void:
	for d in _crack_decals:
		var n: Node = d.get("node", null)
		if n != null and is_instance_valid(n):
			n.queue_free()
	_crack_decals.clear()

func _prune_hit_labels() -> void:
	var alive: Array = []
	for n in _hit_labels:
		if n != null and is_instance_valid(n) and not (n as Node).is_queued_for_deletion():
			alive.append(n)
	_hit_labels = alive

func _show_hit_label(p_local: Vector3, text: String, color: Color, big: bool, tiny: bool = false) -> void:
	_prune_hit_labels()
	while _hit_labels.size() >= 8:
		var old: Node = _hit_labels.pop_front()
		if old != null and is_instance_valid(old):
			old.queue_free()
	var l := Label3D.new()
	l.text = text
	l.font = _hint_font()
	l.font_size = 52 if tiny else (96 if big else 76)
	l.pixel_size = 0.0028 if tiny else 0.0036
	l.modulate = Color.WHITE
	l.outline_modulate = color.darkened(0.25)
	l.outline_size = 26
	l.shaded = false
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.render_priority = 3
	l.outline_render_priority = 2
	l.line_spacing = 0
	_root.add_child(l)
	_hit_labels.append(l)
	var base_pos := p_local + Vector3(0, 0.24, 0)
	l.position = base_pos
	l.scale = Vector3.ONE * 0.35
	var tw := l.create_tween().set_parallel(true)
	tw.tween_property(l, "scale", Vector3.ONE * (1.16 if big else 1.0), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "position", base_pos + Vector3(0, 0.24, 0), 0.72).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "modulate:a", 0.0, 0.26).set_delay(0.46)
	tw.tween_property(l, "outline_modulate:a", 0.0, 0.26).set_delay(0.46)
	tw.chain().tween_callback(l.queue_free)

func _pop(amount: float) -> void:
	if _root == null:
		return
	var base := _weird_scale if weirdness > 0.02 else Vector3.ONE
	var tw := create_tween()
	tw.tween_property(_root, "scale", base * amount, 0.04)
	tw.tween_property(_root, "scale", base, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

# --- Eingabe: Press = sofortiger Schlag, Drag = drehen (User) -------------

func _set_zoom(target: float) -> void:
	_zoom_target = clampf(target, ZOOM_MIN, ZOOM_MAX)
	remembered_zoom = _zoom_target

func _zoom_by(factor: float) -> void:
	_set_zoom(_zoom_target * factor)

func _touch_distance() -> float:
	if _touches.size() < 2:
		return 0.0
	var pts: Array = _touches.values()
	return (pts[0] as Vector2).distance_to(pts[1] as Vector2)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMagnifyGesture:
		# Trackpad-Pinch (Linux/macOS): factor > 1 = reinzoomen.
		_zoom_by(float(event.factor))
		accept_event()
		return
	if event is InputEventScreenTouch:
		_touch_mode = true
		if event.pressed:
			_touches[event.index] = event.position
			if _touches.size() == 1:
				if not _pressing:
					_pointer_index = event.index
					_pointer_down(event.position)
			elif _touches.size() == 2:
				# Zwei-Finger-Pinch: kein zweiter Schlag, erste Bewegung wird Zoom.
				_pinch_active = true
				_pinch_dist = _touch_distance()
				_pinch_zoom_start = _zoom_target
		else:
			_touches.erase(event.index)
			if _pinch_active:
				if _touches.size() < 2:
					_pinch_active = false
					_pressing = false
					if _touches.size() == 1:
						_pointer_index = int(_touches.keys()[0])
						_last_pos = _touches.values()[0]
			elif _pressing and event.index == _pointer_index:
				_pointer_up()
	elif event is InputEventScreenDrag:
		if _touches.has(event.index):
			_touches[event.index] = event.position
		if _pinch_active and _touches.size() >= 2:
			var d := _touch_distance()
			if _pinch_dist > 0.001:
				_set_zoom(_pinch_zoom_start * (d / _pinch_dist))
		elif _touch_mode and _pressing and event.index == _pointer_index:
			_pointer_move(event.position)
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP or event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			if event.pressed:
				_zoom_by(1.0 + ZOOM_STEP if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 - ZOOM_STEP)
			accept_event()
			return
		if event.button_index == MOUSE_BUTTON_LEFT:
			_touch_mode = false
			if event.pressed:
				if not _pressing:
					_pointer_index = 0
					_pointer_down(event.position)
			else:
				if _pressing and _pointer_index == 0:
					_pointer_up()
	elif event is InputEventMouseMotion and not _touch_mode:
		if _pressing and _pointer_index == 0:
			_pointer_move(event.position)

func _pointer_down(pos: Vector2) -> void:
	if _opened:
		return
	_pressing = true
	_last_pos = pos
	_yaw_vel = 0.0
	_pitch_vel = 0.0
	# Sofortiger Treffer bei Pointer-Down (kein Release-Delay).
	_strike_at(pos, false)

func _pointer_move(pos: Vector2) -> void:
	var d := pos - _last_pos
	_last_pos = pos
	yaw += d.x * 0.008
	pitch = clampf(pitch + d.y * 0.008, -1.5, 1.5)
	_yaw_vel = clampf(d.x * 0.008 * 6.0, -6.0, 6.0)
	_pitch_vel = clampf(d.y * 0.008 * 6.0, -6.0, 6.0)

func _pointer_up() -> void:
	_pressing = false

func _strike_at(pos: Vector2, is_auto: bool) -> bool:
	if crate == null or _opened or _camera == null or _root == null:
		return false
	var vp_pos := pos * (float(VIEW_SIZE) / maxf(size.x, 1.0))
	var origin := _camera.project_ray_origin(vp_pos)
	var dir := _camera.project_ray_normal(vp_pos)
	var hit_local := Vector3.ZERO
	var got := false
	var world := _camera.get_world_3d()
	if world != null:
		var space := world.direct_space_state
		if space != null:
			var q := PhysicsRayQueryParameters3D.create(origin, origin + dir * 100.0, 1)
			var hit: Dictionary = space.intersect_ray(q)
			if not hit.is_empty():
				hit_local = _root.transform.affine_inverse() * (hit["position"] as Vector3)
				got = true
	if not got:
		var inv := _root.transform.affine_inverse()
		var o_local := inv * origin
		var d_local := (inv.basis * dir).normalized()
		var th := _slab_hit(o_local, d_local)
		if th < 0.0:
			return false
		hit_local = o_local + d_local * th
	# Krit nur bei manuellem Tap auf den aktiven goldenen Glint.
	var crit := false
	if not is_auto and _glint_active and _glint_anchor.distance_to(hit_local) <= _glint_radius:
		crit = true
		_clear_glint()
		_glint_cooldown = randf_range(2.2, 3.6)
	var base_dmg := auto_damage if is_auto else manual_damage
	var dmg := maxi(1, base_dmg * (3 if crit else 1))
	_apply_strike(hit_local, is_auto, crit, dmg)
	return true

func auto_hit(crit: bool = false, bonus_damage: int = 0, damage_mult: float = 1.0, crit_mult: int = 3) -> void:
	## Auto-Hammer: trifft automatisch eine sichtbare Flaeche. Crit nur per Auto-Glint-Upgrade,
	## bonus_damage aus Heavy-Auto-Hammer, damage_mult (0.5) von Twin Hammers, crit_mult skaliert Auto-Crit.
	## Visuelle Effekte (Raycast-Surface-Snap, Decal, Label, Pop) sind auf AUTO_FX_INTERVAL gedrosselt,
	## damit Lv-23+-Speed mit Twin-Hits nicht hunderte Labels/Raycasts pro Sekunde erzeugt.
	if crate == null or _opened or _root == null:
		return
	var show_fx := _auto_fx_cd <= 0.0
	var hit_local := Vector3.ZERO
	if show_fx:
		_auto_fx_cd = AUTO_FX_INTERVAL
		var faces := _visible_faces()
		var face: int = int(faces[randi() % faces.size()])
		var n: Vector3 = FACES[face]["n"]
		var sample := _face_sample_local(face, randi() % 2, randi() % 2)
		hit_local = _surface_point(sample, n)
	var base := maxi(1, int(round(float(maxi(1, auto_damage + bonus_damage)) * damage_mult)))
	var dmg := base * (maxi(1, crit_mult) if crit else 1)
	_apply_strike(hit_local, true, crit, dmg, show_fx)

func auto_batch(main_hits: int, crit_hits: int, twin_hits: int, total_damage: int) -> void:
	## Gebuendelter Auto-Hammer-Treffer fuer sehr hohe Late-Game-Raten: ein Strike-Event,
	## Schaden/Coins/Momentum sind in GameState/GameScreen aggregiert; FX bleiben gedrosselt.
	if crate == null or _opened or _root == null or main_hits <= 0:
		return
	var show_fx := _auto_fx_cd <= 0.0
	var hit_local := Vector3.ZERO
	if show_fx:
		_auto_fx_cd = AUTO_FX_INTERVAL
		var faces := _visible_faces()
		var face: int = int(faces[randi() % faces.size()])
		var n: Vector3 = FACES[face]["n"]
		var sample := _face_sample_local(face, randi() % 2, randi() % 2)
		hit_local = _surface_point(sample, n)
	_apply_strike(hit_local, true, crit_hits > 0, maxi(1, total_damage), show_fx, {
		"batch": true,
		"main_hits": main_hits,
		"crit_hits": crit_hits,
		"twin_hits": twin_hits,
	})

func _apply_strike(hit_local: Vector3, is_auto: bool, crit: bool, damage: int, fx_allowed: bool = true, extra_info: Dictionary = {}) -> void:
	if crate == null or _opened:
		return
	var res: Dictionary = crate.apply_hit(damage)
	var broken: bool = bool(res["broken"])
	var progress: float = float(res["progress"])
	var info := {
		"auto": is_auto,
		"crit": crit,
		"damage": damage,
		"broken": broken,
		"hp": int(res["hp"]),
		"hp_max": int(res["hp_max"]),
		"damage_done": int(res["damage_done"]),
		"progress": progress,
	}
	for k in extra_info:
		info[k] = extra_info[k]
	if broken:
		_opened = true
		_jolt_t = 0.0
		_yaw_vel = 0.0
		_pitch_vel = 0.0
		_add_crack_decal(hit_local, 1.0, crit)
		_show_hit_label(hit_local, "CRIT! x3" if crit else "-%d" % damage, Color(1.0, 0.82, 0.25) if crit else Color(1.0, 1.0, 1.0), crit)
		_clear_glint()
		_explode()
		struck.emit(info)
		return
	if fx_allowed:
		_add_crack_decal(hit_local, progress, crit)
		jolt(0.62 if not crit else 1.25)
		_pop(1.045 + (0.05 if crit else 0.0))
		if is_auto:
			# Auto-Hammer: kleine 3D-Labels (die grossen Zahlen kommen als 2D-Floats vom GameScreen)
			if crit:
				_show_hit_label(hit_local, "CRIT! x3", Color(1.0, 0.82, 0.25), false, true)
			else:
				_show_hit_label(hit_local, "-%d" % damage, Color(0.82, 0.93, 1.0), false, true)
		elif crit:
			_show_hit_label(hit_local, "CRIT! x3", Color(1.0, 0.82, 0.25), true)
		else:
			_show_hit_label(hit_local, "-%d" % damage, Color(1.0, 1.0, 1.0), false)
	struck.emit(info)

func _slab_hit(o: Vector3, d: Vector3) -> float:
	## Fallback-Raytest gegen die Modell-AABB (nur wenn Physik-Raycast leer bleibt).
	var tmin := -1e9
	var tmax := 1e9
	for axis in 3:
		var oc: float = o[axis]
		var dc: float = d[axis]
		var h: float = _half[axis]
		if absf(dc) < 1e-6:
			if absf(oc) > h:
				return -1.0
		else:
			var t1 := (-h - oc) / dc
			var t2 := (h - oc) / dc
			if t1 > t2:
				var tmp := t1
				t1 = t2
				t2 = tmp
			tmin = maxf(tmin, t1)
			tmax = minf(tmax, t2)
			if tmin > tmax:
				return -1.0
	if tmax < 0.0:
		return -1.0
	return tmin if tmin > 0.0 else tmax

func _explode() -> void:
	## Kiste zerfaellt in ihre einzelnen Modell-Bauteile: fliegen, taumeln, fallen, schrumpfen.
	var rng := RandomNumberGenerator.new()
	rng.seed = model_index * 7919 + 31
	var dur := maxf(0.08, explode_duration)
	var fly_t := dur * 0.48
	var fall_t := maxf(0.01, dur - fly_t)
	var shrink_delay := dur * 0.41
	var shrink_t := maxf(0.01, dur - shrink_delay)
	_clear_decals()
	if _ghost_root != null and is_instance_valid(_ghost_root):
		var gtw := _ghost_root.create_tween().set_parallel(true)
		gtw.tween_property(_ghost_root, "position", _ghost_root.position + Vector3(1.6, 1.2, 0.5), dur)
		gtw.tween_property(_ghost_root, "rotation", _ghost_root.rotation + Vector3(2.5, -3.5, 1.8), dur)
		gtw.tween_property(_ghost_root, "scale", Vector3.ONE * 0.02, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	for part in _parts:
		var pivot: Node3D = part["node"]
		if not is_instance_valid(pivot):
			continue
		var home_pos: Vector3 = part["home_pos"]
		var home_rot: Vector3 = part["home_rot"]
		var out_dir := home_pos.normalized() if home_pos.length() > 0.05 else Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized()
		var dir := (out_dir + Vector3(rng.randf_range(-0.7, 0.7), rng.randf_range(-0.4, 0.9), rng.randf_range(-0.7, 0.7))).normalized()
		var dist := rng.randf_range(1.1, 2.2)
		var target := home_pos + dir * dist
		var fall := target + Vector3(rng.randf_range(-0.5, 0.5), rng.randf_range(-2.9, -1.7), rng.randf_range(-0.4, 0.8))
		var spin := Vector3(rng.randf_range(-7.0, 7.0), rng.randf_range(-7.0, 7.0), rng.randf_range(-7.0, 7.0))
		var tw_pos := pivot.create_tween()
		tw_pos.tween_property(pivot, "position", target, fly_t).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw_pos.tween_property(pivot, "position", fall, fall_t).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		var tw_rot := pivot.create_tween().set_parallel(true)
		tw_rot.tween_property(pivot, "rotation", home_rot + spin, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw_rot.tween_property(pivot, "scale", Vector3.ONE * 0.01, shrink_t).set_delay(shrink_delay).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
