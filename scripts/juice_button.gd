class_name JuiceButton
extends Button
## Button mit sanftem Squeeze/Stretch-Wippen + federndem Druck.

var _t: float = 0.0
var _press: float = 0.0
var _press_target: float = 0.0
var _hover: float = 0.0
var _hover_target: float = 0.0
var _phase: float = 0.0

func _ready() -> void:
	_phase = randf() * TAU
	focus_mode = Control.FOCUS_NONE
	pivot_offset = size * 0.5
	resized.connect(func() -> void: pivot_offset = size * 0.5)
	button_down.connect(func() -> void: _press_target = 1.0)
	button_up.connect(func() -> void: _press_target = 0.0)
	mouse_entered.connect(func() -> void: _hover_target = 1.0)
	mouse_exited.connect(func() -> void: _hover_target = 0.0)
	disabled = disabled

func _process(delta: float) -> void:
	_t += delta
	_press = move_toward(_press, _press_target, delta * 9.0)
	_hover = move_toward(_hover, _hover_target, delta * 7.0)
	if disabled:
		scale = Vector2.ONE
		return
	# sanftes Auf- und Ab-Wippen (Squeeze & Stretch), nur ein kleines bisschen
	var wob := sin(_t * 2.6 + _phase)
	var amp := 0.022
	var sy := 1.0 + wob * amp + _hover * 0.03 - _press * 0.09
	var sx := 1.0 - wob * amp * 0.75 + _hover * 0.02 - _press * 0.09
	scale = Vector2(sx, sy)
