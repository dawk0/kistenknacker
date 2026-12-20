class_name ShopPanel
extends Control
## In-Game-Shop (Overlay über dem Spiel): Upgrades (Hammer, Feinere Späne, Auto-Hammer)
## + Auto-Cracker (Idle). Pausiert die Kiste solange offen (GameScreen stoppt Auto-Hammer & Momentum).

signal closed
signal toast(text: String)

var crate_number: int = 1
var _content: VBoxContainer
var _bal: Label
var _status: Label
var _scroll: ScrollContainer
var _pool_label: Label
var _pool_btn: Button

func _init(crate: int = 1) -> void:
	crate_number = maxi(1, crate)
	mouse_filter = Control.MOUSE_FILTER_STOP

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0.42, 0.16, 0.6, 0.55)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var p := UIKit.panel(UIKit.PANEL, 30, 20)
	add_child(p)
	p.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	p.offset_left = 22
	p.offset_right = -22
	p.offset_top = 64
	p.offset_bottom = -64
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	p.add_child(root)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	root.add_child(top)
	var title := UIKit.display_label(Loc.t("shop"), 40, UIKit.ACCENT, HORIZONTAL_ALIGNMENT_LEFT)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top.add_child(title)
	_bal = UIKit.display_label("", 28, UIKit.GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	_bal.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top.add_child(_bal)
	var close_b := UIKit.button(Loc.t("close"), 22, UIKit.BTN, 64)
	close_b.custom_minimum_size = Vector2(132, 64)
	close_b.pressed.connect(func() -> void: closed.emit())
	top.add_child(close_b)
	_status = UIKit.label("", 21, UIKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	root.add_child(_status)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(_scroll)
	_content = VBoxContainer.new()
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_theme_constant_override("separation", 12)
	_scroll.add_child(_content)
	_rebuild()
	GameState.splitters_changed.connect(func(_t: int) -> void: _refresh_balance())

func _refresh_balance() -> void:
	if _bal != null and is_instance_valid(_bal):
		_bal.text = Loc.t("splitters_num", [GameState.splitters])

func _process(_delta: float) -> void:
	if _pool_label != null and is_instance_valid(_pool_label):
		_pool_label.text = Loc.t("cash_fmt", [int(GameState.pool)])
	if _pool_btn != null and is_instance_valid(_pool_btn):
		_pool_btn.disabled = int(GameState.pool) <= 0

func _set_status(text: String) -> void:
	_status.text = text

func _fmt_interval(v: float) -> String:
	if v >= 0.1:
		return "%.2f s" % v
	if v >= 0.01:
		return "%.3f s" % v
	if v >= 0.001:
		return "%.4f s" % v
	if v >= 0.000001:
		return "%.6f s" % v
	return "%.2e s" % v

func _buy_upgrade(key: String) -> void:
	if GameState.buy_upgrade(key, crate_number):
		GameState.play_sfx("powerup", 1.05, -4.0)
		_set_status(Loc.t("bought_fmt", [_upgrade_title(key)]))
		_rebuild()

func _on_collect() -> void:
	var gain := GameState.collect_pool()
	if gain > 0:
		GameState.play_sfx("powerup", 1.0, -4.0)
		_set_status(Loc.t("splitters_gain", [gain]))
	_rebuild()

func _upgrade_title(key: String) -> String:
	match key:
		"damage":
			return Loc.t("upgrade_damage")
		"coin":
			return Loc.t("upgrade_coin")
		"autoclicker":
			return Loc.t("autoclicker_title")
		"auto_power":
			return Loc.t("auto_power_title")
		"auto_crit":
			return Loc.t("auto_crit_title")
		"auto_twin":
			return Loc.t("auto_twin_title")
		"automat":
			return Loc.t("upgrade_automat")
		"value":
			return Loc.t("upgrade_value")
		"offline":
			return Loc.t("upgrade_offline")
	return key

func _rebuild() -> void:
	if _content == null or not is_instance_valid(_content):
		return
	var sy := _scroll.scroll_vertical if _scroll != null and is_instance_valid(_scroll) else 0
	for c in _content.get_children():
		c.queue_free()
	_refresh_balance()
	# --- Upgrades: Hammer + Feinere Späne ---
	_content.add_child(UIKit.display_label(Loc.t("upgrades_title"), 26, UIKit.ACCENT, HORIZONTAL_ALIGNMENT_LEFT))
	_content.add_child(_upgrade_row("damage", Loc.t("upgrade_damage"), Loc.t("upgrade_damage_desc_fmt", [GameState.damage_per_hit()])))
	_content.add_child(_upgrade_row("coin", Loc.t("upgrade_coin"), Loc.t("upgrade_coin_desc_fmt", [GameState.coin_multiplier()])))
	# --- Auto-Hammer (ab Kiste 6) ---
	var unlocked := GameState.autoclicker_unlocked(crate_number)
	var lv := GameState.upgrade_level("autoclicker")
	var ap := UIKit.panel(UIKit.PANEL, 24, 18)
	_content.add_child(ap)
	var av := VBoxContainer.new()
	av.add_theme_constant_override("separation", 8)
	ap.add_child(av)
	av.add_child(UIKit.display_label(Loc.t("autoclicker_title"), 30, UIKit.ACCENT, HORIZONTAL_ALIGNMENT_LEFT))
	var desc_text := Loc.t("autoclicker_desc")
	if lv > 0:
		desc_text = Loc.t("autoclicker_desc_fmt", [_fmt_interval(GameState.autoclicker_interval()), lv])
	var desc := UIKit.label(desc_text, 22, UIKit.MUTED)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	av.add_child(desc)
	var arow := HBoxContainer.new()
	arow.add_theme_constant_override("separation", 10)
	av.add_child(arow)
	if unlocked:
		if lv > 0:
			var next_interval := maxf(GameState.AUTOCLICKER_INTERVAL_FLOOR, GameState.AUTOCLICKER_BASE_INTERVAL * pow(GameState.AUTOCLICKER_SPEEDUP, float(lv)))
			var stat_text := Loc.t("autoclicker_lv_fmt", [lv, _fmt_interval(next_interval)])
			var stat := UIKit.label(stat_text, 23, UIKit.TEXT)
			stat.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			stat.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			arow.add_child(stat)
		else:
			var sp := Control.new()
			sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			arow.add_child(sp)
		var price := GameState.upgrade_price("autoclicker")
		var b := UIKit.button(Loc.t("buy_fmt", [price]), 24, UIKit.BTN_ACCENT, 76)
		b.custom_minimum_size = Vector2(186, 76)
		b.disabled = GameState.splitters < price
		b.pressed.connect(func() -> void: _buy_upgrade("autoclicker"))
		arow.add_child(b)
		# --- Auto-Hammer-Module: Heavy Auto-Hammer, Auto Glint, Twin Hammers ---
		_content.add_child(UIKit.display_label(Loc.t("auto_modules_title"), 24, UIKit.ACCENT, HORIZONTAL_ALIGNMENT_LEFT))
		var crit_lv := GameState.upgrade_level("auto_crit")
		var crit_desc: String
		if crit_lv <= 0:
			crit_desc = Loc.t("auto_crit_next_fmt", [4])
		elif crit_lv < 4:
			crit_desc = Loc.t("auto_crit_active_fmt", [GameState.auto_crit_every()])
		else:
			crit_desc = Loc.t("auto_crit_every_fmt", [GameState.auto_crit_mult()])
		var twin_lv := GameState.upgrade_level("auto_twin")
		var twin_desc := Loc.t("auto_twin_none") if twin_lv <= 0 else Loc.t("auto_twin_desc_fmt", [GameState.auto_twin_hits()])
		_content.add_child(_upgrade_row("auto_power", Loc.t("auto_power_title"), Loc.t("auto_power_desc_fmt", [GameState.auto_damage_per_hit()])))
		_content.add_child(_upgrade_row("auto_crit", Loc.t("auto_crit_title"), crit_desc))
		_content.add_child(_upgrade_row("auto_twin", Loc.t("auto_twin_title"), twin_desc))
	else:
		var lock_l := UIKit.label(Loc.t("autoclicker_locked_fmt", [GameState.AUTOCLICKER_UNLOCK_LEVEL]), 24, UIKit.MUTED)
		lock_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lock_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lock_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		arow.add_child(lock_l)
	# --- Auto-Cracker (Idle) ---
	_content.add_child(UIKit.display_label(Loc.t("auto_title"), 26, UIKit.ACCENT, HORIZONTAL_ALIGNMENT_LEFT))
	var auto_panel := UIKit.panel(UIKit.PANEL, 22, 16)
	_content.add_child(auto_panel)
	var av2 := VBoxContainer.new()
	av2.add_theme_constant_override("separation", 8)
	auto_panel.add_child(av2)
	var stats := UIKit.label(Loc.t("auto_stats_fmt", [GameState.automat_crate_rate(), GameState.crate_value(), GameState.offline_cap_hours()]), 21, UIKit.MUTED)
	stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	av2.add_child(stats)
	var pool_row := HBoxContainer.new()
	pool_row.add_theme_constant_override("separation", 10)
	av2.add_child(pool_row)
	_pool_label = UIKit.label(Loc.t("cash_fmt", [int(GameState.pool)]), 24, UIKit.TEXT)
	_pool_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pool_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	pool_row.add_child(_pool_label)
	_pool_btn = UIKit.button(Loc.t("collect"), 22, UIKit.BTN_ACCENT, 68)
	_pool_btn.custom_minimum_size = Vector2(186, 68)
	_pool_btn.disabled = int(GameState.pool) <= 0
	_pool_btn.pressed.connect(_on_collect)
	pool_row.add_child(_pool_btn)
	_content.add_child(_upgrade_row("automat", Loc.t("upgrade_automat"), Loc.t("upgrade_automat_desc")))
	_content.add_child(_upgrade_row("value", Loc.t("upgrade_value"), Loc.t("upgrade_value_desc")))
	_content.add_child(_upgrade_row("offline", Loc.t("upgrade_offline"), Loc.t("upgrade_offline_desc")))
	if sy > 0:
		call_deferred("_restore_scroll", sy)

func _restore_scroll(sy: int) -> void:
	if _scroll != null and is_instance_valid(_scroll):
		_scroll.scroll_vertical = sy

func _upgrade_row(key: String, title: String, effect: String) -> PanelContainer:
	var p := UIKit.panel(UIKit.PANEL, 20, 16)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	p.add_child(h)
	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_theme_constant_override("separation", 4)
	h.add_child(tv)
	tv.add_child(UIKit.label(Loc.t("lv_fmt", [title, GameState.upgrade_level(key)]), 26, UIKit.TEXT))
	var eff := UIKit.label(effect, 21, UIKit.MUTED)
	eff.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tv.add_child(eff)
	var price := GameState.upgrade_price(key)
	var b := UIKit.button(Loc.t("buy_fmt", [price]), 23, UIKit.BTN_ACCENT, 72)
	b.custom_minimum_size = Vector2(170, 72)
	b.disabled = GameState.splitters < price
	b.pressed.connect(func() -> void: _buy_upgrade(key))
	h.add_child(b)
	return p
