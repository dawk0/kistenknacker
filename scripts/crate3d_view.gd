class_name Crate3DView
extends Control
## 3D-Riss-Kiste (Clicker): Drag dreht die Kiste (User-gesteuert, KEIN Autospin).
## - Tap trifft per Physik-Raycast die echte Modellgeometrie und ordnet den Treffer
##   einer verborgenen Zelle (6 Flächen x grid x grid) zu.
## - Fehltreffer: Distanz-Hinweis (HEISS/WARM/KUEHL/EISKALT) als Label3D.
## - Treffer auf die Riss-Zelle: Kiste ruckt (Jolt), Riss-Mesh waechst, Label "RISS! x/y".
##   Ab crate.hits_needed bricht die Kiste in ihre einzelnen Modell-Bauteile auseinander.
## - auto_hit() wird vom Auto-Clicker-Item benutzt und trifft immer die Riss-Zelle.

signal cell_probed(cell: int)          # Fehltreffer (Distanz-Feedback)
signal crack_hit(info: Dictionary)      # Jeder Treffer auf die Riss-Zelle (auch der letzte)
signal crack_found                      # Kiste gebrochen

const VIEW_SIZE := 620
const YAW := 0.55
const PITCH := 0.25
const PALETTES := [
	{"rim": Color("7cf2ff")},
	{"rim": Color("ff7ad9")},
	{"rim": Color("ffe45e")},
	{"rim": Color("ffa94f")},
]
const HINT_FONT := "res://assets/fonts/TitanOne-Regular.ttf"
const SONAR_COLOR := Color(0.3, 0.8, 1.0)

var crate: CrackCrate
var model_index: int = 0
var palette: Dictionary = PALETTES[0]
var sonar_id: int = -1
var yaw: float = YAW
var pitch: float = PITCH

var _container: SubViewportContainer
var _viewport: SubViewport
var _camera: Camera3D
var _root: Node3D
var _half: Vector3 = Vector3.ONE         # halbe Modell-AABB (lokal, Godot-Achsen)
var _parts: Array = []                   # [{node: Node3D pivot, home_pos: Vector3, home_rot: Vector3}]
var _opened: bool = false
var _t: float = 0.0
var _pressing: bool = false
var _dragged: bool = false
var _touch_mode: bool = false
var _pointer_index: int = 0
var _press_pos: Vector2 = Vector2.ZERO
var _last_pos: Vector2 = Vector2.ZERO
var _yaw_vel: float = 0.0
var _pitch_vel: float = 0.0
var _madness: bool = false
var _glow: OmniLight3D
var _sonar_nodes: Array = []
var _hints: Array = []
var _crack_quad: MeshInstance3D
var _crack_anchor: Vector3 = Vector3.ZERO
var _jolt_amp: float = 0.0
var _jolt_t: float = 0.0
var _font: Font

func _init(c: CrackCrate) -> void:
	crate = c
	custom_minimum_size = Vector2(VIEW_SIZE, VIEW_SIZE)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_touch_mode = OS.has_feature("mobile")

func set_palette_index(i: int) -> void:
	## Wählt Modell (deterministisch pro Kistennummer) + Rim-Licht-Palette.
	model_index = CrateLibrary.index_for_level(i)
	palette = PALETTES[abs(i) % PALETTES.size()]

func set_madness(on: bool) -> void:
	## Madness-Modus: Regenbogen-Glühen pulsiert (Kiste dreht sich NICHT von allein — nur der User dreht).
	_madness = on

func _ready() -> void:
	_build_viewport()
	_build_environment()
	_build_model()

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
	_camera.position = Vector3(0, 0, 7.2)
	_camera.current = true
	_viewport.add_child(_camera)

func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1.0, 0.96, 1.0)
	env.ambient_light_energy = 0.5
	var we := WorldEnvironment.new()
	we.environment = env
	_viewport.add_child(we)
	var key := DirectionalLight3D.new()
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
	# Gesamt-AABB (in Modell-Koordinaten) für Zentrierung + Zellzuordnung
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
	inst.free()

func _collect_meshes(node: Node, xf: Transform3D, out: Array) -> void:
	var cur := xf
	if node is Node3D:
		cur = xf * (node as Node3D).transform
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		out.append({"mi": node, "xf": cur})
	for ch in node.get_children():
		_collect_meshes(ch, cur, out)

func _hint_font() -> Font:
	if _font == null:
		if ResourceLoader.exists(HINT_FONT):
			_font = load(HINT_FONT)
		else:
			_font = ThemeDB.fallback_font
	return _font

# --- Geometrie: Treffer -> Zelle ------------------------------------------

func _cell_from_local(p: Vector3) -> Dictionary:
	## Normalisiert auf die AABB ([−1,1]³): dominante Achse = Fläche, die anderen beiden = (u,v).
	var q := Vector3(p.x / maxf(_half.x, 0.001), p.y / maxf(_half.y, 0.001), p.z / maxf(_half.z, 0.001))
	var ax := absf(q.x)
	var ay := absf(q.y)
	var az := absf(q.z)
	var face := 0
	if ax >= ay and ax >= az:
		face = 2 if q.x >= 0.0 else 3
	elif ay >= az:
		face = 4 if q.y >= 0.0 else 5
	else:
		face = 0 if q.z >= 0.0 else 1
	var f: Dictionary = CrackCrate.FACES[face]
	var r: Vector3 = f["r"]
	var u: Vector3 = f["u"]
	var g := crate.grid
	var uu := clampi(int(floor((q.dot(r) + 1.0) * 0.5 * g)), 0, g - 1)
	var vv := clampi(int(floor((q.dot(u) + 1.0) * 0.5 * g)), 0, g - 1)
	return {"face": face, "u": uu, "v": vv, "id": crate.cell_id(face, uu, vv)}

func _cell_visual_pos(id: int) -> Vector3:
	var cp: Vector3 = crate.cell_pos_by_id(id)
	return Vector3(cp.x * 2.0 * _half.x, cp.y * 2.0 * _half.y, cp.z * 2.0 * _half.z)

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

# --- Animation ------------------------------------------------------------

func jolt(strength: float = 1.0) -> void:
	## Kisten-Ruckler bei einem Treffer auf die Riss-Zelle (Kiste + Kamera-Bob zucken).
	if _opened:
		return
	_jolt_amp = maxf(_jolt_amp, strength)
	_jolt_t = 0.24

func _process(delta: float) -> void:
	_t += delta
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
	# kein Autospin (auch nicht im Madness-Modus) — nur Jolt-Shake + sanftes Bobben
	var jitter := Vector3.ZERO
	var jpos := Vector3.ZERO
	if _jolt_t > 0.0 and not _opened:
		_jolt_t = maxf(0.0, _jolt_t - delta)
		var k := (_jolt_t / 0.24) * _jolt_amp
		jitter = Vector3(randf_range(-1.0, 1.0) * 0.060 * k, randf_range(-1.0, 1.0) * 0.080 * k, randf_range(-1.0, 1.0) * 0.045 * k)
		jpos = Vector3(randf_range(-1.0, 1.0) * 0.055 * k, randf_range(-1.0, 1.0) * 0.065 * k, 0.0)
	elif _jolt_t <= 0.0:
		_jolt_amp = 0.0
	if _root != null:
		if _opened:
			_root.rotation = Vector3(pitch, yaw, 0.0)
			_root.position = Vector3.ZERO
		else:
			_root.rotation = Vector3(pitch + jitter.x, yaw + jitter.y, jitter.z)
			_root.position = Vector3(jpos.x, jpos.y + sin(_t * 1.2) * 0.04, 0.0)
	if _madness and not _opened and _glow != null:
		_glow.light_color = Color.from_hsv(fmod(_t * 0.35, 1.0), 0.7, 1.0)
		_glow.light_energy = 2.2 + 1.0 * sin(_t * 9.0)
	_update_crack_quad()
	for n in _sonar_nodes:
		if is_instance_valid(n):
			(n as Node3D).scale = Vector3.ONE * (1.0 + 0.18 * sin(_t * 7.0))

# --- Eingabe: Drag = drehen (User), Tap = pruefen ---------------------------

func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		_touch_mode = true
		if event.pressed:
			if not _pressing:
				_pointer_index = event.index
				_pointer_down(event.position)
		else:
			if _pressing and event.index == _pointer_index:
				_pointer_up(event.position)
	elif event is InputEventScreenDrag:
		if _touch_mode and _pressing and event.index == _pointer_index:
			_pointer_move(event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_touch_mode = false
		if event.pressed:
			if not _pressing:
				_pointer_index = 0
				_pointer_down(event.position)
		else:
			if _pressing and _pointer_index == 0:
				_pointer_up(event.position)
	elif event is InputEventMouseMotion and not _touch_mode:
		if _pressing and _pointer_index == 0:
			_pointer_move(event.position)

func _pointer_down(pos: Vector2) -> void:
	if _opened:
		return
	_pressing = true
	_dragged = false
	_press_pos = pos
	_last_pos = pos
	_yaw_vel = 0.0
	_pitch_vel = 0.0

func _pointer_move(pos: Vector2) -> void:
	var d := pos - _last_pos
	_last_pos = pos
	if pos.distance_to(_press_pos) > 14.0:
		_dragged = true
	yaw += d.x * 0.008
	pitch = clampf(pitch + d.y * 0.008, -1.5, 1.5)
	_yaw_vel = clampf(d.x * 0.008 * 6.0, -6.0, 6.0)
	_pitch_vel = clampf(d.y * 0.008 * 6.0, -6.0, 6.0)

func _pointer_up(pos: Vector2) -> void:
	if not _pressing:
		return
	_pressing = false
	if not _dragged and pos.distance_to(_press_pos) < 16.0:
		_tap(pos)

func _tap(pos: Vector2) -> void:
	if crate == null or _opened or _camera == null or _root == null:
		return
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
			return
		hit_local = o_local + d_local * th
	var cell := _cell_from_local(hit_local)
	_apply_strike(int(cell["id"]), hit_local, int(cell["face"]), false)

func auto_hit() -> void:
	## Auto-Clicker: trifft immer die Riss-Zelle (gleiche Effekte wie ein manueller Treffer).
	if crate == null or _opened or _root == null:
		return
	var id := crate.crack_id
	_apply_strike(id, _cell_visual_pos(id), crate.crack_face, true)

func _apply_strike(id: int, hit_local: Vector3, face: int, auto: bool) -> void:
	var res: Dictionary = crate.strike(id)
	if not bool(res["hit"]):
		var level: int = int(res["level"])
		_pop(1.03)
		_show_hint_text(hit_local, face, CrackCrate.label_for(level), CrackCrate.color_for(level))
		cell_probed.emit(id)
		return
	var hit_id: int = crate.crack_id
	var hit_face: int = crate.crack_face
	var p_hit := _cell_visual_pos(hit_id)
	var hits_done: int = int(res["hits_done"])
	var hits_needed: int = int(res["hits_needed"])
	var broken: bool = bool(res["broken"])
	var info := {"id": hit_id, "hits_done": hits_done, "hits_needed": hits_needed, "broken": broken, "auto": auto}
	_clear_hints()
	_reveal_crack(hit_id, float(hits_done) / float(maxi(1, hits_needed)))
	jolt(1.0 + 0.32 * float(hits_done - 1))
	_pop(1.11 if broken else 1.07)
	var txt := Loc.t("hint_0")
	if hits_needed > 1 and not broken:
		txt = Loc.t("crack_hit_fmt", [hits_done, hits_needed])
	_show_hint_text(p_hit, hit_face, txt, Color(1.0, 0.9, 0.25), 1.7)
	crack_hit.emit(info)
	if broken:
		_opened = true
		_jolt_t = 0.0
		_yaw_vel = 0.0
		_pitch_vel = 0.0
		_clear_sonar()
		_clear_hints()
		_explode()
		crack_found.emit()

# --- Sichtbarer Riss auf dem Modell ---------------------------------------

func _surface_point_for_cell(id: int, n_local: Vector3) -> Vector3:
	## Sucht per Physik-Raycast die Modell-Oberflaeche in der Zelle. Bei mehreren
	## Treffern (Deko ueber dem Koerper) wird der tiefste Treffer bevorzugt.
	var base := _cell_visual_pos(id)
	if _camera != null:
		var world := _camera.get_world_3d()
		if world != null:
			var space := world.direct_space_state
			if space != null:
				var f: Dictionary = CrackCrate.FACES[crate.id_to_face(id)]
				var r: Vector3 = f["r"]
				var upv: Vector3 = f["u"]
				var hr := (absf(r.x) * _half.x + absf(r.y) * _half.y + absf(r.z) * _half.z) / float(crate.grid)
				var hu := (absf(upv.x) * _half.x + absf(upv.y) * _half.y + absf(upv.z) * _half.z) / float(crate.grid)
				var inv := _root.transform.affine_inverse()
				var n_world: Vector3 = (_root.transform.basis * n_local).normalized()
				var best := Vector3.ZERO
				var best_d := -1e9
				var found := false
				for oy in [-0.3, 0.0, 0.3]:
					for ox in [-0.3, 0.0, 0.3]:
						var p_local: Vector3 = base + r * (float(ox) * hr) + upv * (float(oy) * hu)
						var origin_w: Vector3 = _root.transform * (p_local + n_local * 3.0)
						var q := PhysicsRayQueryParameters3D.create(origin_w, origin_w - n_world * 6.0, 1)
						var hit: Dictionary = space.intersect_ray(q)
						if not hit.is_empty():
							var hp: Vector3 = inv * (hit["position"] as Vector3)
							var d: float = (hp - p_local).dot(n_local)
							if not found or d > best_d:
								best = hp
								best_d = d
								found = true
				if found:
					return best
	return base

func _reveal_crack(id: int, progress: float) -> void:
	## Zeigt/aktualisiert das Crack-Decal an der Riss-Zelle; waechst mit jedem Treffer (3 Stufen).
	if _crack_quad != null and is_instance_valid(_crack_quad):
		_crack_quad.queue_free()
		_crack_quad = null
	var face: int = crate.id_to_face(id)
	var f: Dictionary = CrackCrate.FACES[face]
	var n: Vector3 = f["n"]
	var r: Vector3 = f["r"]
	var upv: Vector3 = f["u"]
	var hr := (absf(r.x) * _half.x + absf(r.y) * _half.y + absf(r.z) * _half.z) / float(crate.grid)
	var hu := (absf(upv.x) * _half.x + absf(upv.y) * _half.y + absf(upv.z) * _half.z) / float(crate.grid)
	_crack_anchor = _surface_point_for_cell(id, n)
	var cell_sz := maxf(minf(hr, hu) * 2.0, 0.34)
	var stage := clampi(int(ceil(clampf(progress, 0.01, 1.0) * 3.0)), 1, 3)
	var q := MeshInstance3D.new()
	var qm := QuadMesh.new()
	var qs := cell_sz * 1.65
	qm.size = Vector2(qs, qs)
	q.mesh = qm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var tex_path := "res://assets/decals/crack_stage%d.png" % stage
	if ResourceLoader.exists(tex_path):
		mat.albedo_texture = load(tex_path)
	mat.albedo_color = Color.WHITE
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.billboard_keep_scale = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.render_priority = 1
	q.material_override = mat
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_root.add_child(q)
	_crack_quad = q
	_update_crack_quad()

func _update_crack_quad() -> void:
	## Haelt das Decal leicht vor der verankerten Modelloberflaeche in Kamerarichtung.
	if _crack_quad == null or not is_instance_valid(_crack_quad) or _root == null:
		return
	if _camera == null:
		_crack_quad.position = _crack_anchor
		return
	var world_anchor: Vector3 = _root.transform * _crack_anchor
	var cam_world: Vector3 = _camera.global_position
	var dir_w: Vector3 = cam_world - world_anchor
	if dir_w.length() < 0.001:
		_crack_quad.position = _crack_anchor
		return
	dir_w = dir_w.normalized()
	var local_pos: Vector3 = _root.transform.affine_inverse() * (world_anchor + dir_w * 0.14)
	_crack_quad.position = local_pos

# --- Hinweise / Labels ----------------------------------------------------

func _make_ring(pos: Vector3, face: int, color: Color) -> Array:
	var torus := TorusMesh.new()
	torus.inner_radius = 0.1
	torus.outer_radius = 0.15
	torus.rings = 24
	torus.ring_segments = 8
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(color.r, color.g, color.b, 0.95)
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 2.4
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var ring := MeshInstance3D.new()
	ring.mesh = torus
	ring.material_override = mat
	var f: Dictionary = CrackCrate.FACES[face]
	ring.transform = Transform3D(Basis(f["r"], f["n"], -(f["u"] as Vector3)), pos)
	_root.add_child(ring)
	return [ring, mat]

func _show_hint_text(p_local: Vector3, face: int, text: String, color: Color, ring_scale: float = 1.0) -> void:
	var f: Dictionary = CrackCrate.FACES[face]
	var n: Vector3 = f["n"]
	var ring_info := _make_ring(p_local, face, color)
	var ring: MeshInstance3D = ring_info[0]
	var ring_mat: StandardMaterial3D = ring_info[1]
	_hints.append(ring)
	ring.scale = Vector3.ONE * 0.4
	var rtw := ring.create_tween().set_parallel(true)
	rtw.tween_property(ring, "scale", Vector3.ONE * (2.0 * ring_scale), 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	rtw.tween_property(ring_mat, "albedo_color:a", 0.0, 0.42)
	rtw.chain().tween_callback(ring.queue_free)
	var l := Label3D.new()
	l.text = text
	l.font = _hint_font()
	l.font_size = 92 if text.length() <= 8 else 70
	l.pixel_size = 0.0035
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
	_hints.append(l)
	var base_pos := p_local + n * 0.14 + Vector3(0, 0.06, 0)
	l.position = base_pos
	l.scale = Vector3.ONE * 0.35
	var tw := l.create_tween().set_parallel(true)
	tw.tween_property(l, "scale", Vector3.ONE * 1.12, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "position", base_pos + n * 0.26 + Vector3(0, 0.20, 0), 0.95).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "modulate:a", 0.0, 0.32).set_delay(0.62)
	tw.tween_property(l, "outline_modulate:a", 0.0, 0.32).set_delay(0.62)
	tw.chain().tween_callback(l.queue_free)

func _pop(amount: float) -> void:
	if _root == null:
		return
	var tw := create_tween()
	tw.tween_property(_root, "scale", Vector3.ONE * amount, 0.045)
	tw.tween_property(_root, "scale", Vector3.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _clear_hints() -> void:
	for n in _hints:
		if is_instance_valid(n):
			n.queue_free()
	_hints.clear()

func _clear_sonar() -> void:
	for n in _sonar_nodes:
		if is_instance_valid(n):
			n.queue_free()
	_sonar_nodes.clear()
	sonar_id = -1

func show_sonar(id: int) -> void:
	if _opened or _root == null:
		return
	_clear_sonar()
	sonar_id = id
	var face: int = crate.id_to_face(id)
	var f: Dictionary = CrackCrate.FACES[face]
	var n: Vector3 = f["n"]
	var pos := _cell_visual_pos(id)
	var ring_info := _make_ring(pos, face, SONAR_COLOR)
	_sonar_nodes.append(ring_info[0])
	var l := Label3D.new()
	l.text = Loc.t("sonar_marker")
	l.font = _hint_font()
	l.font_size = 84
	l.pixel_size = 0.004
	l.modulate = Color.WHITE
	l.outline_modulate = SONAR_COLOR.darkened(0.35)
	l.outline_size = 24
	l.shaded = false
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.render_priority = 3
	l.outline_render_priority = 2
	_root.add_child(l)
	l.position = pos + n * 0.38
	_sonar_nodes.append(l)

func _explode() -> void:
	## Kiste zerfällt in ihre einzelnen Modell-Bauteile: fliegen, taumeln, fallen, schrumpfen.
	var rng := RandomNumberGenerator.new()
	rng.seed = crate.crack_id * 7919 + crate.grid * 31 + 17
	var dur := 0.95
	if _crack_quad != null and is_instance_valid(_crack_quad):
		_crack_quad.queue_free()
		_crack_quad = null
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
		tw_pos.tween_property(pivot, "position", target, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw_pos.tween_property(pivot, "position", fall, dur - 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		var tw_rot := pivot.create_tween().set_parallel(true)
		tw_rot.tween_property(pivot, "rotation", home_rot + spin, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw_rot.tween_property(pivot, "scale", Vector3.ONE * 0.01, dur - 0.38).set_delay(0.38).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
