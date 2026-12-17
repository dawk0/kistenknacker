class_name UIKit
extends RefCounted
## Candy-UI-Bausteine: helle glänzende Karten, Bonbon-Pill-Buttons, Sticker-Text.

const BG := Color("ff7eb3")
const PANEL := Color("fff8fe")
const PANEL_LIGHT := Color("ffffff")
const BTN := Color("9b5cff")
const BTN_ACCENT := Color("ff4f9a")
const ACCENT := Color("ff3d9a")
const GOLD := Color("ff9f1c")
const GOOD := Color("12a150")
const BAD := Color("f0285a")
const TEXT := Color("3a1459")
const MUTED := Color("684684")
const BLUE := Color("0aa5d8")
const INK := Color("2a0d42")

static var _f_body: Font
static var _f_display: Font
static var _f_symbols: Font

static func _symbols() -> Font:
	if _f_symbols == null:
		var p := "res://assets/fonts/DejaVuSans.ttf"
		if ResourceLoader.exists(p):
			_f_symbols = load(p)
	return _f_symbols

static func _attach_fallbacks(base: Font) -> Font:
	var sym := _symbols()
	if sym != null and base != null:
		base.fallbacks = [sym]
	return base

static func font_body() -> Font:
	if _f_body == null:
		var p := "res://assets/fonts/VarelaRound-Regular.ttf"
		_f_body = _attach_fallbacks(load(p) if ResourceLoader.exists(p) else ThemeDB.fallback_font)
	return _f_body

static func font_display() -> Font:
	if _f_display == null:
		var p := "res://assets/fonts/TitanOne-Regular.ttf"
		_f_display = _attach_fallbacks(load(p) if ResourceLoader.exists(p) else font_body())
	return _f_display

static func stylebox(color: Color, radius: int = 18, margin: int = 16) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(margin)
	return sb

static func candy_box(color: Color, radius: int = 28, margin: int = 20, border: bool = true, shadow: int = 8, shadow_y: int = 5) -> StyleBoxFlat:
	var sb := stylebox(color, radius, margin)
	if border:
		sb.border_width_left = 3
		sb.border_width_top = 3
		sb.border_width_right = 3
		sb.border_width_bottom = 3
		sb.border_color = Color(1, 1, 1, 0.9)
	if shadow > 0:
		sb.shadow_color = Color(0.36, 0.12, 0.52, 0.30)
		sb.shadow_size = shadow
		sb.shadow_offset = Vector2(0, shadow_y)
	return sb

static func panel(color: Color = PANEL, radius: int = 28, margin: int = 20) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", candy_box(color, radius, margin))
	return p

static func label(text: String, size: int = 30, color: Color = TEXT, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = align
	return l

static func display_label(text: String, size: int = 44, color: Color = TEXT, align: int = HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var l := label(text, size, color, align)
	l.add_theme_font_override("font", font_display())
	return l

static func button(text: String, size: int = 32, color: Color = BTN, min_h: int = 84) -> Button:
	var b := JuiceButton.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, min_h)
	b.add_theme_font_override("font", font_display())
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_color_override("font_color", Color.WHITE)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", Color.WHITE)
	b.add_theme_color_override("font_focus_color", Color.WHITE)
	b.add_theme_color_override("font_disabled_color", Color("9d89b0"))
	b.add_theme_color_override("font_outline_color", color.darkened(0.58))
	b.add_theme_constant_override("outline_size", 6)
	# Pill-Optik mit 3D-Lippe (farbiger Schatten unten)
	b.add_theme_stylebox_override("normal", candy_box(color, int(min_h * 0.5), 10, true, 3, 6))
	b.add_theme_stylebox_override("hover", candy_box(color.lightened(0.16), int(min_h * 0.5), 10, true, 3, 8))
	b.add_theme_stylebox_override("pressed", candy_box(color.darkened(0.08), int(min_h * 0.5), 10, true, 2, 2))
	var off := Color("e3d8ee")
	b.add_theme_stylebox_override("disabled", candy_box(off, int(min_h * 0.5), 10, true, 0, 0))
	b.add_theme_color_override("font_disabled_color", Color("a692bb"))
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(func() -> void: GameState.play_sfx("click", randf_range(0.95, 1.12), -9.0))
	return b

static func toggle_icon(on: bool) -> ImageTexture:
	## Zeichnet einen Candy-Kippschalter (64x36) als Textur.
	var w := 64
	var h := 36
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var track := Color("ff4f9a") if on else Color("d9cbe8")
	var knob := Color("ffffff")
	var r := h * 0.5
	var kx := 46.0 if on else 18.0
	for y in h:
		for x in w:
			var px := float(x) + 0.5
			var py := float(y) + 0.5
			# Pill-Track
			var cx := clampf(px, r, w - r)
			var d_track := Vector2(px - cx, py - h * 0.5).length()
			var a_track := clampf(r - d_track, 0.0, 1.0)
			# Knopf
			var d_knob := Vector2(px - kx, py - h * 0.5).length()
			var a_knob := clampf(r - 4.0 - d_knob, 0.0, 1.0)
			var col := track.lerp(knob, a_knob)
			var alpha := maxf(a_track, a_knob)
			if alpha > 0.0:
				img.set_pixel(x, y, Color(col.r, col.g, col.b, alpha))
	return ImageTexture.create_from_image(img)

static func full_rect(c: Control) -> void:
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

static func margins(root: Control, m: int = 32) -> VBoxContainer:
	## Vollflächiger Margin-Container mit VBox darin; gibt die VBox zurück.
	var mc := MarginContainer.new()
	full_rect(mc)
	mc.add_theme_constant_override("margin_left", m)
	mc.add_theme_constant_override("margin_right", m)
	mc.add_theme_constant_override("margin_top", m)
	mc.add_theme_constant_override("margin_bottom", m)
	root.add_child(mc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 16)
	mc.add_child(v)
	return v
