extends Control
## Clicker-Kisten-Flow (Version A'): Eine Kiste nach der anderen, kein Level-Menü, kein Timer.
## - Jeder Tap ist ein Hammerschlag (sofort bei Pointer-Down) -> Crack-Decal wächst, Splitters fliegen.
## - Sichtbarer goldener Glint = 3x Schaden/Crit (nur manuell, nie durch Auto-Hammer).
## - Momentum-Balken (kontinuierlich, kein harter Reset) -> ab vollem Balken MADNESS (x2 Splitters).
## - Auto-Hammer ab Kiste 6 im In-Game-Shop; Upgrades: Hammer, Feinere Späne, Idle-Auto-Cracker.
## - Bei 0 HP explodiert das Modell in Einzelteile -> Bonus, Sammlung, nächste Kiste ploppt automatisch.
## - Feedback-Budget: jeder Hit klein (Pop/Krümel/leiser Sound), Crit + Explosion groß (Shake/Hitstop/Haptik).

signal nav(where: String, arg)
signal toast_requested(text: String)

const AUTO_BATCH_SWING_THRESHOLD := 16
const AUTO_BATCH_HIT_THRESHOLD := 96

var crate_number: int = 1
var data: Dictionary = {}
var crate_style: String = "default"
var finished: bool = false
var resolving: bool = false
var crack: CrackCrate
var crate3d: Crate3DView
var coach: LLMCoach
var momentum: float = 0.0

var _stage: Control
var _fx: Control
var _crate_bar: ProgressBar
var _crate_bar_label: Label
var _mom_bar: ProgressBar
var _mom_label: Label
var _bal_label: Label
var _title_label: Label
var _next_label: Label
var _hint_label: Label
var _btn_shop: Button
var _btn_tip: Button
var _cash_btn: Button
var _tap_callout: Label
var _tap_callout_tw: Tween
var _bal_tw: Tween
var _shown_balance: float = 0.0
var _balance_target: int = 0
var _cash_shown: int = -1
var _shop_ready: bool = false
var _overlay: Control
var _shop_panel: ShopPanel
var _shop_open: bool = false
var _pending_next_level: int = 0
var _auto_t: float = 0.0
var _auto_swing: int = 0
var _auto_crit_sfx_cd: float = 0.0
var _auto_hit_sfx_cd: float = 0.0
var _auto_crit_fx_cd: float = 0.0
var _auto_ui_cd: float = 0.0
var _auto_coin_pending: int = 0
var _auto_coin_float_cd: float = 0.0
var _weird_t: float = 0.0
var _flash: ColorRect
var _t: float = 0.0
var _madness_active: bool = false
var _crate_gain: int = 0
var _tap_gain: int = 0
var _break_gain: int = 0
var _bonus_gain: int = 0
var _chaos_t: float = 0.0
var _confetti_tex: ImageTexture
var _shake_tw: Tween
var _flash_tw: Tween
var _hitstop_pending: bool = false
var _fx_labels: Array = []
var _glitch_layer: ColorRect
var _glitch_mat: ShaderMaterial
var _glitch_tw: Tween

func _init(lvl: int) -> void:
	crate_number = maxi(1, lvl)

func _ready() -> void:
	_fx = Control.new()
	_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx.z_index = 10
	add_child(_fx)
	_fx.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_setup_glitch_layer()
	GameState.splitters_changed.connect(_on_balance_changed)
	_shown_balance = float(GameState.splitters)
	_balance_target = GameState.splitters
	_start_crate(crate_number)

func _exit_tree() -> void:
	if Engine.time_scale != 1.0:
		Engine.time_scale = 1.0

# --- Kisten-Flow -----------------------------------------------------------

func _start_crate(lvl: int) -> void:
	if not is_inside_tree():
		return
	_hide_tap_callout()
	crate_number = maxi(1, lvl)
	if _stage != null and is_instance_valid(_stage):
		_stage.visible = false
		_stage.queue_free()
	for c in _fx.get_children():
		c.queue_free()
	_overlay = null
	_shop_panel = null
	_shop_open = false
	_pending_next_level = 0
	_stage = Control.new()
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stage)
	_stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# GUI-Picking ignoriert z_index und nimmt das spätere Geschwisterkind:
	# _fx muss nach _stage stehen, damit Overlays (Shop) Klicks bekommen.
	move_child(_fx, get_child_count() - 1)
	crack = null
	crate3d = null
	finished = false
	resolving = false
	_flash = null
	_flash_tw = null
	_chaos_t = 0.0
	_auto_t = 0.0
	_auto_swing = 0
	_auto_hit_sfx_cd = 0.0
	_auto_crit_fx_cd = 0.0
	_auto_ui_cd = 0.0
	_auto_coin_pending = 0
	_auto_coin_float_cd = 0.0
	_weird_t = 0.0
	_fx_labels.clear()
	if _glitch_tw != null and _glitch_tw.is_valid():
		_glitch_tw.kill()
	_glitch_tw = null
	if _glitch_layer != null and is_instance_valid(_glitch_layer):
		_glitch_layer.visible = false
	_crate_gain = 0
	_tap_gain = 0
	_break_gain = 0
	_bonus_gain = 0
	_cash_shown = -1
	_shop_ready = false
	_balance_target = GameState.splitters
	_shown_balance = float(GameState.splitters)
	if _bal_tw != null and _bal_tw.is_valid():
		_bal_tw.kill()
	_bal_tw = null
	data = LevelGenerator.generate(crate_number)
	crate_style = CrateLibrary.style_for_index(CrateLibrary.index_for_level(crate_number))
	crack = CrackCrate.new()
	crack.setup(data)
	if coach != null and is_instance_valid(coach):
		coach.queue_free()
	coach = LLMCoach.new()
	add_child(coach)
	_build_ui()
	_apply_damage_stats()
	_update_momentum_ui()
	_refresh_cash_btn()
	_update_shop_ready()
	if crate_number == 1:
		_show_tap_callout()
	var interval := GameState.autoclicker_interval()
	if interval > 0.0 and GameState.autoclicker_unlocked(crate_number):
		_auto_t = interval * 0.4
	_start_taunt()
	_stage.modulate.a = 0.0
	create_tween().tween_property(_stage, "modulate:a", 1.0, 0.14)
	# Reine visuelle Glitch-Artefakte laufen im Late-Game ueber _process (keine Dialoge/Unterbrechungen).

func _build_ui() -> void:
	var ctype := str(data.get("type", "normal"))
	var v := UIKit.margins(_stage, 24)
	v.add_theme_constant_override("separation", 8)
	# --- Kopfzeile: MENU | CRATE #N [· TYP] | ◆ Splitter ---
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	v.add_child(top)
	var back := UIKit.button(Loc.t("menu"), 18, UIKit.BTN, 62)
	back.custom_minimum_size = Vector2(108, 62)
	back.pressed.connect(func() -> void: nav.emit("menu", null))
	top.add_child(back)
	_title_label = UIKit.display_label(_title_text(), 24, _title_color(), HORIZONTAL_ALIGNMENT_CENTER)
	_thick_outline(_title_label, 9)
	_title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_title_label)
	_bal_label = UIKit.display_label(Loc.t("splitters_num", [GameState.splitters]), 26, UIKit.GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	_thick_outline(_bal_label, 9)
	_bal_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_bal_label.custom_minimum_size = Vector2(118, 0)
	top.add_child(_bal_label)
	# --- Kisten-HP-Leiste (füllt sich mit Schaden) ---
	var hp_row := HBoxContainer.new()
	hp_row.add_theme_constant_override("separation", 10)
	v.add_child(hp_row)
	var hp_lbl := UIKit.label(Loc.t("crack_label"), 20, UIKit.TEXT)
	hp_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hp_row.add_child(hp_lbl)
	_crate_bar = ProgressBar.new()
	_crate_bar.min_value = 0.0
	_crate_bar.max_value = 1.0
	_crate_bar.step = 0.001
	_crate_bar.show_percentage = false
	_crate_bar.custom_minimum_size = Vector2(0, 26)
	_crate_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_crate_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var fill_col := UIKit.ACCENT
	if ctype == "golden":
		fill_col = Color("ffb300")
	elif ctype == "fragile":
		fill_col = Color("0aa5d8")
	elif ctype == "tnt":
		fill_col = Color("ff5a3c")
	_crate_bar.add_theme_stylebox_override("background", UIKit.stylebox(Color(1, 1, 1, 0.65), 13, 0))
	_crate_bar.add_theme_stylebox_override("fill", UIKit.stylebox(fill_col, 13, 0))
	hp_row.add_child(_crate_bar)
	_crate_bar_label = UIKit.label("", 22, UIKit.TEXT, HORIZONTAL_ALIGNMENT_RIGHT)
	_crate_bar_label.custom_minimum_size = Vector2(88, 0)
	_crate_bar_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hp_row.add_child(_crate_bar_label)
	# --- Momentum-/Madness-Leiste ---
	var mom_row := HBoxContainer.new()
	mom_row.add_theme_constant_override("separation", 10)
	v.add_child(mom_row)
	var mom_lbl := UIKit.label(Loc.t("momentum"), 18, UIKit.TEXT)
	mom_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	mom_row.add_child(mom_lbl)
	_mom_bar = ProgressBar.new()
	_mom_bar.min_value = 0.0
	_mom_bar.max_value = 1.0
	_mom_bar.step = 0.001
	_mom_bar.show_percentage = false
	_mom_bar.custom_minimum_size = Vector2(0, 16)
	_mom_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mom_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_mom_bar.add_theme_stylebox_override("background", UIKit.stylebox(Color(1, 1, 1, 0.55), 8, 0))
	_mom_bar.add_theme_stylebox_override("fill", UIKit.stylebox(Color("ffd23f") if _madness_active else Color("ff4f9a"), 8, 0))
	mom_row.add_child(_mom_bar)
	_mom_label = UIKit.display_label(Loc.t("mult_fmt", [1.0]), 22, UIKit.TEXT, HORIZONTAL_ALIGNMENT_RIGHT)
	_thick_outline(_mom_label, 8)
	_mom_label.custom_minimum_size = Vector2(104, 0)
	_mom_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	mom_row.add_child(_mom_label)
	# --- 3D-Kiste (zentral, groß, lesbar) ---
	var center := CenterContainer.new()
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(center)
	crate3d = Crate3DView.new(crack)
	crate3d.set_palette_index(crate_number, ctype)
	crate3d.set_style(crate_style)
	crate3d.set_madness(_madness_active)
	crate3d.set_weirdness(_weirdness(), crate_number)
	crate3d.explode_duration = minf(0.92, LevelGenerator.crate_flow_delay_for(crate_number) * 0.9)
	crate3d.struck.connect(_on_struck)
	crate3d.glint_appeared.connect(_on_glint_appeared)
	center.add_child(crate3d)
	# --- Hinweiszeile ---
	_hint_label = UIKit.label(Loc.t("tap_hint") if crate_number <= 2 else Loc.t("crate_hint"), 21, UIKit.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint_label.custom_minimum_size = Vector2(0, 52)
	v.add_child(_hint_label)
	# --- Nächster Meilenstein (Horizont) ---
	_next_label = UIKit.display_label(_next_milestone_text(), 19, UIKit.ACCENT, HORIZONTAL_ALIGNMENT_CENTER)
	_thick_outline(_next_label, 7)
	v.add_child(_next_label)
	# --- Idle-Kasse direkt im HUD einsammeln (nur sichtbar, wenn etwas drin ist) ---
	_cash_btn = UIKit.button(Loc.t("collect_cash_fmt", [int(GameState.pool)]), 22, UIKit.GOLD, 62)
	_cash_btn.visible = false
	_cash_btn.pressed.connect(_on_collect_cash)
	v.add_child(_cash_btn)
	# --- Bottom: SHOP + AI TIP ---
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 10)
	v.add_child(buttons)
	_btn_shop = UIKit.button(Loc.t("shop"), 26, UIKit.BTN_ACCENT, 86)
	_btn_shop.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_shop.pressed.connect(_on_shop_pressed)
	buttons.add_child(_btn_shop)
	_btn_tip = UIKit.button(Loc.t("ai_tip"), 20, UIKit.BTN, 86)
	_btn_tip.custom_minimum_size = Vector2(156, 86)
	_btn_tip.pressed.connect(_on_tip_pressed)
	buttons.add_child(_btn_tip)
	# --- Flash-Layer (hinter der UI) ---
	_flash = ColorRect.new()
	_flash.color = Color(1, 1, 1, 0)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(_flash)
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_stage.move_child(_flash, 0)
	# Initialwerte
	_crate_bar.value = 0.0
	_crate_bar_label.text = Loc.t("hp_fmt", [crack.hp]) if crack != null else ""
	_mom_bar.value = 0.0
	_refresh_buttons()
	_refresh_cash_btn()
	_update_shop_ready()

func _title_text() -> String:
	var t := str(data.get("type", "normal"))
	var style_name := "" if crate_style == "default" else Loc.t("style_" + crate_style)
	if t == "normal":
		if style_name != "":
			return Loc.t("crate_style_fmt", [crate_number, style_name])
		return Loc.t("crate", [crate_number])
	if style_name != "":
		return Loc.t("crate_type_style_fmt", [crate_number, Loc.t("type_" + t), style_name])
	return Loc.t("crate_typed_fmt", [crate_number, Loc.t("type_" + t)])

func _title_color() -> Color:
	match str(data.get("type", "normal")):
		"golden":
			return Color("ffb300")
		"fragile":
			return Color("1bb7ea")
		"tnt":
			return Color("ff3b30")
	match crate_style:
		"realistic":
			return Color("b86b2e")
		"comic":
			return Color("ff2e3e")
		"pencil":
			return Color("4a4a58")
		"neon":
			return Color("00c8ff")
		"pixel":
			return Color("1fae62")
		"blueprint":
			return Color("1b6fd6")
		"hologram":
			return Color("b95cff")
	return Color("ff2e8a")

func _apply_damage_stats() -> void:
	if crate3d != null and is_instance_valid(crate3d):
		crate3d.manual_damage = GameState.damage_per_hit()
		crate3d.auto_damage = GameState.damage_per_hit()

func _next_milestone_text() -> String:
	var ms := LevelGenerator.next_milestone(crate_number, GameState.AUTOCLICKER_UNLOCK_LEVEL)
	if ms.is_empty():
		return ""
	var crate_i := int(ms["crate"])
	var in_n := maxi(1, crate_i - crate_number)
	match str(ms["kind"]):
		"autoclicker":
			return Loc.t("next_autoclicker_fmt", [in_n])
		"tier":
			return Loc.t("next_tier_fmt", [int(ms["value"]), in_n])
		"type":
			return Loc.t("next_type_fmt", [Loc.t("type_" + str(ms["value"])), in_n])
	return ""

func _start_taunt() -> void:
	if not bool(GameState.settings.get("llm", false)):
		return
	if coach == null:
		return
	coach.taunt(data, func(text: String) -> void:
		if not finished and not resolving and _hint_label != null and is_instance_valid(_hint_label):
			_hint_label.text = "\"%s\"" % text)

func _thick_outline(l: Label, size: int = 12, color: Color = UIKit.INK) -> void:
	l.add_theme_color_override("font_outline_color", color)
	l.add_theme_constant_override("outline_size", size)

func _reduce_motion() -> bool:
	return bool(GameState.settings.get("reduce_motion", false))

func _crate_screen_pos() -> Vector2:
	if crate3d != null and is_instance_valid(crate3d) and _fx != null and is_instance_valid(_fx):
		return crate3d.get_global_rect().get_center() - _fx.get_global_rect().position
	return size * 0.5 if size.x > 0.0 else Vector2(360, 560)

# --- Frame -----------------------------------------------------------------

func _process(delta: float) -> void:
	_t += delta
	if _auto_crit_sfx_cd > 0.0:
		_auto_crit_sfx_cd = maxf(0.0, _auto_crit_sfx_cd - delta)
	if _auto_hit_sfx_cd > 0.0:
		_auto_hit_sfx_cd = maxf(0.0, _auto_hit_sfx_cd - delta)
	if _auto_crit_fx_cd > 0.0:
		_auto_crit_fx_cd = maxf(0.0, _auto_crit_fx_cd - delta)
	if _auto_ui_cd > 0.0:
		_auto_ui_cd = maxf(0.0, _auto_ui_cd - delta)
	if _auto_coin_float_cd > 0.0:
		_auto_coin_float_cd = maxf(0.0, _auto_coin_float_cd - delta)
	if _auto_coin_pending > 0 and _auto_coin_float_cd <= 0.0 and not finished and not resolving and not _shop_open:
		_auto_coin_float_cd = 0.16
		_spawn_coin_float(_auto_coin_pending, false, true)
		_auto_coin_pending = 0
	_update_balance_display(delta)
	_refresh_cash_btn()
	_update_shop_ready()
	_apply_damage_stats()
	if data.is_empty() or finished or resolving or _shop_open:
		return
	# Auto-Hammer: endlose Geschwindigkeit (Intervall sinkt ohne Cap) -> Zeit-Akkumulator.
	# Bei sehr hohen Raten (viele Schwünge/Hits pro Frame) laeuft ein aggregierter Batch-Treffer
	# statt zehntausender Einzel-Calls; Crit-Muster, Twin-Hits, Schaden und Coins bleiben identisch.
	var interval := GameState.autoclicker_interval()
	if interval > 0.0 and GameState.autoclicker_unlocked(crate_number) and crate3d != null and not crate3d._opened:
		_auto_t += delta
		var swings := 0
		if _auto_t >= interval:
			swings = int(floor(_auto_t / interval))
			_auto_t -= float(swings) * interval
		var twin_per_swing := GameState.auto_twin_hits()
		if swings > 0 and (swings > AUTO_BATCH_SWING_THRESHOLD or swings * (1 + twin_per_swing) > AUTO_BATCH_HIT_THRESHOLD):
			_auto_swing_batch(swings)
			swings = 0
		for s in swings:
			if finished or resolving or _shop_open or crate3d == null or not is_instance_valid(crate3d) or crate3d._opened:
				break
			_auto_swing += 1
			var every := GameState.auto_crit_every()
			var is_crit := every > 0 and (_auto_swing % every == 0)
			var bonus := GameState.auto_power_bonus()
			crate3d.auto_hit(is_crit, bonus, 1.0, GameState.auto_crit_mult())
			if finished or resolving or _shop_open or crate3d._opened:
				break
			for i in twin_per_swing:
				if crate3d == null or not is_instance_valid(crate3d) or crate3d._opened or finished or resolving or _shop_open:
					break
				crate3d.auto_hit(false, bonus, GameState.AUTO_TWIN_DAMAGE_MULT)
	# Late-Game: rein visuelle Glitch-Artefakte (Chroma-Slices, UI-Zucken, kaputte Zahlen),
	# Haeufigkeit und Staerke skalieren mit der Weirdness. Keine Dialoge, keine Unterbrechungen.
	if bool(GameState.settings.get("glitches", true)) and not _reduce_motion():
		var w := _weirdness()
		if w > 0.10:
			_weird_t -= delta
			if _weird_t <= 0.0:
				_weird_t = randf_range(0.6, 1.9) / (0.5 + w * 1.9)
				if randf() < 0.25 + w * 0.62:
					_glitch_burst(randf_range(0.05, 0.11 + 0.16 * w), 0.25 + 0.70 * w, randf_range(0.0, 1.0))
					_jitter_ui_bit()
					if w > 0.55 and randf() < (w - 0.35) * 0.55:
						_spawn_weird_artifact()
	# Momentum klingt langsam ab (kein harter Reset)
	if momentum > 0.0:
		momentum = maxf(0.0, momentum - GameState.MOMENTUM_DECAY * delta)
		_update_momentum_ui()
	# Madness: dezente Dauer-Konfetti-Wolke
	if _madness_active and not _reduce_motion():
		_chaos_t -= delta
		if _chaos_t <= 0.0:
			_chaos_t = 0.7
			_spawn_confetti(_crate_screen_pos() + Vector2(randf_range(-160.0, 160.0), randf_range(-140.0, 140.0)), 7, 380.0)

func _auto_swing_batch(swings: int) -> void:
	## Aggregiert sehr hohe Auto-Hammer-Raten zu einem Strike-Event/Frame (fixe Kosten statt O(swings)).
	if swings <= 0 or crate3d == null or not is_instance_valid(crate3d) or crate3d._opened or finished or resolving or _shop_open or crack == null:
		return
	var crit_every := GameState.auto_crit_every()
	var twin_per := GameState.auto_twin_hits()
	var hp_left := crack.hp
	var total_dmg := GameState.auto_batch_damage(_auto_swing, swings)
	var use_swings := swings
	var will_break := total_dmg >= float(hp_left)
	if will_break:
		var lo := 1
		var hi := swings
		while lo < hi:
			var mid := lo + int((hi - lo) / 2)
			if GameState.auto_batch_damage(_auto_swing, mid) >= float(hp_left):
				hi = mid
			else:
				lo = mid + 1
		use_swings = lo
		total_dmg = GameState.auto_batch_damage(_auto_swing, use_swings)
	var crit_hits := 0
	if crit_every > 0:
		crit_hits = int(floor(float(_auto_swing + use_swings) / float(crit_every))) - int(floor(float(_auto_swing) / float(crit_every)))
	var main_hits := use_swings
	var twin_hits := use_swings * twin_per
	_auto_swing += use_swings
	var dmg := hp_left if will_break else maxi(1, int(total_dmg))
	crate3d.auto_batch(main_hits, crit_hits, twin_hits, dmg)

func _on_balance_changed(total: int) -> void:
	_balance_target = total
	if _bal_label != null and is_instance_valid(_bal_label):
		# Kein Tween-Spam bei schnellem Auto-Hammer: Popp nur starten, wenn gerade keiner laeuft.
		if _bal_tw != null and _bal_tw.is_valid() and _bal_tw.is_running():
			return
		_bal_label.pivot_offset = _bal_label.size * 0.5
		_bal_label.scale = Vector2(1.16, 1.16)
		_bal_tw = create_tween()
		_bal_tw.tween_property(_bal_label, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _update_balance_display(delta: float) -> void:
	## Splitters rollen hoch statt zu springen (Number-go-up-Juice).
	if _bal_label == null or not is_instance_valid(_bal_label):
		return
	var target := float(_balance_target)
	if not is_equal_approx(_shown_balance, target):
		_shown_balance = move_toward(_shown_balance, target, maxf(60.0, absf(target - _shown_balance) * 10.0) * delta)
		if absf(target - _shown_balance) < 0.5:
			_shown_balance = target
	var want := Loc.t("splitters_num", [int(round(_shown_balance))])
	if _bal_label.text != want:
		_bal_label.text = want

func _refresh_cash_btn() -> void:
	if _cash_btn == null or not is_instance_valid(_cash_btn):
		return
	var amt := int(GameState.pool)
	if amt == _cash_shown:
		return
	_cash_shown = amt
	_cash_btn.visible = amt >= 1
	if amt >= 1:
		_cash_btn.text = Loc.t("collect_cash_fmt", [amt])

func _on_collect_cash() -> void:
	var gain := GameState.collect_pool()
	if gain > 0:
		GameState.play_sfx("powerup", 1.05, -5.0)
		_spawn_coin_float(gain, false, true)
		_refresh_cash_btn()

func _update_shop_ready() -> void:
	if _btn_shop == null or not is_instance_valid(_btn_shop):
		return
	var ready := not _shop_open and GameState.can_buy_any(crate_number)
	if ready == _shop_ready:
		return
	_shop_ready = ready
	_btn_shop.text = Loc.t("shop_ready") if ready else Loc.t("shop")

func _show_tap_callout() -> void:
	## Auf Kiste 1: wippender TAP!-Hinweis direkt über der Kiste, verschwindet beim ersten Treffer.
	if crate3d == null or not is_instance_valid(crate3d):
		return
	_tap_callout = UIKit.display_label(Loc.t("tap_callout"), 48, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	_thick_outline(_tap_callout, 16)
	_tap_callout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tap_callout.size = Vector2(220, 70)
	_tap_callout.position = Vector2((Crate3DView.VIEW_SIZE - 220.0) * 0.5, 24.0)
	_tap_callout.pivot_offset = Vector2(110, 35)
	crate3d.add_child(_tap_callout)
	_tap_callout_tw = _tap_callout.create_tween().set_loops()
	_tap_callout_tw.tween_property(_tap_callout, "position:y", 8.0, 0.32).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tap_callout_tw.parallel().tween_property(_tap_callout, "scale", Vector2(1.12, 1.12), 0.32)
	_tap_callout_tw.tween_property(_tap_callout, "position:y", 24.0, 0.32).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tap_callout_tw.parallel().tween_property(_tap_callout, "scale", Vector2.ONE, 0.32)

func _hide_tap_callout() -> void:
	if _tap_callout_tw != null and _tap_callout_tw.is_valid():
		_tap_callout_tw.kill()
	_tap_callout_tw = null
	if _tap_callout != null and is_instance_valid(_tap_callout):
		_tap_callout.queue_free()
	_tap_callout = null

func _refresh_buttons() -> void:
	# SHOP bleibt immer erreichbar (auch waehrend Explosion/Feier); nur AI TIP pausiert.
	if _btn_shop != null and is_instance_valid(_btn_shop):
		_btn_shop.disabled = false
	if _btn_tip != null and is_instance_valid(_btn_tip):
		_btn_tip.disabled = finished or resolving or _shop_open

# --- Treffer-Feedback ------------------------------------------------------

func _on_glint_appeared() -> void:
	GameState.play_sfx("tap", 1.6, -8.0)
	if not finished and not resolving and _hint_label != null and is_instance_valid(_hint_label) and crate_number <= 5:
		_hint_label.text = Loc.t("glint_hint")

func _on_struck(info: Dictionary) -> void:
	if crack == null or finished:
		return
	_hide_tap_callout()
	var is_auto: bool = bool(info.get("auto", false))
	var crit: bool = bool(info.get("crit", false))
	var broken: bool = bool(info.get("broken", false))
	var progress: float = float(info.get("progress", 0.0))
	var main_hits: int = int(info.get("main_hits", 1))
	var crit_hits: int = int(info.get("crit_hits", 1 if crit else 0))
	var twin_hits: int = int(info.get("twin_hits", 0))
	# Momentum steigt bei manuellen Hits (Auto nur wenig), Crit gibt Bonus; Batch summiert alle Hits.
	var gain: float = (GameState.MOMENTUM_AUTO_GAIN if is_auto else GameState.MOMENTUM_MANUAL_GAIN) * float(main_hits + twin_hits)
	if is_auto:
		gain += GameState.MOMENTUM_CRIT_BONUS * float(crit_hits)
	elif crit:
		gain += GameState.MOMENTUM_CRIT_BONUS
	momentum = clampf(momentum + gain, 0.0, GameState.MOMENTUM_MAX)
	var mult: float = GameState.momentum_multiplier(momentum)
	var coins: int
	if is_auto and bool(info.get("batch", false)):
		var crit_coin: int = LevelGenerator.hit_coins(data, GameState.coin_multiplier(), mult, true, true)
		var normal_coin: int = LevelGenerator.hit_coins(data, GameState.coin_multiplier(), mult, false, true)
		coins = crit_hits * crit_coin + (main_hits - crit_hits + twin_hits) * normal_coin
	else:
		coins = LevelGenerator.hit_coins(data, GameState.coin_multiplier(), mult, crit, is_auto)
	_crate_gain += coins
	_tap_gain += coins
	GameState.add_splitters(coins)
	# Sound: Pitch-Leiter je Momentum + leichte Zufallsvariation; Auto-Hits stark gedrosselt
	var pitch: float = 0.9 + 0.08 * momentum + randf_range(-0.03, 0.03)
	if crit:
		if is_auto:
			if _auto_crit_sfx_cd <= 0.0:
				_auto_crit_sfx_cd = 0.28
				GameState.play_sfx("crit", 0.98 + 0.01 * momentum, -5.0)
		else:
			GameState.play_sfx("crit", 0.98 + 0.012 * momentum, -1.0)
	else:
		if is_auto:
			if _auto_hit_sfx_cd <= 0.0:
				_auto_hit_sfx_cd = 0.09
				GameState.play_sfx("crack_hit", pitch * 0.85, -7.0)
		else:
			GameState.play_sfx("crack_hit", pitch, -3.0)
	# Zahlen-Floats: manuelle Hits einzeln; Auto-Hammer gebuendelt (~6/s) und im Late-Game
	# weiter ueber den Screen verteilt.
	if is_auto:
		_auto_coin_pending += coins
		if _auto_coin_float_cd <= 0.0:
			_auto_coin_float_cd = 0.16
			_spawn_coin_float(_auto_coin_pending, false, true)
			_auto_coin_pending = 0
	else:
		_spawn_coin_float(coins, crit, false)
		if crit:
			_spawn_crit_pop()
	# UI nur bei manuellen Hits / Bruch oder ~20 Hz bei Auto-Hammer aktualisieren
	var do_ui: bool = (not is_auto) or broken or (_auto_ui_cd <= 0.0)
	if do_ui:
		if is_auto:
			_auto_ui_cd = 0.05
		_update_crate_bar(progress)
		_update_momentum_ui()
		if not broken and _hint_label != null and is_instance_valid(_hint_label):
			if crit:
				_hint_label.text = Loc.t("crit_gain_fmt", [coins])
			elif is_auto:
				_hint_label.text = Loc.t("auto_gain_fmt", [coins])
			else:
				_hint_label.text = Loc.t("hit_gain_fmt", [coins])
	# Feedback-Budget: manuelle Treffer voll, Auto-Hammer stark gedrosselt (Performance!)
	if crit:
		if is_auto:
			if _auto_crit_fx_cd <= 0.0:
				_auto_crit_fx_cd = 0.38
				_flash_color(Color(1.0, 0.85, 0.3), 0.10, 0.14)
				_shake(2.6, 0.09)
				_spawn_confetti(_crate_screen_pos(), 8, 560.0)
				_spawn_crit_pop()
		else:
			_flash_color(Color(1.0, 0.85, 0.3), 0.22, 0.22)
			_shake(7.0, 0.18)
			_hitstop(0.035)
			_vibrate(18)
			_spawn_confetti(_crate_screen_pos(), 26, 720.0)
	elif not broken and not is_auto:
		_flash_color(Color(1.0, 1.0, 1.0), 0.05, 0.10)
		_shake(1.8, 0.06)
		_spawn_confetti(_crate_screen_pos() + Vector2(randf_range(-30.0, 30.0), randf_range(-30.0, 30.0)), 5, 380.0)
	if broken:
		_on_crate_broken()

func _update_crate_bar(progress: float) -> void:
	if _crate_bar != null and is_instance_valid(_crate_bar):
		_crate_bar.value = clampf(progress, 0.0, 1.0)
	if _crate_bar_label != null and is_instance_valid(_crate_bar_label) and crack != null:
		_crate_bar_label.text = Loc.t("hp_fmt", [maxi(0, crack.hp)])

func _update_momentum_ui() -> void:
	if _mom_bar == null or not is_instance_valid(_mom_bar):
		return
	_mom_bar.value = clampf(momentum / GameState.MOMENTUM_MAX, 0.0, 1.0)
	var want := false
	if _madness_active:
		want = momentum >= GameState.MOMENTUM_MAX - 0.8
	else:
		want = momentum >= GameState.MOMENTUM_MAX - 0.05
	if want != _madness_active:
		_madness_active = want
		if crate3d != null and is_instance_valid(crate3d):
			crate3d.set_madness(_madness_active)
		_mom_bar.add_theme_stylebox_override("fill", UIKit.stylebox(Color("ffd23f") if _madness_active else Color("ff4f9a"), 8, 0))
		if _madness_active:
			if _hint_label != null and is_instance_valid(_hint_label) and not finished:
				_hint_label.text = Loc.t("madness_triggered")
			_flash_color(Color(1.0, 0.45, 0.8), 0.16, 0.22)
	if _mom_label != null and is_instance_valid(_mom_label):
		var want_text := Loc.t("madness") if _madness_active else Loc.t("mult_fmt", [GameState.momentum_multiplier(momentum)])
		if _mom_label.text != want_text:
			_mom_label.text = want_text
			_mom_label.add_theme_color_override("font_color", Color("ffb300") if _madness_active else UIKit.TEXT)

func _on_crate_broken() -> void:
	if finished or resolving:
		return
	if _auto_coin_pending > 0:
		_spawn_coin_float(_auto_coin_pending, false, true)
		_auto_coin_pending = 0
	finished = true
	resolving = true
	var ctype := str(data.get("type", "normal"))
	var bonus: int = LevelGenerator.break_coins(data, GameState.coin_multiplier())
	_crate_gain += bonus
	_break_gain += bonus
	GameState.add_splitters(bonus)
	var model_index := CrateLibrary.index_for_level(crate_number)
	var is_new := not GameState.collected.has(model_index)
	GameState.record_break(crate_number, model_index)
	var collection_complete := false
	if is_new:
		# Sammlungs-Bonus fuer jede erstmals geknackte Kisten-Art (25er-Set).
		var coll_bonus := 10 + 2 * int(data.get("tier", 0))
		if GameState.collection_count() >= CrateLibrary.count():
			coll_bonus += 100
			collection_complete = true
		_crate_gain += coll_bonus
		_bonus_gain += coll_bonus
		GameState.add_splitters(coll_bonus)
	var next_tier := LevelGenerator.tier_for(crate_number + 1)
	var tier_up := next_tier > int(data.get("tier", 0))
	var mega := ctype == "tnt" or ctype == "golden" or crate_number % 5 == 0 or _madness_active
	var strength := 22.0 if ctype == "tnt" else (18.0 if mega else 15.0)
	var flow_delay := LevelGenerator.crate_flow_delay_for(crate_number)
	GameState.play_sfx("crack", 1.0, -1.0)
	get_tree().create_timer(minf(0.12, flow_delay * 0.35)).timeout.connect(func() -> void:
		if is_instance_valid(self):
			GameState.play_sfx("win", 1.0, -3.0))
	if ctype == "tnt" or ctype == "golden":
		GameState.play_sfx("powerup", 1.2, -4.0)
	if is_new:
		GameState.play_sfx("powerup", 1.35, -6.0)
	_shake(strength, minf(0.34, maxf(0.08, flow_delay)))
	_hitstop(minf(0.05, flow_delay * 0.2))
	_vibrate(32)
	_flash_color(Color(1.0, 0.9, 0.55), 0.38, minf(0.45, maxf(0.08, flow_delay)))
	_spawn_confetti(_crate_screen_pos(), 90, 980.0)
	if mega:
		_mega_explosion()
	if _hint_label != null and is_instance_valid(_hint_label):
		_hint_label.text = ""
	_refresh_buttons()
	_celebrate(ctype, _crate_gain, mega, is_new, model_index, collection_complete, tier_up, next_tier, flow_delay)
	var next_level := crate_number + 1
	get_tree().create_timer(flow_delay).timeout.connect(func() -> void:
		if is_instance_valid(self) and is_inside_tree() and crate_number == next_level - 1:
			if _shop_open:
				_pending_next_level = next_level
			else:
				_start_crate(next_level))

func _celebrate(ctype: String, total_gain: int, mega: bool, is_new: bool = false, model_index: int = -1, collection_complete: bool = false, tier_up: bool = false, next_tier: int = 0, delay: float = 1.04) -> void:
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
	var title_text := Loc.t("crate_cracked")
	var tc := Color.WHITE
	if ctype == "tnt":
		title_text = Loc.t("crate_tnt")
		tc = Color("ffd23f")
	elif ctype == "golden":
		title_text = Loc.t("crate_golden")
		tc = Color("ffe45e")
	var title := UIKit.display_label(title_text, 56 if not mega else 60, tc)
	_thick_outline(title, 15)
	v.add_child(title)
	if is_new and model_index >= 0:
		var nl := UIKit.display_label(Loc.t("new_crate_fmt", [CrateLibrary.display_name(model_index)]), 28, Color.WHITE)
		_thick_outline(nl, 10)
		v.add_child(nl)
	if collection_complete:
		var cl := UIKit.display_label(Loc.t("collection_complete"), 26, Color("ffe45e"))
		_thick_outline(cl, 9)
		v.add_child(cl)
	if tier_up:
		var tl := UIKit.display_label(Loc.t("tier_up_fmt", [next_tier]), 30, Color("7cf2ff"))
		_thick_outline(tl, 10)
		v.add_child(tl)
	if mega and ctype == "normal":
		var al := UIKit.display_label(Loc.t("all_exploded"), 32, Color.WHITE)
		_thick_outline(al, 11)
		v.add_child(al)
	var gl := UIKit.display_label(Loc.t("crate_total_fmt", [total_gain]), 44, Color("8dffbf"))
	_thick_outline(gl, 14)
	v.add_child(gl)
	var breakdown_text: String = Loc.t("crate_breakdown_bonus_fmt", [_tap_gain, _break_gain, _bonus_gain]) if _bonus_gain > 0 else Loc.t("crate_breakdown_fmt", [_tap_gain, _break_gain])
	var bl := UIKit.display_label(breakdown_text, 24, Color.WHITE)
	_thick_outline(bl, 8)
	v.add_child(bl)
	layer.modulate.a = 0.0
	var total := maxf(0.12, delay - 0.14)
	var fin := minf(0.08, total * 0.12)
	var fout := minf(0.18, total * 0.24)
	var hold := maxf(0.02, total - fin - fout)
	var tw := layer.create_tween()
	tw.tween_property(layer, "modulate:a", 1.0, fin)
	tw.tween_interval(hold)
	tw.tween_property(layer, "modulate:a", 0.0, fout)
	tw.tween_callback(layer.queue_free)

# --- Shop / AI Tip ---------------------------------------------------------

func _on_shop_pressed() -> void:
	if _shop_open or _overlay != null:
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
	_refresh_buttons()

func _close_shop() -> void:
	if _shop_panel != null and is_instance_valid(_shop_panel):
		_shop_panel.queue_free()
	_shop_panel = null
	_shop_open = false
	_apply_damage_stats()
	_refresh_buttons()
	if _pending_next_level > 0:
		var lvl := _pending_next_level
		_pending_next_level = 0
		_start_crate(lvl)

func _on_tip_pressed() -> void:
	if finished or resolving or _shop_open or coach == null:
		return
	_hint_label.text = Loc.t("tip_loading")
	coach.hint(data, func(text: String) -> void:
		if is_instance_valid(self) and not finished and not resolving and _hint_label != null and is_instance_valid(_hint_label):
			_hint_label.text = Loc.t("tip_fmt", [text]))

# --- Juice-Helfer ----------------------------------------------------------

func _flash_color(c: Color, alpha: float, dur: float) -> void:
	if _flash == null or not is_instance_valid(_flash) or _reduce_motion():
		return
	if _flash_tw != null and _flash_tw.is_valid():
		_flash_tw.kill()
	_flash.color = Color(c.r, c.g, c.b, alpha)
	_flash_tw = create_tween()
	_flash_tw.tween_property(_flash, "color:a", 0.0, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func _shake(strength: float = 16.0, duration: float = 0.3) -> void:
	if strength <= 0.0 or _reduce_motion():
		return
	if _shake_tw != null and _shake_tw.is_valid():
		_shake_tw.kill()
	position = Vector2.ZERO
	var steps := 6
	var tw := create_tween()
	_shake_tw = tw
	for i in steps:
		var k := 1.0 - float(i) / float(steps)
		var off := Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * strength * k
		tw.tween_property(self, "position", off, duration / float(steps))
	tw.tween_property(self, "position", Vector2.ZERO, 0.04)

func _hitstop(duration: float) -> void:
	if _reduce_motion() or duration <= 0.0 or _hitstop_pending:
		return
	_hitstop_pending = true
	Engine.time_scale = 0.06
	var t := get_tree().create_timer(duration, true, false, true)
	t.timeout.connect(_end_hitstop)

func _end_hitstop() -> void:
	_hitstop_pending = false
	Engine.time_scale = 1.0

func _vibrate(ms: int) -> void:
	if OS.has_feature("mobile") and bool(GameState.settings.get("vibration", true)) and not _reduce_motion():
		Input.vibrate_handheld(ms)

func _get_confetti_tex() -> ImageTexture:
	if _confetti_tex == null:
		var img := Image.create(8, 8, false, Image.FORMAT_RGBA8)
		img.fill(Color.WHITE)
		_confetti_tex = ImageTexture.create_from_image(img)
	return _confetti_tex

func _spawn_confetti(pos: Vector2, amount: int, speed: float) -> void:
	if _fx == null or not is_instance_valid(_fx):
		return
	var active := 0
	for ch in _fx.get_children():
		if ch is CPUParticles2D:
			active += 1
	var cap := 4 if _reduce_motion() else 8
	if active >= cap:
		return
	if _reduce_motion():
		amount = maxi(1, int(float(amount) * 0.35))
	var p := CPUParticles2D.new()
	p.texture = _get_confetti_tex()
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

func _weirdness() -> float:
	## 0 = fruehes Spiel, 1 = Late-Game (ab ~Kiste 140): Zahlen streuen weiter, UI/Artefakte werden wilder.
	return LevelGenerator.weirdness_for(crate_number)

func _float_spawn_pos(spread_scale: float = 1.0, vertical_bias: float = 0.0) -> Vector2:
	## Spaetes Spiel: Zahlen/Marker ueber den ganzen Screen verteilt statt im Kisten-Zentrum.
	var w := _weirdness()
	var vp := size if size.x > 0.0 else Vector2(720.0, 1280.0)
	var center := _crate_screen_pos()
	var margin_x := 155.0
	var min_y := 180.0
	var max_y := vp.y - 270.0
	if w <= 0.05:
		return Vector2(clampf(center.x + randf_range(-70.0, 70.0), margin_x, vp.x - margin_x), clampf(center.y + randf_range(-30.0, 30.0) + vertical_bias, min_y, max_y))
	var rx := lerpf(110.0, vp.x * 0.5 - margin_x, w) * spread_scale
	var ry := lerpf(90.0, (max_y - min_y) * 0.48, w) * spread_scale
	var p := center + Vector2(randf_range(-rx, rx), randf_range(-ry, ry) + vertical_bias)
	if w > 0.25 and randf() < w * 0.38:
		p = Vector2(randf_range(margin_x, vp.x - margin_x), randf_range(min_y, max_y))
	return Vector2(clampf(p.x, margin_x, vp.x - margin_x), clampf(p.y, min_y, max_y))

func _prune_fx_labels() -> void:
	var alive: Array = []
	for n in _fx_labels:
		if n != null and is_instance_valid(n) and not (n as Node).is_queued_for_deletion():
			alive.append(n)
	_fx_labels = alive

func _spawn_coin_float(amount: int, crit: bool, auto: bool) -> void:
	if _fx == null or not is_instance_valid(_fx):
		return
	_prune_fx_labels()
	if _fx_labels.size() >= 8:
		return
	var col := Color("ffe45e")
	if crit:
		col = Color("ffd23f")
	elif auto:
		col = Color("c9ecff")
	var l := UIKit.display_label("+%d" % amount, 42 if crit else (22 if auto else 28), col, HORIZONTAL_ALIGNMENT_CENTER)
	_thick_outline(l, 10)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx.add_child(l)
	_fx_labels.append(l)
	l.size = Vector2(240, 52)
	l.position = _float_spawn_pos(1.0, -20.0) - Vector2(120, 26)
	var tw := l.create_tween().set_parallel(true)
	tw.tween_property(l, "position:y", l.position.y - (100.0 if crit else 70.0), 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "modulate:a", 0.0, 0.3).set_delay(0.3)
	tw.chain().tween_callback(l.queue_free)

func _spawn_crit_pop() -> void:
	## 2D-CRIT!-Stempel; im Late-Game weiter verteilt und staerker verkippt.
	if _fx == null or not is_instance_valid(_fx):
		return
	_prune_fx_labels()
	if _fx_labels.size() >= 8:
		return
	var w := _weirdness()
	var l := UIKit.display_label(Loc.t("crit_pop"), 46, Color("ffd23f"), HORIZONTAL_ALIGNMENT_CENTER)
	_thick_outline(l, 12)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx.add_child(l)
	_fx_labels.append(l)
	l.size = Vector2(320, 70)
	l.position = _float_spawn_pos(0.95, -40.0) - Vector2(160, 35)
	l.pivot_offset = Vector2(160, 35)
	l.rotation = deg_to_rad(randf_range(-6.0, 6.0) * (1.0 + w * 1.6))
	l.scale = Vector2(0.55, 0.55)
	var tw := l.create_tween().set_parallel(true)
	tw.tween_property(l, "scale", Vector2(1.18, 1.18), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "position:y", l.position.y - 60.0, 0.62).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "modulate:a", 0.0, 0.2).set_delay(0.42)
	tw.chain().tween_property(l, "scale", Vector2(1.0, 1.0), 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.chain().tween_callback(l.queue_free)

func _mega_explosion() -> void:
	## "ALLES EXPLODIERT": viele Bonbon-Kisten fliegen gleichzeitig über den Screen.
	if _reduce_motion():
		return
	var colors := [Color("ff4f9a"), Color("ff9a1f"), Color("ffd93d"), Color("4fd9ff"), Color("8a5cff"), Color("5fe08a"), Color("ffffff")]
	var count := 16 + GameState.madness_tier() * 2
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
	for k in 3:
		_spawn_confetti(Vector2(randf_range(120.0, 600.0), randf_range(260.0, 1040.0)), 30, 900.0)

# --- Absichtliche Fake-Glitches / "Spiel kaputt"-Momente (harmlos, toggelbar) ---------

func _setup_glitch_layer() -> void:
	_glitch_layer = ColorRect.new()
	_glitch_layer.color = Color.WHITE
	_glitch_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_glitch_layer.z_index = 60
	_glitch_layer.visible = false
	add_child(_glitch_layer)
	_glitch_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var sh_path := "res://assets/shaders/glitch_overlay.gdshader"
	if ResourceLoader.exists(sh_path):
		var sh: Shader = load(sh_path)
		if sh != null:
			_glitch_mat = ShaderMaterial.new()
			_glitch_mat.shader = sh
			_glitch_layer.material = _glitch_mat

func _glitch_burst(duration: float = 0.28, strength: float = 1.0, sd: float = 0.0) -> void:
	if _glitch_layer == null or _glitch_mat == null or _reduce_motion():
		return
	if _glitch_tw != null and _glitch_tw.is_valid():
		_glitch_tw.kill()
	_glitch_layer.visible = true
	_glitch_mat.set_shader_parameter("seed", sd)
	_glitch_mat.set_shader_parameter("intensity", strength)
	_glitch_tw = create_tween()
	_glitch_tw.tween_method(func(v: float) -> void: _glitch_mat.set_shader_parameter("intensity", v), strength, 0.0, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_glitch_tw.tween_callback(func() -> void: _glitch_layer.visible = false)

func _jitter_ui_bit() -> void:
	var targets: Array = [_title_label, _next_label, _bal_label, _mom_label, _hint_label]
	var t: Control = targets[randi() % targets.size()]
	if t == null or not is_instance_valid(t):
		return
	var orig_rot := t.rotation
	var tw := t.create_tween()
	tw.tween_property(t, "rotation", deg_to_rad(randf_range(-9.0, 9.0)), 0.04)
	tw.tween_interval(0.07)
	tw.tween_property(t, "rotation", orig_rot, 0.05)

func _spawn_weird_artifact() -> void:
	## Late-Game-Artefakt: kaputte Zahlen/Begriffe flimmern ueber den Screen.
	if _fx == null or not is_instance_valid(_fx):
		return
	_prune_fx_labels()
	if _fx_labels.size() >= 8:
		return
	var texts := ["ERR", "NaN", "0x4F", "SEGFAULT", "NULL", "STACK?", "404", "OVERFLOW", "-9999", "???"]
	var cols := [Color("ff5af0"), Color("5ae8ff"), Color("ffd23f"), Color("ffffff")]
	var l := UIKit.display_label(str(texts[randi() % texts.size()]), randi_range(24, 38), cols[randi() % cols.size()], HORIZONTAL_ALIGNMENT_CENTER)
	_thick_outline(l, 8)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx.add_child(l)
	_fx_labels.append(l)
	l.position = _float_spawn_pos(1.05, randf_range(-40.0, 40.0))
	l.rotation = deg_to_rad(randf_range(-14.0, 14.0))
	var tw := l.create_tween().set_parallel(true)
	tw.tween_property(l, "position:y", l.position.y - 70.0, 0.85).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "modulate:a", 0.0, 0.25).set_delay(0.5)
	tw.chain().tween_callback(l.queue_free)
