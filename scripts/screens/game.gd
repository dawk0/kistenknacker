extends Control
## Clicker-Kisten-Flow: eine Riss-Kiste nach der anderen, kein Level-Menü.
## Finde den Riss (Tippen gibt heiß/kalt) und klicke auf die Riss-Stelle — je später,
## desto mehr Treffer (Cracks wachsen) sind nötig, bis die Kiste explodiert.
## Auto-Clicker (ab Kiste 20 im In-Game-Shop) trifft die Riss-Stelle automatisch.
## 3-Sterne-Serien -> COMBO -> MADNESS. Shop-Overlay pausiert die Kiste.

signal nav(where: String, arg)
signal toast_requested(text: String)

var crate_number: int = 1
var data: Dictionary = {}
var limit: float = 30.0
var time_left: float = 30.0
var finished: bool = false
var resolving: bool = false
var crack: CrackCrate
var crate3d: Crate3DView
var coach: LLMCoach

var _stage: Control
var _fx: Control
var _time_bar: ProgressBar
var _time_label: Label
var _star_label: Label
var _hint_label: Label
var _combo_label: Label
var _madness_label: Label
var _item_buttons := {}
var _overlay: Control
var _shop_panel: ShopPanel
var _shop_open: bool = false
var _auto_t: float = 0.0
var _flash: ColorRect
var _bar_normal: StyleBoxFlat
var _bar_warn: StyleBoxFlat
var _bar_danger: StyleBoxFlat
var _bar_state: int = 0
var _last_star_preview: int = -1
var _madness_active: bool = false
var _chaos_t: float = 0.0
var _t: float = 0.0

func _init(lvl: int) -> void:
	crate_number = maxi(1, lvl)

func _ready() -> void:
	_fx = Control.new()
	_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx.z_index = 10
	add_child(_fx)
	_fx.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	GameState.splitters_changed.connect(_on_balance_changed)
	_start_crate(crate_number)

# --- Kisten-Flow -----------------------------------------------------------

func _start_crate(lvl: int) -> void:
	if not is_inside_tree():
		return
	crate_number = maxi(1, lvl)
	# Alte Bühne & FX aufräumen
	if _stage != null and is_instance_valid(_stage):
		_stage.visible = false
		_stage.queue_free()
	for c in _fx.get_children():
		c.queue_free()
	_overlay = null
	_shop_panel = null
	_shop_open = false
	_stage = Control.new()
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stage)
	_stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# GUI-Picking ignoriert z_index und nimmt das spaetere Geschwisterkind:
	# _fx muss nach _stage stehen, damit Overlays (Shop / Fail) Klicks bekommen.
	move_child(_fx, get_child_count() - 1)
	# Zustand zurücksetzen
	crack = null
	crate3d = null
	finished = false
	resolving = false
	_flash = null
	_madness_label = null
	_combo_label = null
	_bar_state = 0
	_last_star_preview = -1
	_item_buttons = {}
	_chaos_t = 0.0
	data = LevelGenerator.generate(crate_number)
	limit = float(data["limit"])
	time_left = limit
	crack = CrackCrate.new()
	crack.setup(data)
	_madness_active = GameState.combo >= 2
	var ai := GameState.autoclicker_interval()
	_auto_t = minf(ai * 0.5, 0.55) if ai > 0.0 and GameState.autoclicker_unlocked(crate_number) else 0.0
	if coach != null and is_instance_valid(coach):
		coach.queue_free()
	coach = LLMCoach.new()
	add_child(coach)
	_build_ui()
	_start_taunt()
	# Sanftes Einblenden der neuen Kiste
	_stage.modulate.a = 0.0
	create_tween().tween_property(_stage, "modulate:a", 1.0, 0.18)

func _build_ui() -> void:
	var v := UIKit.margins(_stage, 26)
	v.add_theme_constant_override("separation", 10)
	# Kopfzeile
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	v.add_child(top)
	var back := UIKit.button(Loc.t("menu"), 20, UIKit.BTN, 68)
	back.custom_minimum_size = Vector2(112, 68)
	back.pressed.connect(func() -> void: nav.emit("menu", null))
	top.add_child(back)
	_combo_label = UIKit.display_label("", 22, Color("ff2e8a"))
	_thick_outline(_combo_label, 10)
	_combo_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_combo_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_combo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if GameState.combo >= 1:
		_combo_label.text = Loc.t("crate_combo", [crate_number, GameState.combo])
	else:
		_combo_label.text = Loc.t("crate", [crate_number])
	top.add_child(_combo_label)
	_star_label = UIKit.display_label("★★★", 28, UIKit.GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	_star_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_thick_outline(_star_label, 10)
	top.add_child(_star_label)
	# Zeitleiste
	var time_row := HBoxContainer.new()
	time_row.add_theme_constant_override("separation", 12)
	v.add_child(time_row)
	_time_bar = ProgressBar.new()
	_time_bar.min_value = 0.0
	_time_bar.max_value = 1.0
	_time_bar.step = 0.001
	_time_bar.show_percentage = false
	_time_bar.custom_minimum_size = Vector2(0, 24)
	_time_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_time_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_bar_normal = UIKit.stylebox(UIKit.ACCENT, 12, 0)
	_bar_warn = UIKit.stylebox(Color("ff7a2e"), 12, 0)
	_bar_danger = UIKit.stylebox(Color("ff2e63"), 12, 0)
	_time_bar.add_theme_stylebox_override("background", UIKit.stylebox(Color(1, 1, 1, 0.55), 12, 0))
	_time_bar.add_theme_stylebox_override("fill", _bar_normal)
	time_row.add_child(_time_bar)
	_time_label = UIKit.label("%.1f s" % limit, 26, UIKit.TEXT, HORIZONTAL_ALIGNMENT_RIGHT)
	_time_label.custom_minimum_size = Vector2(108, 0)
	time_row.add_child(_time_label)
	if _madness_active:
		_madness_label = UIKit.display_label("MADNESS x%d!" % GameState.madness_multiplier(), 42, Color("ff2e8a"), HORIZONTAL_ALIGNMENT_CENTER)
		_madness_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_thick_outline(_madness_label, 14)
		v.add_child(_madness_label)
	# Kiste (feste 3D-Ansicht, kein Rotieren)
	var center := CenterContainer.new()
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(center)
	crate3d = Crate3DView.new(crack)
	crate3d.set_palette_index(crate_number)
	crate3d.set_madness(_madness_active)
	crate3d.cell_probed.connect(_on_cell_probed)
	crate3d.crack_hit.connect(_on_crack_hit)
	crate3d.crack_found.connect(_on_solved)
	center.add_child(crate3d)
	# Hinweiszeile
	_hint_label = UIKit.label("", 23, UIKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint_label.custom_minimum_size = Vector2(0, 62)
	v.add_child(_hint_label)
	# Items + Shop
	var items_row := HBoxContainer.new()
	items_row.add_theme_constant_override("separation", 8)
	v.add_child(items_row)
	for key in ["sonar", "frost", "tip", "shop"]:
		var b := UIKit.button("", 18, UIKit.BTN_ACCENT if key == "shop" else UIKit.BTN, 78)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_on_item_pressed.bind(key))
		items_row.add_child(b)
		_item_buttons[key] = b
	_flash = ColorRect.new()
	_flash.color = Color(1, 1, 1, 0)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(_flash)
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_refresh_items()
	_refresh_time()

func _on_balance_changed(_total: int) -> void:
	if _item_buttons.has("shop"):
		_refresh_items()

# --- Frame -----------------------------------------------------------------

func _process(delta: float) -> void:
	_t += delta
	if _madness_label != null and is_instance_valid(_madness_label) and _madness_active and not finished:
		_madness_label.add_theme_color_override("font_color", Color.from_hsv(fmod(_t * 0.45, 1.0), 0.85, 1.0))
	if data.is_empty() or finished or resolving or _shop_open:
		return
	if _madness_active:
		_chaos_t -= delta
		if _chaos_t <= 0.0:
			_chaos_t = 0.5
			_spawn_confetti(Vector2(randf_range(90.0, 630.0), randf_range(220.0, 1080.0)), 20, 520.0)
			if _flash != null and is_instance_valid(_flash):
				_flash.color = Color.from_hsv(fmod(_t * 0.45 + 0.5, 1.0), 0.7, 1.0, 0.10)
				var tw := create_tween()
				tw.tween_property(_flash, "color:a", 0.0, 0.25)
	# Auto-Clicker: trifft automatisch die Riss-Zelle
	var interval := GameState.autoclicker_interval()
	if interval > 0.0 and GameState.autoclicker_unlocked(crate_number) and crate3d != null and not crate3d._opened:
		_auto_t -= delta
		if _auto_t <= 0.0:
			_auto_t = interval
			crate3d.auto_hit()
			if finished or resolving:
				return
	time_left -= delta
	_refresh_time()
	if time_left <= 0.0:
		_on_timeout()

func _start_taunt() -> void:
	_hint_label.text = Loc.t("taunt_crack")
	if not bool(GameState.settings.get("llm", false)):
		return
	coach.taunt(data, func(text: String) -> void:
		if not finished and _hint_label != null and is_instance_valid(_hint_label):
			_hint_label.text = "\"%s\"" % text)

func _thick_outline(l: Label, size: int = 12, color: Color = UIKit.INK) -> void:
	l.add_theme_color_override("font_outline_color", color)
	l.add_theme_constant_override("outline_size", size)

func _used_time() -> float:
	return clampf(limit - time_left, 0.0, limit)

func _refresh_time() -> void:
	var ratio := clampf(time_left / limit, 0.0, 1.0)
	_time_bar.value = ratio
	_time_label.text = "%.1f s" % maxf(0.0, time_left)
	var preview := LevelGenerator.stars_for(limit, _used_time())
	if preview != _last_star_preview:
		_last_star_preview = preview
		_star_label.text = "★".repeat(preview) + "☆".repeat(3 - preview)
		_star_label.add_theme_color_override("font_color", UIKit.GOLD if preview == 3 else UIKit.TEXT)
	var state := 0
	if ratio <= 0.2:
		state = 2
	elif ratio <= 0.45:
		state = 1
	if state != _bar_state and _bar_normal != null:
		_bar_state = state
		_time_bar.add_theme_stylebox_override("fill", _bar_normal if state == 0 else (_bar_warn if state == 1 else _bar_danger))

func _refresh_items() -> void:
	for key in _item_buttons:
		var b: Button = _item_buttons[key]
		match key:
			"sonar":
				b.text = Loc.t("sonar", [int(GameState.items.get("sonar", 0))])
				b.disabled = finished or int(GameState.items.get("sonar", 0)) <= 0
			"frost":
				b.text = Loc.t("frost", [int(GameState.items.get("frost", 0))])
				b.disabled = finished or int(GameState.items.get("frost", 0)) <= 0
			"tip":
				b.text = Loc.t("ai_tip")
				b.disabled = finished
			"shop":
				b.text = Loc.t("shop_btn", [GameState.splitters])
				b.disabled = resolving

# --- Kisten-Events ---------------------------------------------------------

func _on_cell_probed(cell: int) -> void:
	if finished or crack == null:
		return
	var level: int = int(crack.probes.get(cell, 1))
	var pitch: float = {1: 1.55, 2: 1.25, 3: 1.0, 4: 0.8}.get(level, 1.0)
	GameState.play_sfx("tap", pitch, -3.0)
	if _flash == null or not is_instance_valid(_flash):
		return
	var c := CrackCrate.color_for(level)
	_flash.color = Color(c.r, c.g, c.b, 0.26)
	var tw := create_tween()
	tw.tween_property(_flash, "color:a", 0.0, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func _on_crack_hit(info: Dictionary) -> void:
	if crack == null:
		return
	var hits_done: int = int(info.get("hits_done", 1))
	var hits_needed: int = int(info.get("hits_needed", 1))
	var is_auto: bool = bool(info.get("auto", false))
	var broken: bool = bool(info.get("broken", false))
	# Saftiger Impact-Sound pro Hit hoeher; Auto-Clicker etwas leiser
	var pitch := 0.95 + 0.07 * float(hits_done - 1) + (0.04 if is_auto else 0.0)
	GameState.play_sfx("crack_hit", pitch, -4.0 if is_auto else 0.0)
	# Ganzes Ding wackelt (Screen + Kiste im View)
	_shake(11.0 + 4.0 * float(hits_done))
	if _flash != null and is_instance_valid(_flash):
		_flash.color = Color(1.0, 0.86, 0.35, 0.20 if is_auto else 0.34)
		var tw := create_tween()
		tw.tween_property(_flash, "color:a", 0.0, 0.26).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if not broken:
		var cp := size * 0.5 if size.x > 0.0 else Vector2(360, 560)
		_spawn_confetti(Vector2(cp.x, cp.y * 0.82), 18 + hits_done * 7, 640.0)
		if _hint_label != null and is_instance_valid(_hint_label):
			if is_auto:
				_hint_label.text = Loc.t("auto_click") if hits_needed <= 1 else Loc.t("auto_click_fmt", [hits_done, hits_needed])
			else:
				_hint_label.text = Loc.t("crack_hit_fmt", [hits_done, hits_needed]) if hits_needed > 1 else Loc.t("hint_0")

func _on_item_pressed(key: String) -> void:
	if finished or resolving or _shop_open:
		return
	match key:
		"sonar":
			if crack == null or not GameState.use_item("sonar"):
				return
			var cell: int = HintAI.best_probe(crack)
			crate3d.show_sonar(cell)
			GameState.play_sfx("powerup", 1.0, -5.0)
			_hint_label.text = Loc.t("sonar_hint")
		"frost":
			if not GameState.use_item("frost"):
				return
			time_left += 20.0
			GameState.play_sfx("powerup", 1.0, -5.0)
			_hint_label.text = Loc.t("frost_hint")
			_refresh_time()
		"tip":
			_hint_label.text = Loc.t("tip_loading")
			coach.hint(data, func(text: String) -> void:
				if not finished and _hint_label != null and is_instance_valid(_hint_label):
					_hint_label.text = Loc.t("tip_fmt", [text]))
		"shop":
			_open_shop()
	_refresh_items()

# --- In-Game-Shop -----------------------------------------------------------

func _open_shop() -> void:
	if _shop_open or finished or resolving or _overlay != null:
		return
	_shop_open = true
	_shop_panel = ShopPanel.new(crate_number)
	_shop_panel.closed.connect(_close_shop)
	_shop_panel.toast.connect(func(text: String) -> void:
		if _hint_label != null and is_instance_valid(_hint_label):
			_hint_label.text = text)
	_fx.add_child(_shop_panel)
	_shop_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	GameState.play_sfx("click", 1.0, -9.0)

func _close_shop() -> void:
	if _shop_panel != null and is_instance_valid(_shop_panel):
		_shop_panel.queue_free()
	_shop_panel = null
	_shop_open = false
	_refresh_items()

# --- Knacken, Feiern, Weiter -------------------------------------------------

func _on_solved() -> void:
	if finished or resolving:
		return
	finished = true
	resolving = true
	if _hint_label != null and is_instance_valid(_hint_label):
		_hint_label.text = ""
	_refresh_items()
	GameState.play_sfx("crack", 1.0, -1.0)
	get_tree().create_timer(0.2).timeout.connect(func() -> void: GameState.play_sfx("win", 1.0, -3.0))
	var used := _used_time()
	var got := LevelGenerator.stars_for(limit, used)
	if got == 3:
		GameState.combo += 1
	elif got == 1:
		GameState.combo = 0
	var mult := GameState.madness_multiplier()
	var reward := LevelGenerator.reward_for(crate_number, got) * mult
	GameState.record_level(crate_number, got, reward)
	_shake(22.0)
	if _flash != null and is_instance_valid(_flash):
		_flash.color = Color(1.0, 0.9, 0.55, 0.4)
		create_tween().tween_property(_flash, "color:a", 0.0, 0.55)
	_spawn_confetti(size * 0.5 if size.x > 0.0 else Vector2(360, 640), 110, 980.0)
	var mega := mult > 1 or crate_number % 5 == 0
	if mega:
		_mega_explosion()
	_celebrate(got, reward, mult, mega)

func _celebrate(got: int, reward: int, mult: int, mega: bool) -> void:
	var layer := Control.new()
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx.add_child(layer)
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var cc := CenterContainer.new()
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(cc)
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 4)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cc.add_child(v)
	var title := UIKit.display_label(Loc.t("crate_cracked"), 58 if not mega else 64, Color.WHITE)
	_thick_outline(title, 16)
	v.add_child(title)
	var stars_l := UIKit.display_label("★".repeat(got) + "☆".repeat(3 - got), 92, UIKit.GOLD)
	_thick_outline(stars_l, 16)
	v.add_child(stars_l)
	if mult > 1:
		var ml := UIKit.display_label("MADNESS x%d!" % mult, 46, Color("ffe45e"))
		_thick_outline(ml, 14)
		v.add_child(ml)
	elif mega:
		var al := UIKit.display_label(Loc.t("all_exploded"), 42, Color.WHITE)
		_thick_outline(al, 14)
		v.add_child(al)
	var rl := UIKit.display_label(Loc.t("splitters_gain", [reward]), 44, Color("8dffbf"))
	_thick_outline(rl, 14)
	v.add_child(rl)
	layer.modulate.a = 0.0
	var tw := layer.create_tween()
	tw.tween_property(layer, "modulate:a", 1.0, 0.1)
	tw.tween_interval(0.78)
	tw.tween_property(layer, "modulate:a", 0.0, 0.2)
	tw.tween_callback(layer.queue_free)
	var next_level := crate_number + 1
	get_tree().create_timer(1.12).timeout.connect(func() -> void:
		if is_instance_valid(self) and is_inside_tree() and crate_number == next_level - 1:
			_start_crate(next_level))

func _spawn_confetti(pos: Vector2, amount: int, speed: float) -> void:
	var img := Image.create(8, 8, false, Image.FORMAT_RGBA8)
	img.fill(Color.WHITE)
	var p := CPUParticles2D.new()
	p.texture = ImageTexture.create_from_image(img)
	p.position = pos
	p.amount = amount
	p.one_shot = true
	p.explosiveness = 0.92
	p.lifetime = 0.9
	p.spread = 180.0
	p.direction = Vector2(0, -1)
	p.initial_velocity_min = speed * 0.35
	p.initial_velocity_max = speed
	p.gravity = Vector2(0, 1300)
	p.scale_amount_min = 0.7
	p.scale_amount_max = 2.0
	p.color = UIKit.GOLD
	var ramp := Gradient.new()
	ramp.set_color(0, Color("ffd93d"))
	ramp.set_color(1, Color("ff3ea5"))
	ramp.add_point(0.33, Color("4fd9ff"))
	ramp.add_point(0.66, Color("ff8a3d"))
	p.color_initial_ramp = ramp
	_fx.add_child(p)
	p.emitting = true
	var kill := Timer.new()
	kill.one_shot = true
	kill.wait_time = 1.6
	p.add_child(kill)
	kill.timeout.connect(p.queue_free)
	kill.start()

func _mega_explosion() -> void:
	## "ALLES EXPLODIERT": viele Bonbon-Kisten fliegen gleichzeitig über den Screen.
	var colors := [Color("ff4f9a"), Color("ff9a1f"), Color("ffd93d"), Color("4fd9ff"), Color("8a5cff"), Color("5fe08a"), Color("ffffff")]
	var count := 18 + GameState.madness_tier() * 3
	for i in count:
		var box := ColorRect.new()
		box.color = colors[randi() % colors.size()]
		var sz := randf_range(26.0, 68.0)
		box.size = Vector2(sz, sz)
		box.pivot_offset = Vector2(sz, sz) * 0.5
		box.position = Vector2(randf_range(60.0, 660.0), randf_range(180.0, 1120.0))
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_fx.add_child(box)
		var tw := box.create_tween().set_parallel(true)
		var dest := box.position + Vector2(randf_range(-320.0, 320.0), randf_range(-420.0, 300.0))
		tw.tween_property(box, "position", dest, randf_range(0.55, 1.0)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(box, "rotation", randf_range(-9.0, 9.0), 0.9)
		tw.tween_property(box, "scale", Vector2(0.05, 0.05), 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.chain().tween_callback(box.queue_free)
	for k in 4:
		_spawn_confetti(Vector2(randf_range(120.0, 600.0), randf_range(260.0, 1040.0)), 40, 900.0)
	_shake(30.0)

func _shake(strength: float = 16.0) -> void:
	var tw := create_tween()
	for i in 6:
		var off := Vector2(randf_range(-strength, strength), randf_range(-strength, strength))
		tw.tween_property(self, "position", off, 0.035)
	tw.tween_property(self, "position", Vector2.ZERO, 0.06)

# --- Zeit abgelaufen ---------------------------------------------------------

func _on_timeout() -> void:
	if finished:
		return
	finished = true
	_refresh_items()
	GameState.combo = 0
	GameState.save_now()
	GameState.play_sfx("wrong", 0.65, -4.0)
	_shake(18.0)
	_fail_overlay()

func _fail_overlay() -> void:
	_overlay = Control.new()
	_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_fx.add_child(_overlay)
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0.42, 0.16, 0.6, 0.52)
	_overlay.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var cc := CenterContainer.new()
	_overlay.add_child(cc)
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var p := UIKit.panel(UIKit.PANEL, 30, 26)
	p.custom_minimum_size = Vector2(600, 0)
	cc.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	p.add_child(v)
	v.add_child(UIKit.display_label(Loc.t("time_up"), 48, UIKit.BAD))
	var txt := UIKit.label(Loc.t("time_up_text"), 28, UIKit.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	txt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(txt)
	var again := UIKit.button(Loc.t("again"), 38, UIKit.BTN_ACCENT, 96)
	again.pressed.connect(func() -> void: _start_crate(crate_number))
	v.add_child(again)
	var menu := UIKit.button(Loc.t("menu"), 30, UIKit.BTN, 84)
	menu.pressed.connect(func() -> void: nav.emit("menu", null))
	v.add_child(menu)
