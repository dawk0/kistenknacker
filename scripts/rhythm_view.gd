class_name RhythmView
extends Control
## UI der Klopf-Kiste: 4 Candy-Pads, Sequenz wird vorgespielt, dann nachklopfen.

signal solved
signal wrong
signal tone(choice: int)

const PAD_COLORS := [Color("ff4f9a"), Color("29c7ff"), Color("ffd93d"), Color("9b5cff")]
const PAD_LABELS := ["A", "B", "C", "D"]
const PLAY_STEP := 0.55
const PLAY_GAP := 0.24
const AUTO_STEP := 0.16

var crate: RhythmCrate
var _pads: Array = []
var _status: Label
var _phase: String = "play"     # play | input | auto | done
var _play_i: int = 0
var _play_t: float = 0.0
var _lit: int = -1
var _auto_queue: Array = []
var _auto_t: float = 0.0
var _done: bool = false

func _init(c: RhythmCrate) -> void:
	crate = c
	custom_minimum_size = Vector2(640, 640)
	mouse_filter = Control.MOUSE_FILTER_STOP

func _ready() -> void:
	var panel := UIKit.panel(UIKit.PANEL, 32, 22)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	panel.add_child(v)
	v.add_child(UIKit.display_label(Loc.t("rhythm_title"), 34, UIKit.ACCENT, HORIZONTAL_ALIGNMENT_CENTER))
	_status = UIKit.label("", 26, UIKit.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_status)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 16)
	v.add_child(grid)
	for i in RhythmCrate.CHOICES:
		var b := UIKit.button(PAD_LABELS[i], 46, PAD_COLORS[i], 150)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.size_flags_vertical = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_on_pad.bind(i))
		grid.add_child(b)
		_pads.append(b)
	_start_playback()

func _light(choice: int, on: bool) -> void:
	if choice < 0 or choice >= _pads.size():
		return
	var b: Button = _pads[choice]
	b.modulate = Color(1.75, 1.75, 1.75) if on else Color.WHITE

func _flash_pad(choice: int) -> void:
	if choice < 0 or choice >= _pads.size():
		return
	var b: Control = _pads[choice]
	b.modulate = Color(1.9, 1.9, 1.9)
	var tw := create_tween()
	tw.tween_property(b, "modulate", Color.WHITE, 0.18)

func _process(delta: float) -> void:
	if _done:
		return
	if _phase == "play":
		_play_t -= delta
		if _play_t <= 0.0:
			if _lit >= 0:
				_light(_lit, false)
				_lit = -1
				_play_t = PLAY_GAP
			elif _play_i >= crate.seq.size():
				_phase = "input"
				_set_status(Loc.t("tap_back_fmt", [crate.progress, crate.seq.size()]), UIKit.TEXT)
			else:
				_lit = int(crate.seq[_play_i])
				_play_i += 1
				_light(_lit, true)
				tone.emit(_lit)
				_play_t = PLAY_STEP
	elif _phase == "auto":
		_auto_t -= delta
		if _auto_t <= 0.0:
			if _auto_queue.is_empty():
				return
			var choice: int = int(_auto_queue.pop_front())
			var res: Dictionary = crate.push(choice)
			tone.emit(choice)
			_flash_pad(choice)
			if bool(res["done"]):
				_finish()
				return
			_set_status(Loc.t("tap_auto_fmt", [crate.progress, crate.seq.size()]), UIKit.BLUE)
			_auto_t = AUTO_STEP

func _on_pad(i: int) -> void:
	if _done or _phase != "input":
		return
	var res: Dictionary = crate.push(i)
	tone.emit(i)
	_flash_pad(i)
	if bool(res["correct"]):
		if bool(res["done"]):
			_finish()
		else:
			_set_status(Loc.t("tap_back_fmt", [crate.progress, crate.seq.size()]), UIKit.TEXT)
	else:
		_set_status(Loc.t("wrong_reset"), UIKit.BAD)
		_start_playback()
		wrong.emit()

func _start_playback() -> void:
	_phase = "play"
	_play_i = 0
	_play_t = 0.35
	_lit = -1
	for b in _pads:
		(b as Button).modulate = Color.WHITE
	_set_status(Loc.t("watch_seq"), UIKit.MUTED)

func _finish() -> void:
	if _done:
		return
	_done = true
	_phase = "done"
	_light(_lit, false)
	_set_status(Loc.t("crate_cracked_small"), UIKit.GOOD)
	solved.emit()

func auto_complete() -> void:
	## Trick-Item: die Kiste klopft den Rest der Sequenz selbst.
	if _done:
		return
	_light(_lit, false)
	_lit = -1
	_phase = "auto"
	_auto_queue = []
	for k in range(crate.progress, crate.seq.size()):
		_auto_queue.append(crate.seq[k])
	_auto_t = 0.05
	_set_status(Loc.t("trick_self"), UIKit.BLUE)

func _set_status(text: String, color: Color) -> void:
	if _status != null and is_instance_valid(_status):
		_status.text = text
		_status.add_theme_color_override("font_color", color)
