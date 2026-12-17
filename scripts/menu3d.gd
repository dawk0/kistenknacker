class_name MenuCrateField
extends Control
## Candy-3D-Hintergrund fürs Menü: 25 verschiedene Blender-Kistenmodelle + Bonbon-Kugeln
## driften und rotieren vor einem Pastell-Gradienten. Fortschritt = Madness: mehr Kisten,
## schneller, und laufend EXPLODIEREN Kisten in Fragmente!

const RENDER_SIZE := Vector2i(540, 960)

const WOODS := [
	Color("ff4f9a"), Color("ff9a1f"), Color("ffd93d"), Color("4fd9ff"),
	Color("8a5cff"), Color("5fe08a"), Color("ff6b6b"), Color("ff7ad9"),
]

var _viewport: SubViewport
var _container: SubViewportContainer
var _crates: Array = []
var _candies: Array = []
var _fragments: Array = []
var _cam: Camera3D
var _t: float = 0.0
var _tier: int = 0
var _rng := RandomNumberGenerator.new()
var _frag_mesh: BoxMesh
var _frag_mats: Dictionary = {}

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(360, 640)

func _ready() -> void:
	_tier = GameState.madness_tier()
	var grad := Gradient.new()
	grad.set_color(0, Color("ff9ad5"))
	grad.set_color(1, Color("6fe3ff"))
	grad.add_point(0.5, Color("b78bff"))
	var gtex := GradientTexture2D.new()
	gtex.gradient = grad
	gtex.width = 8
	gtex.height = 8
	gtex.fill = GradientTexture2D.FILL_LINEAR
	gtex.fill_from = Vector2(0, 0)
	gtex.fill_to = Vector2(1, 1)
	var bg := TextureRect.new()
	bg.texture = gtex
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_container = SubViewportContainer.new()
	_container.stretch = true
	_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_container)
	_container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_viewport = SubViewport.new()
	_viewport.size = RENDER_SIZE
	_viewport.own_world_3d = true
	_viewport.transparent_bg = true
	_viewport.msaa_3d = Viewport.MSAA_2X
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_container.add_child(_viewport)
	_build_scene()

func _glow_models(root: Node3D) -> Color:
	## Macht die GLB-Materialien der Menü-Kisten neonglühend (Kopie pro Mesh, damit Instanzen unabhängig bleiben).
	var tint: Color = WOODS[_rng.randi_range(0, WOODS.size() - 1)]
	var meshes := root.find_children("*", "MeshInstance3D", true, false)
	for m_node in meshes:
		var mi := m_node as MeshInstance3D
		if mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var mat := mi.get_active_material(s)
			if mat is StandardMaterial3D:
				var dm := mat.duplicate() as StandardMaterial3D
				var base := dm.albedo_color
				tint = base
				if not dm.emission_enabled:
					dm.emission_enabled = true
					dm.emission = base
					dm.emission_energy_multiplier = 0.5
				else:
					dm.emission_energy_multiplier = maxf(dm.emission_energy_multiplier, 1.2)
				mi.set_surface_override_material(s, dm)
	return tint

func _build_scene() -> void:
	_rng.seed = 424242
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.98, 0.92, 1.0)
	env.ambient_light_energy = 0.9
	var we := WorldEnvironment.new()
	we.environment = env
	_viewport.add_child(we)
	_cam = Camera3D.new()
	_cam.fov = 62.0
	_cam.position = Vector3(0, 0, 9.0)
	_cam.current = true
	_viewport.add_child(_cam)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-35, 40, 0)
	key.light_energy = 1.4
	key.light_color = Color(1.0, 0.97, 0.92)
	_viewport.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(25, -150, 0)
	rim.light_energy = 0.9
	rim.light_color = Color(1.0, 0.55, 0.9)
	_viewport.add_child(rim)
	_frag_mesh = BoxMesh.new()
	_frag_mesh.size = Vector3(0.26, 0.26, 0.26)
	var crate_count: int = mini(16 + _tier * 3, 34)
	var speed_scale: float = 1.0 + _tier * 0.15
	var model_count: int = CrateLibrary.count()
	for i in crate_count:
		var root := CrateLibrary.instantiate(_rng.randi_range(0, model_count - 1))
		if root == null:
			root = Node3D.new()
			var mi := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(1, 1, 1)
			mi.mesh = bm
			mi.material_override = _frag_material(WOODS[_rng.randi_range(0, WOODS.size() - 1)])
			root.add_child(mi)
		var col := _glow_models(root)
		var s := _rng.randf_range(0.45, 1.55)
		root.scale = Vector3.ONE * s
		var pos := Vector3(_rng.randf_range(-6.5, 6.5), _rng.randf_range(-8.0, 8.0), _rng.randf_range(-9.0, 1.5))
		root.position = pos
		root.rotation = Vector3(_rng.randf_range(0, TAU), _rng.randf_range(0, TAU), _rng.randf_range(0, TAU))
		_viewport.add_child(root)
		var axis := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1))
		if axis.length() < 0.01:
			axis = Vector3.UP
		var lo: float = maxf(0.35, 2.6 - _tier * 0.28)
		var hi: float = maxf(0.55, 5.0 - _tier * 0.5)
		_crates.append({
			"node": root,
			"col": col,
			"base": pos,
			"axis": axis.normalized(),
			"speed": _rng.randf_range(0.4, 1.4) * speed_scale * (1.0 if _rng.randf() > 0.5 else -1.0),
			"drift": Vector3(_rng.randf_range(-0.22, 0.22), _rng.randf_range(-0.32, 0.32), 0.0),
			"phase": _rng.randf_range(0.0, TAU),
			"burst_cd": _rng.randf_range(lo, hi),
			"hidden_t": 0.0,
			"size": s,
		})
	# Glänzende Bonbon-Kugeln dazwischen
	var sphere_mesh := SphereMesh.new()
	sphere_mesh.radius = 0.22
	sphere_mesh.height = 0.44
	sphere_mesh.radial_segments = 16
	sphere_mesh.rings = 8
	var candy_count: int = mini(14 + _tier * 2, 28)
	for i in candy_count:
		var col: Color = WOODS[_rng.randi_range(0, WOODS.size() - 1)].lightened(0.2)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = col
		mat.roughness = 0.08
		mat.metallic_specular = 0.95
		mat.rim_enabled = true
		mat.rim = 0.8
		mat.rim_tint = 0.5
		mat.emission_enabled = true
		mat.emission = col
		mat.emission_energy_multiplier = 0.35
		var mi := MeshInstance3D.new()
		mi.mesh = sphere_mesh
		mi.material_override = mat
		var pos := Vector3(_rng.randf_range(-6.0, 6.0), _rng.randf_range(-8.0, 8.0), _rng.randf_range(-8.0, 0.5))
		mi.position = pos
		mi.scale = Vector3.ONE * _rng.randf_range(0.5, 1.4)
		_viewport.add_child(mi)
		_candies.append({
			"node": mi,
			"base": pos,
			"drift": Vector3(_rng.randf_range(-0.3, 0.3), _rng.randf_range(-0.4, 0.4), 0.0),
			"phase": _rng.randf_range(0.0, TAU),
		})

func _frag_material(col: Color) -> StandardMaterial3D:
	var key := col.to_html(false)
	if _frag_mats.has(key):
		return _frag_mats[key]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col.lightened(0.15)
	mat.roughness = 0.15
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 0.6
	_frag_mats[key] = mat
	return mat

func _spawn_fragments(crate: Dictionary) -> void:
	var node: Node3D = crate["node"]
	var pos: Vector3 = node.position
	var s: float = float(crate["size"])
	var col: Color = crate["col"]
	var mat_frag := _frag_material(col)
	for i in 7:
		var mi := MeshInstance3D.new()
		mi.mesh = _frag_mesh
		mi.material_override = mat_frag
		mi.position = pos
		mi.scale = Vector3.ONE * s * _rng.randf_range(0.3, 0.7)
		_viewport.add_child(mi)
		var dir := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-0.8, 1.2), _rng.randf_range(-0.6, 0.8))
		_fragments.append({
			"node": mi,
			"vel": dir.normalized() * _rng.randf_range(2.5, 6.5),
			"spin": Vector3(_rng.randf_range(-8, 8), _rng.randf_range(-8, 8), _rng.randf_range(-8, 8)),
			"life": _rng.randf_range(0.55, 0.85),
			"max_life": 0.8,
			"base_scale": mi.scale,
		})

func _process(delta: float) -> void:
	_t += delta
	for c in _crates:
		var node: Node3D = c["node"]
		if float(c["hidden_t"]) > 0.0:
			c["hidden_t"] = float(c["hidden_t"]) - delta
			if float(c["hidden_t"]) <= 0.0:
				var s: float = _rng.randf_range(0.45, 1.55)
				c["size"] = s
				var pos := Vector3(_rng.randf_range(-6.5, 6.5), _rng.randf_range(-8.0, 8.0), _rng.randf_range(-9.0, 1.5))
				c["base"] = pos
				node.scale = Vector3.ONE * s
				node.position = pos
				node.visible = true
			continue
		node.rotate(c["axis"], float(c["speed"]) * delta)
		var base: Vector3 = c["base"] + (c["drift"] as Vector3) * delta
		if base.y > 9.5:
			base.y = -9.5
		elif base.y < -9.5:
			base.y = 9.5
		if base.x > 8.5:
			base.x = -8.5
		elif base.x < -8.5:
			base.x = 8.5
		c["base"] = base
		var phase: float = c["phase"]
		node.position = base + Vector3(sin(_t * 0.35 + phase) * 0.45, cos(_t * 0.3 + phase) * 0.35, 0.0)
		if _tier > 0:
			c["burst_cd"] = float(c["burst_cd"]) - delta
			if float(c["burst_cd"]) <= 0.0:
				_spawn_fragments(c)
				node.visible = false
				c["hidden_t"] = 0.32
				var lo: float = maxf(0.35, 2.6 - _tier * 0.28)
				var hi: float = maxf(0.55, 5.0 - _tier * 0.5)
				c["burst_cd"] = _rng.randf_range(lo, hi)
	for c in _candies:
		var node: MeshInstance3D = c["node"]
		var base: Vector3 = c["base"] + (c["drift"] as Vector3) * delta
		if base.y > 9.5:
			base.y = -9.5
		elif base.y < -9.5:
			base.y = 9.5
		if base.x > 8.5:
			base.x = -8.5
		elif base.x < -8.5:
			base.x = 8.5
		c["base"] = base
		var phase: float = c["phase"]
		node.position = base + Vector3(sin(_t * 0.5 + phase) * 0.3, cos(_t * 0.45 + phase) * 0.3, 0.0)
	var i := _fragments.size() - 1
	while i >= 0:
		var f: Dictionary = _fragments[i]
		var fnode: MeshInstance3D = f["node"]
		if not is_instance_valid(fnode):
			_fragments.remove_at(i)
			i -= 1
			continue
		f["life"] = float(f["life"]) - delta
		if float(f["life"]) <= 0.0:
			fnode.queue_free()
			_fragments.remove_at(i)
		else:
			var vel: Vector3 = f["vel"]
			vel.y -= 7.0 * delta
			f["vel"] = vel
			fnode.position += vel * delta
			var spin: Vector3 = f["spin"]
			fnode.rotate(spin.normalized(), spin.length() * delta * 0.4)
			var k: float = clampf(float(f["life"]) / float(f["max_life"]), 0.0, 1.0)
			fnode.scale = (f["base_scale"] as Vector3) * k
		i -= 1
	if _cam != null:
		_cam.position.x = sin(_t * 0.25) * 0.35
		_cam.rotation.y = -sin(_t * 0.25) * 0.03
