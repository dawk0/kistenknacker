extends Control
signal nav(where: String, arg)

var _bal: Label

func _ready() -> void:
	# 3D-Hintergrund: viele rotierende Kisten
	var bg := MenuCrateField.new()
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var v := UIKit.margins(self, 44)
	v.add_theme_constant_override("separation", 18)
	var top_spacer := Control.new()
	top_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(top_spacer)
	# Offizielles Maskottchen-Logo (transparent, ohne Shader)
	var logo := TextureRect.new()
	logo.texture = load("res://assets/logo_mascot.png")
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.custom_minimum_size = Vector2(0, 392)
	logo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(logo)
	var tag := UIKit.label(Loc.t("tagline"), 23, UIKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	tag.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(tag)
	# Sammlung: 25 Kisten-Modelle, gefuellte Punkte = schon geknackt
	var coll := VBoxContainer.new()
	coll.add_theme_constant_override("separation", 2)
	v.add_child(coll)
	var coll_done := GameState.collection_count() >= CrateLibrary.count()
	var coll_text := Loc.t("collection_complete") if coll_done else Loc.t("collection_fmt", [GameState.collection_count()])
	coll.add_child(UIKit.label(coll_text, 21, UIKit.GOLD if coll_done else UIKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	var dots := ""
	for i in CrateLibrary.count():
		dots += ("●" if GameState.collected.has(i) else "○")
	coll.add_child(UIKit.label(dots, 20, UIKit.ACCENT, HORIZONTAL_ALIGNMENT_CENTER))
	var mid_spacer := Control.new()
	mid_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(mid_spacer)
	var bal_panel := UIKit.panel(UIKit.PANEL, 20, 14)
	_bal = UIKit.label("", 30, UIKit.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	bal_panel.add_child(_bal)
	v.add_child(bal_panel)
	_update_bal()
	GameState.splitters_changed.connect(func(_t: int) -> void: _update_bal())
	var play_text := Loc.t("play") if GameState.max_unlocked <= 1 else Loc.t("play_continue", [GameState.max_unlocked])
	var play := UIKit.button(play_text, 36, UIKit.BTN_ACCENT, 100)
	play.pressed.connect(func() -> void: nav.emit("game", GameState.max_unlocked))
	v.add_child(play)
	var tier := GameState.madness_tier()
	if tier > 0:
		v.add_child(UIKit.display_label(Loc.t("madness_tier", [tier]), 28, Color("ff2e8a"), HORIZONTAL_ALIGNMENT_CENTER))
	var st := UIKit.button(Loc.t("settings"), 30)
	st.pressed.connect(func() -> void: nav.emit("settings", null))
	v.add_child(st)
	var bottom := Control.new()
	bottom.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(bottom)
	v.add_child(UIKit.label("v0.3 · Godot 4.8 · Blender 5.3", 20, UIKit.MUTED, HORIZONTAL_ALIGNMENT_CENTER))

func _update_bal() -> void:
	_bal.text = Loc.t("splitters", [GameState.splitters])
