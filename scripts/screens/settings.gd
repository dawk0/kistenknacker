extends Control
signal nav(where: String, arg)
signal toast_requested(text: String)

var _test_btn: Button
var _status: Label
var _reset_btn: Button
var _confirm_reset: bool = false
var _reset_timer: Timer
var _coach: LLMCoach

func _line_edit(text: String, placeholder: String) -> LineEdit:
	var le := LineEdit.new()
	le.text = text
	le.placeholder_text = placeholder
	le.add_theme_font_size_override("font_size", 24)
	le.custom_minimum_size = Vector2(0, 64)
	le.add_theme_color_override("font_color", UIKit.TEXT)
	le.add_theme_color_override("font_placeholder_color", UIKit.MUTED)
	le.add_theme_color_override("caret_color", UIKit.ACCENT)
	le.add_theme_color_override("font_selected_color", Color.WHITE)
	le.add_theme_stylebox_override("normal", UIKit.stylebox(Color("f2e9fc"), 16, 12))
	le.add_theme_stylebox_override("focus", UIKit.candy_box(Color("fdf6ff"), 16, 12, false, 0, 0))
	return le

func _ready() -> void:
	_coach = LLMCoach.new()
	add_child(_coach)
	_reset_timer = Timer.new()
	_reset_timer.one_shot = true
	_reset_timer.wait_time = 3.0
	add_child(_reset_timer)
	_reset_timer.timeout.connect(func() -> void:
		_confirm_reset = false
		if _reset_btn != null and is_instance_valid(_reset_btn):
			_reset_btn.text = Loc.t("reset"))
	var v := UIKit.margins(self, 28)
	v.add_theme_constant_override("separation", 14)
	var top := HBoxContainer.new()
	v.add_child(top)
	var back := UIKit.button(Loc.t("menu_back"), 26, UIKit.BTN, 72)
	back.custom_minimum_size = Vector2(150, 72)
	back.pressed.connect(func() -> void: nav.emit("menu", null))
	top.add_child(back)
	var title := UIKit.display_label(Loc.t("settings"), 32, UIKit.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top.add_child(title)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	var c := VBoxContainer.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.add_theme_constant_override("separation", 12)
	scroll.add_child(c)
	# --- Sprache ---
	var lp := UIKit.panel(UIKit.PANEL, 22, 18)
	c.add_child(lp)
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 8)
	lp.add_child(lv)
	lv.add_child(UIKit.label(Loc.t("language"), 30, UIKit.ACCENT))
	var lrow := HBoxContainer.new()
	lrow.add_theme_constant_override("separation", 10)
	lv.add_child(lrow)
	for code in Loc.LANGS:
		var lb := UIKit.button(Loc.t("lang_" + code), 26, UIKit.BTN_ACCENT if Loc.lang == code else UIKit.BTN, 68)
		lb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lb.pressed.connect(func() -> void:
			if Loc.lang != code:
				GameState.set_language(code)
				nav.emit("settings", null))
		lrow.add_child(lb)
	# --- Audio-Panel ---
	var ap := UIKit.panel(UIKit.PANEL, 22, 18)
	c.add_child(ap)
	var apv := VBoxContainer.new()
	apv.add_theme_constant_override("separation", 8)
	ap.add_child(apv)
	apv.add_child(UIKit.label(Loc.t("audio"), 30, UIKit.ACCENT))
	var music_toggle := CheckButton.new()
	music_toggle.text = Loc.t("music")
	music_toggle.button_pressed = bool(GameState.settings.get("music", true))
	music_toggle.add_theme_font_size_override("font_size", 28)
	_style_check(music_toggle)
	music_toggle.toggled.connect(func(on: bool) -> void:
		GameState.settings["music"] = on
		GameState.save_now()
		GameState.update_music())
	apv.add_child(music_toggle)
	var sfx_toggle := CheckButton.new()
	sfx_toggle.text = Loc.t("sfx")
	sfx_toggle.button_pressed = bool(GameState.settings.get("sfx", true))
	sfx_toggle.add_theme_font_size_override("font_size", 28)
	_style_check(sfx_toggle)
	sfx_toggle.toggled.connect(func(on: bool) -> void:
		GameState.settings["sfx"] = on
		GameState.save_now())
	apv.add_child(sfx_toggle)
	# --- Barrierefreiheit ---
	var accp := UIKit.panel(UIKit.PANEL, 22, 18)
	c.add_child(accp)
	var accv := VBoxContainer.new()
	accv.add_theme_constant_override("separation", 8)
	accp.add_child(accv)
	accv.add_child(UIKit.label(Loc.t("accessibility"), 30, UIKit.ACCENT))
	var motion_toggle := CheckButton.new()
	motion_toggle.text = Loc.t("reduce_motion")
	motion_toggle.button_pressed = bool(GameState.settings.get("reduce_motion", false))
	motion_toggle.add_theme_font_size_override("font_size", 26)
	_style_check(motion_toggle)
	motion_toggle.toggled.connect(func(on: bool) -> void:
		GameState.settings["reduce_motion"] = on
		GameState.save_now())
	accv.add_child(motion_toggle)
	var vib_toggle := CheckButton.new()
	vib_toggle.text = Loc.t("vibration")
	vib_toggle.button_pressed = bool(GameState.settings.get("vibration", true))
	vib_toggle.add_theme_font_size_override("font_size", 26)
	_style_check(vib_toggle)
	vib_toggle.toggled.connect(func(on: bool) -> void:
		GameState.settings["vibration"] = on
		GameState.save_now())
	accv.add_child(vib_toggle)
	var glitch_toggle := CheckButton.new()
	glitch_toggle.text = Loc.t("glitches_toggle")
	glitch_toggle.button_pressed = bool(GameState.settings.get("glitches", true))
	glitch_toggle.add_theme_font_size_override("font_size", 26)
	_style_check(glitch_toggle)
	glitch_toggle.toggled.connect(func(on: bool) -> void:
		GameState.settings["glitches"] = on
		GameState.save_now())
	accv.add_child(glitch_toggle)
	# --- KI-Panel ---
	var p := UIKit.panel(UIKit.PANEL, 22, 18)
	c.add_child(p)
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 10)
	p.add_child(pv)
	pv.add_child(UIKit.label(Loc.t("ai_panel"), 30, UIKit.ACCENT))
	var info := UIKit.label(Loc.t("ai_info"), 22, UIKit.MUTED)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pv.add_child(info)
	var toggle := CheckButton.new()
	toggle.text = Loc.t("ai_toggle")
	toggle.button_pressed = bool(GameState.settings.get("llm", false))
	toggle.add_theme_font_size_override("font_size", 28)
	_style_check(toggle)
	toggle.toggled.connect(func(on: bool) -> void:
		GameState.settings["llm"] = on
		GameState.save_now()
		if _test_btn != null and is_instance_valid(_test_btn):
			_test_btn.disabled = not on)
	pv.add_child(toggle)
	pv.add_child(UIKit.label(Loc.t("endpoint_url"), 24, UIKit.MUTED))
	var url := _line_edit(str(GameState.settings.get("llm_url", "")), "http://127.0.0.1:11434/v1/chat/completions")
	url.text_changed.connect(func(t: String) -> void:
		GameState.settings["llm_url"] = t.strip_edges()
		GameState.save_now())
	pv.add_child(url)
	pv.add_child(UIKit.label(Loc.t("model"), 24, UIKit.MUTED))
	var model := _line_edit(str(GameState.settings.get("llm_model", "llama3.2:3b")), "llama3.2:3b")
	model.text_changed.connect(func(t: String) -> void:
		GameState.settings["llm_model"] = t.strip_edges()
		GameState.save_now())
	pv.add_child(model)
	pv.add_child(UIKit.label(Loc.t("api_key"), 24, UIKit.MUTED))
	var key := _line_edit(str(GameState.settings.get("llm_key", "")), Loc.t("api_key_ph"))
	key.secret = true
	key.text_changed.connect(func(t: String) -> void:
		GameState.settings["llm_key"] = t.strip_edges()
		GameState.save_now())
	pv.add_child(key)
	_test_btn = UIKit.button(Loc.t("test_conn"), 26, UIKit.BTN, 76)
	_test_btn.disabled = not bool(GameState.settings.get("llm", false))
	_test_btn.pressed.connect(_on_test)
	pv.add_child(_test_btn)
	_status = UIKit.label("", 24, UIKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pv.add_child(_status)
	# --- Reset ---
	var rp := UIKit.panel(UIKit.PANEL, 22, 18)
	c.add_child(rp)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 8)
	rp.add_child(rv)
	rv.add_child(UIKit.label(Loc.t("progress"), 30, UIKit.ACCENT))
	_reset_btn = UIKit.button(Loc.t("reset"), 26, Color("e83e5c"), 76)
	_reset_btn.pressed.connect(_on_reset)
	rv.add_child(_reset_btn)

func _style_check(cb: CheckButton) -> void:
	for cname in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		cb.add_theme_color_override(cname, UIKit.TEXT)
	cb.add_theme_color_override("font_outline_color", Color(1, 1, 1, 0.9))
	cb.add_theme_icon_override("checked", UIKit.toggle_icon(true))
	cb.add_theme_icon_override("unchecked", UIKit.toggle_icon(false))
	cb.add_theme_icon_override("checked_disabled", UIKit.toggle_icon(true))
	cb.add_theme_icon_override("unchecked_disabled", UIKit.toggle_icon(false))
	cb.add_theme_stylebox_override("focus", StyleBoxEmpty.new())

func _on_test() -> void:
	_status.text = Loc.t("testing")
	_status.add_theme_color_override("font_color", UIKit.MUTED)
	_test_btn.disabled = true
	_coach.ask([{"role": "user", "content": "Reply with exactly: OK"}], func(text: String) -> void:
		if not is_instance_valid(self):
			return
		_test_btn.disabled = not bool(GameState.settings.get("llm", false))
		if text == "":
			_status.text = Loc.t("test_fail")
			_status.add_theme_color_override("font_color", UIKit.BAD)
		else:
			_status.text = Loc.t("test_ok_fmt", [text])
			_status.add_theme_color_override("font_color", UIKit.GOOD))

func _on_reset() -> void:
	if not _confirm_reset:
		_confirm_reset = true
		_reset_btn.text = Loc.t("reset_confirm")
		_reset_timer.start()
		return
	_reset_timer.stop()
	_confirm_reset = false
	GameState.reset_all()
	toast_requested.emit(Loc.t("reset_done"))
	nav.emit("menu", null)
