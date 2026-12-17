class_name StopView
extends Control
## UI der Zeiger-Kiste: pendelnder Zeiger über Candy-Leiste + STOPP-Button.

signal solved
signal missed
signal hit(hits: int, rounds: int)

var crate: StopCrate
var _slow_time: float = 0.0
var _bar: Control
var _status: Label
var _btn: Button

func _init(c: StopCrate) -> void:
	crate = c
	custom_minimum_size = Vector2(640, 560)
	mouse_filter = Control.MOUSE_FILTER_STOP

func _ready() -> void:
	var panel := UIKit.panel(UIKit.PANEL, 32, 22)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	panel.add_child(v)
	v.add_child(UIKit.display_label(Loc.t("stop_title"), 34, UIKit.ACCENT, HORIZONTAL_ALIGNMENT_CENTER))
	_status = UIKit.label("", 26, UIKit.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_status)
	_bar = Control.new()
	_bar.custom_minimum_size = Vector2(0, 200)
	_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bar.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.draw.connect(_draw_bar)
	v.add_child(_bar)
	_btn = UIKit.button(Loc.t("stop_btn"), 44, UIKit.BTN_ACCENT, 112)
	_btn.pressed.connect(_on_stop)
	v.add_child(_btn)
	_update_status()

func _process(delta: float) -> void:
	if _slow_time > 0.0:
		_slow_time = maxf(0.0, _slow_time - delta)
	var scale_f := 0.35 if _slow_time > 0.0 else 1.0
	crate.advance(delta, scale_f)
	if _bar != null and is_instance_valid(_bar):
		_bar.queue_redraw()

func _draw_bar() -> void:
	var w := _bar.size.x
	var h := _bar.size.y
	if w <= 10.0:
		return
	var track_h := 64.0
	var y0 := (h - track_h) * 0.5
	var rr := track_h * 0.5
	# Schiene
	_bar.draw_style_box(UIKit.stylebox(Color("f1e6fb"), int(rr), 0), Rect2(0, y0, w, track_h))
	# Hits oben als Bonbons
	for i in crate.rounds:
		var cx := w * 0.5 + (float(i) - float(crate.rounds - 1) * 0.5) * 48.0
		_bar.draw_circle(Vector2(cx, 26), 14.0, UIKit.ACCENT if i < crate.hits else Color("e3d8ee"))
	# Zielzone mit Glow-Rahmen
	var zc := crate.zone_center()
	var zx := (zc - crate.zone_half) * w
	var zw := crate.zone_half * 2.0 * w
	var zr := Rect2(zx + 3.0, y0 + 4.0, maxf(10.0, zw - 6.0), track_h - 8.0)
	_bar.draw_style_box(UIKit.stylebox(Color("ffb300"), int(track_h * 0.42), 0), zr)
	_bar.draw_style_box(UIKit.stylebox(Color("fff1b8"), int(track_h * 0.42), 0), zr.grow(-9.0))
	# Zeiger
	var px := clampf(crate.pointer, 0.0, 1.0) * w
	var pr := Rect2(px - 9.0, y0 - 16.0, 18.0, track_h + 32.0)
	var pcol := Color("ff4f9a") if _slow_time <= 0.0 else Color("4fd9ff")
	_bar.draw_style_box(UIKit.candy_box(pcol, 10, 0, true, 0, 0), pr)
	_bar.draw_rect(Rect2(px - 2.0, y0 - 8.0, 4.0, track_h + 16.0), Color(1, 1, 1, 0.85))

func _on_stop() -> void:
	if not crate.running:
		return
	var res: Dictionary = crate.stop()
	if bool(res["hit"]):
		hit.emit(int(res["hits"]), int(res["rounds"]))
		_update_status()
		if bool(res["done"]):
			_btn.disabled = true
			_set_status(Loc.t("crate_cracked_small"), UIKit.GOOD)
			solved.emit()
	else:
		missed.emit()
		_update_status()

func slow_time(seconds: float) -> void:
	_slow_time = maxf(_slow_time, seconds)
	_set_status(Loc.t("slowmo"), UIKit.BLUE)

func _update_status() -> void:
	if crate.running:
		_set_status(Loc.t("stop_status_fmt", [crate.hits, crate.rounds]), UIKit.TEXT)

func _set_status(text: String, color: Color) -> void:
	if _status != null and is_instance_valid(_status):
		_status.text = text
		_status.add_theme_color_override("font_color", color)
