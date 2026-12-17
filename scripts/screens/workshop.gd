extends Control
signal nav(where: String, arg)
signal toast_requested(text: String)

var _content: VBoxContainer
var _pool_label: Label
var _pool_btn: Button

func _ready() -> void:
	var v := UIKit.margins(self, 28)
	v.add_theme_constant_override("separation", 14)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	v.add_child(top)
	var back := UIKit.button(Loc.t("menu_back"), 26, UIKit.BTN, 72)
	back.custom_minimum_size = Vector2(150, 72)
	back.pressed.connect(func() -> void: nav.emit("menu", null))
	top.add_child(back)
	var bal := UIKit.label(Loc.t("splitters_short", [GameState.splitters]), 28, UIKit.GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	bal.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bal.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top.add_child(bal)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	_content = VBoxContainer.new()
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_theme_constant_override("separation", 14)
	scroll.add_child(_content)
	_rebuild()
	GameState.splitters_changed.connect(func(_t: int) -> void: _rebuild())

func _process(_delta: float) -> void:
	if _pool_label != null and is_instance_valid(_pool_label):
		_pool_label.text = Loc.t("cash_fmt", [int(GameState.pool)])
	if _pool_btn != null and is_instance_valid(_pool_btn):
		_pool_btn.disabled = int(GameState.pool) <= 0

func _rebuild() -> void:
	if _content == null or not is_instance_valid(_content):
		return
	for c in _content.get_children():
		c.queue_free()
	_content.add_child(UIKit.display_label(Loc.t("workshop"), 44, UIKit.TEXT, HORIZONTAL_ALIGNMENT_CENTER))
	# --- Knack-Automat ---
	var auto_panel := UIKit.panel(UIKit.PANEL, 22, 18)
	_content.add_child(auto_panel)
	var av := VBoxContainer.new()
	av.add_theme_constant_override("separation", 8)
	auto_panel.add_child(av)
	av.add_child(UIKit.display_label(Loc.t("auto_title"), 28, UIKit.ACCENT, HORIZONTAL_ALIGNMENT_LEFT))
	var stats := UIKit.label(Loc.t("auto_stats_fmt", [GameState.automat_crate_rate(), GameState.crate_value(), GameState.offline_cap_hours()]), 23, UIKit.MUTED)
	stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	av.add_child(stats)
	var pool_row := HBoxContainer.new()
	pool_row.add_theme_constant_override("separation", 10)
	av.add_child(pool_row)
	_pool_label = UIKit.label(Loc.t("cash_fmt", [int(GameState.pool)]), 26, UIKit.TEXT)
	_pool_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pool_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	pool_row.add_child(_pool_label)
	_pool_btn = UIKit.button(Loc.t("collect"), 24, UIKit.BTN_ACCENT, 72)
	_pool_btn.custom_minimum_size = Vector2(220, 72)
	_pool_btn.pressed.connect(_on_collect)
	pool_row.add_child(_pool_btn)
	# --- Ausbau ---
	_content.add_child(UIKit.display_label(Loc.t("upgrade_title"), 28, UIKit.ACCENT, HORIZONTAL_ALIGNMENT_LEFT))
	_content.add_child(_upgrade_row("automat", Loc.t("upgrade_automat"), Loc.t("upgrade_automat_desc")))
	_content.add_child(_upgrade_row("value", Loc.t("upgrade_value"), Loc.t("upgrade_value_desc")))
	_content.add_child(_upgrade_row("offline", Loc.t("upgrade_offline"), Loc.t("upgrade_offline_desc")))
	# --- Werkzeug ---
	_content.add_child(UIKit.display_label(Loc.t("tools_title"), 28, UIKit.ACCENT, HORIZONTAL_ALIGNMENT_LEFT))
	for item in ["sonar", "frost", "trick"]:
		_content.add_child(_item_row(item))

func _on_collect() -> void:
	var gain := GameState.collect_pool()
	if gain > 0:
		toast_requested.emit(Loc.t("splitters_gain", [gain]))
	_rebuild()

func _upgrade_row(key: String, title: String, effect: String) -> PanelContainer:
	var p := UIKit.panel(UIKit.PANEL, 20, 16)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	p.add_child(h)
	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_theme_constant_override("separation", 4)
	h.add_child(tv)
	tv.add_child(UIKit.label(Loc.t("lv_fmt", [title, int(GameState.idle.get(key, 0))]), 27, UIKit.TEXT))
	tv.add_child(UIKit.label(effect, 22, UIKit.MUTED))
	var price := GameState.upgrade_price(key)
	var b := UIKit.button(Loc.t("buy_fmt", [price]), 24, UIKit.BTN_ACCENT, 76)
	b.custom_minimum_size = Vector2(170, 76)
	b.disabled = GameState.splitters < price
	b.pressed.connect(func() -> void:
		if GameState.buy_upgrade(key):
			_rebuild())
	h.add_child(b)
	return p

func _item_row(item: String) -> PanelContainer:
	var p := UIKit.panel(UIKit.PANEL, 20, 16)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	p.add_child(h)
	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_theme_constant_override("separation", 4)
	h.add_child(tv)
	tv.add_child(UIKit.label(Loc.t("own_fmt", [Loc.t("item_" + item), int(GameState.items.get(item, 0))]), 27, UIKit.TEXT))
	var desc := UIKit.label(GameState.item_info(item), 21, UIKit.MUTED)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tv.add_child(desc)
	var price := GameState.item_price(item)
	var b := UIKit.button(Loc.t("buy_fmt", [price]), 24, UIKit.BTN_ACCENT, 76)
	b.custom_minimum_size = Vector2(170, 76)
	b.disabled = GameState.splitters < price
	b.pressed.connect(func() -> void:
		if GameState.buy_item(item):
			_rebuild())
	h.add_child(b)
	return p
