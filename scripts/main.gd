extends Control
## Root: Theme, Hintergrund, Toast und Navigation zwischen den Screens.

const MenuScreen := preload("res://scripts/screens/menu.gd")
const GameScreen := preload("res://scripts/screens/game.gd")
const WorkshopScreen := preload("res://scripts/screens/workshop.gd")
const SettingsScreen := preload("res://scripts/screens/settings.gd")

var _current: Control
var _toast_holder: CenterContainer
var _toast_label: Label
var _toast_timer: Timer

func _ready() -> void:
	var theme := Theme.new()
	theme.default_font_size = 30
	theme.default_font = UIKit.font_body()
	# Sticker-Text: dunkle Schrift mit weißer Kontur (lesbar auf Gradient & Karten)
	theme.set_color("font_outline_color", "Label", Color(1, 1, 1, 0.96))
	theme.set_constant("outline_size", "Label", 8)
	set_theme(theme)
	# Candy-Gradient als Hintergrund
	var grad := Gradient.new()
	grad.set_color(0, Color("ff7eb3"))
	grad.set_color(1, Color("4fd9ff"))
	grad.add_point(0.5, Color("a56bff"))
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
	_add_bg_candies()
	_toast_holder = CenterContainer.new()
	_toast_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_holder.visible = false
	add_child(_toast_holder)
	_toast_holder.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_toast_holder.offset_bottom = 110
	_toast_holder.offset_top = 10
	var tp := UIKit.panel(UIKit.PANEL, 20, 14)
	tp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_label = UIKit.label("", 26, UIKit.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	tp.add_child(_toast_label)
	_toast_holder.add_child(tp)
	_toast_timer = Timer.new()
	_toast_timer.one_shot = true
	_toast_timer.wait_time = 3.5
	_toast_timer.timeout.connect(func() -> void: _toast_holder.visible = false)
	add_child(_toast_timer)
	go("menu", null)
	if GameState.pending_offline > 0:
		toast(Loc.t("offline_toast", [GameState.pending_offline]))
		GameState.pending_offline = 0

func _add_bg_candies() -> void:
	## Schwebende Candy-Sparkles hinter den Screens.
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in 16:
		for x in 16:
			var d := Vector2(x - 7.5, y - 7.5).length() / 8.0
			var a := clampf(1.0 - d, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a * a))
	var tex := ImageTexture.create_from_image(img)
	var p := CPUParticles2D.new()
	p.texture = tex
	p.amount = 30 + GameState.madness_tier() * 10
	p.lifetime = 9.0
	p.preprocess = 9.0
	p.local_coords = false
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(420, 760)
	p.position = Vector2(360, 640)
	p.direction = Vector2(0, -1)
	p.spread = 180.0
	p.gravity = Vector2(0, -14)
	p.initial_velocity_min = 8.0
	p.initial_velocity_max = 32.0
	p.scale_amount_min = 5.0
	p.scale_amount_max = 16.0
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 0.6))
	ramp.set_color(1, Color(1, 1, 1, 0.25))
	ramp.add_point(0.33, Color(1.0, 0.86, 0.95, 0.55))
	ramp.add_point(0.66, Color(0.8, 0.96, 1.0, 0.55))
	p.color_initial_ramp = ramp
	add_child(p)

func toast(text: String) -> void:
	_toast_label.text = text
	_toast_holder.visible = true
	_toast_timer.start()

func go(where: String, arg) -> void:
	if _current != null:
		_current.queue_free()
		_current = null
	var scr: Control
	match where:
		"game":
			scr = GameScreen.new(int(arg if arg != null else GameState.max_unlocked))
		"workshop":
			scr = WorkshopScreen.new()
		"settings":
			scr = SettingsScreen.new()
		_:
			scr = MenuScreen.new()
	add_child(scr)
	scr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if scr.has_signal("nav"):
		scr.nav.connect(_on_nav)
	if scr.has_signal("toast_requested"):
		scr.toast_requested.connect(toast)
	_current = scr

func _on_nav(where: String, arg) -> void:
	go.call_deferred(where, arg)
