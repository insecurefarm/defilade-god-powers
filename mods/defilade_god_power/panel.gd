extends CanvasLayer

# Local to this mod. No changes to Defilade's HUD, cursor settings or input map.
const GOLD := Color("ffc56a")
const MUTED := Color("a8b9c7")
const WIDTH := 246
const PAD := 10

var panel := PanelContainer.new()
var selected := ""
var _powers: Dictionary
var _buttons := {}
var _hint := Label.new()
var _line := ColorRect.new()
var _aim := Control.new()
var _dragging := false
var _grab := Vector2.ZERO
var _hold_to_fire := false


func setup(powers: Dictionary, hold_to_fire: bool) -> void:
	_powers = powers
	_hold_to_fire = hold_to_fire
	layer = 125
	panel.name = "PowerPanel"
	panel.hide()
	panel.custom_minimum_size.x = WIDTH
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var base := _style(Color("101820fa"), Color("44505b"), 9)
	base.shadow_size = 6
	base.shadow_color = Color(0, 0, 0, 0.32)
	panel.add_theme_stylebox_override("panel", base)
	add_child(panel)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	panel.add_child(column)
	_header(column)
	for key in powers:
		_power_button(column, key, powers[key])
	_line.custom_minimum_size.y = 2
	column.add_child(_line)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.add_theme_font_size_override("font_size", 12)
	_hint.custom_minimum_size.y = 20
	_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	column.add_child(_hint)

	_aim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_aim.draw.connect(_draw_reticle)
	add_child(_aim)
	panel.position = Vector2(18, 82)
	get_viewport().size_changed.connect(_clamp_position)
	close_panel()


func _style(bg: Color, outline: Color, margin: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = outline
	style.set_border_width_all(1)
	style.set_corner_radius_all(5)
	style.set_content_margin_all(margin)
	return style


func _header(column: VBoxContainer) -> void:
	var header := HBoxContainer.new()
	header.name = "TitleBar"
	header.mouse_filter = Control.MOUSE_FILTER_STOP
	header.mouse_default_cursor_shape = Control.CURSOR_MOVE
	header.gui_input.connect(_move_panel)
	column.add_child(header)
	var grip := Control.new()
	grip.custom_minimum_size = Vector2(18, 28)
	grip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grip.draw.connect(func():
		for i in 2:
			for j in 3:
				grip.draw_circle(Vector2(4 + 5 * i, grip.size.y / 2 - 5 + j * 5), 1.25, MUTED)
	)
	header.add_child(grip)
	var title := Label.new()
	title.text = "GOD POWERS"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 15)
	title.add_theme_color_override("font_color", GOLD)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_child(title)
	var close := Button.new()
	close.name = "Close"
	close.text = "×"
	close.tooltip_text = "Close God Powers (F7)"
	close.focus_mode = Control.FOCUS_NONE
	close.custom_minimum_size = Vector2(30, 28)
	close.add_theme_font_size_override("font_size", 20)
	close.add_theme_stylebox_override("normal", _style(Color("202c36"), Color("344350"), 0))
	close.add_theme_stylebox_override("hover", _style(Color("71372b"), Color("ff9178"), 0))
	close.add_theme_stylebox_override("pressed", _style(Color("4c251f"), Color("ff9178"), 0))
	close.pressed.connect(close_panel)
	header.add_child(close)


func _power_button(column: VBoxContainer, key: String, spec: Dictionary) -> void:
	var accent := Color(spec.color)
	var button := Button.new()
	button.name = key
	button.text = spec.title
	button.tooltip_text = spec.tip
	button.toggle_mode = true
	button.focus_mode = Control.FOCUS_NONE
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.custom_minimum_size.y = 36
	button.add_theme_font_size_override("font_size", 14)
	button.add_theme_color_override("font_color", Color("e5edf3"))
	button.add_theme_color_override("font_pressed_color", accent)
	var normal := _style(Color("1b2833"), Color("2d3d4b"), 0)
	normal.content_margin_left = 36
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color("283946")
	hover.border_color = accent.darkened(0.3)
	var active := normal.duplicate() as StyleBoxFlat
	active.bg_color = Color("14202a").lerp(accent, 0.16)
	active.border_color = accent
	active.border_width_left = 3
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", active)
	button.add_theme_stylebox_override("hover_pressed", active)
	button.draw.connect(_draw_icon.bind(button, key, accent))
	var range_label := Label.new()
	range_label.text = spec.label if spec.has("label") else "%d m" % int(spec.radius)
	range_label.add_theme_font_size_override("font_size", 12)
	range_label.add_theme_color_override("font_color", accent)
	range_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	range_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	range_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(range_label)
	range_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	range_label.offset_right = -10
	button.pressed.connect(func(): select_power("" if selected == key else key))
	column.add_child(button)
	_buttons[key] = button


func _draw_icon(button: Button, key: String, ink: Color) -> void:
	var c := Vector2(18, button.size.y / 2)
	match key:
		"Precision":
			button.draw_arc(c, 6.5, 0, TAU, 24, ink, 1.5, true)
			button.draw_circle(c, 1.6, ink)
			for i in 4:
				var d := Vector2.RIGHT.rotated(i * PI / 2)
				button.draw_line(c + d * 4, c + d * 10, ink, 1.5, true)
		"Huge":
			var star := PackedVector2Array()
			for i in 16:
				star.append(c + Vector2.UP.rotated(i * PI / 8) * (10 if i % 2 == 0 else 4))
			button.draw_colored_polygon(star, ink)
		"Barrage":
			for i in 3:
				var p := c + Vector2(-8 + 5 * i, 4 + 2 * (i % 2))
				button.draw_line(p, p + Vector2(6, -11), ink, 1.8, true)
				button.draw_circle(p, 2.0, ink)
		"Arty":
			button.draw_line(c + Vector2(-10, 8), c + Vector2(-3, 2), ink, 2.0, true)
			button.draw_line(c + Vector2(-6, 1), c + Vector2(9, -8), ink, 3.0, true)
			button.draw_line(c + Vector2(6, -9), c + Vector2(9, -5), ink, 2.0, true)
			button.draw_arc(c + Vector2(-1, 5), 3.8, 0, TAU, 20, ink, 2.0, true)
			button.draw_circle(c + Vector2(-1, 5), 1.0, ink)
		"Mega":
			button.draw_circle(c, 4, ink)
			button.draw_arc(c, 7, 0, TAU, 28, ink, 1.5, true)
			for i in 4:
				var a := i * PI / 2
				button.draw_arc(c, 10, a + 0.28, a + 1.29, 10, ink, 1.6, true)
		"Nuke":
			button.draw_circle(c, 2.0, ink)
			for i in 3:
				var a := PI / 2 + i * TAU / 3
				button.draw_arc(c, 6.8, a - PI / 6, a + PI / 6, 12, ink, 6.0, true)
		"Warthog":
			button.draw_line(c + Vector2(-9, 0), c + Vector2(8, 0), ink, 3.0, true)
			button.draw_circle(c + Vector2(8, 0), 1.6, ink)
			button.draw_line(c + Vector2(2, -10), c + Vector2(2, 10), ink, 3.5, true)
			button.draw_line(c + Vector2(-8, -5), c + Vector2(-8, 5), ink, 2.0, true)
			for side in [-1, 1]:
				button.draw_line(c + Vector2(-6, side * 3), c + Vector2(-2, side * 3), ink, 2.0, true)
		"Concussive":
			button.draw_circle(c, 2, ink)
			for i in 2:
				var a := i * PI
				for r in [6, 10]:
					button.draw_arc(c, r, a - 0.88, a + 0.88, 15, ink, 1.6, true)
		"Shrapnel":
			for i in 7:
				var d := Vector2.UP.rotated(i * TAU / 7)
				var end := c + d * (10 if i % 2 == 0 else 7)
				button.draw_line(c + d * 3, end, ink, 1.35, true)
				button.draw_circle(end, 1.6, ink)


func _move_panel(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_dragging = event.pressed
		_grab = event.position
	elif event is InputEventMouseMotion and _dragging:
		_dragging = (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0
		if _dragging:
			# gui_input reports coordinates relative to the moving title bar.
			panel.position += event.position - _grab
			_clamp_position()


func _clamp_position() -> void:
	var edge := Vector2(PAD, PAD)
	var limit := get_viewport().get_visible_rect().size - panel.size - edge
	panel.position = panel.position.clamp(edge, limit.max(edge))


func open_panel() -> void:
	panel.show()
	panel.reset_size()
	_clamp_position()


func close_panel() -> void:
	select_power("")
	panel.hide()
	_dragging = false


func select_power(key: String) -> void:
	selected = key
	for id in _buttons:
		_buttons[id].set_pressed_no_signal(id == key)
	var armed := not key.is_empty()
	var tint := Color(_powers[key].color) if armed else MUTED
	if not armed:
		_hint.text = "Select a power"
	elif _powers[key].get("native", false):
		_hint.text = "Click to call · Right-click to cancel"
	elif _hold_to_fire:
		_hint.text = "Hold to repeat · Right-click to stop"
	else:
		_hint.text = "Click to fire · Right-click to stop"
	_hint.add_theme_color_override("font_color", tint)
	_line.color = tint if armed else Color("34414d")
	_aim.hide()
	_aim.queue_redraw()
	set_process(armed)


func _process(_delta: float) -> void:
	_aim.position = get_viewport().get_mouse_position()
	_aim.visible = not _dragging and not get_tree().paused and not get_parent()._over_ui(_aim.position)


func _draw_reticle() -> void:
	if selected.is_empty():
		return
	var tint := Color(_powers[selected].color)
	for i in 4:
		var angle := PI / 2 * i
		_aim.draw_arc(Vector2.ZERO, 14, angle - 0.44, angle + 0.44, 16, Color("141b22d9"), 4.0, true)
		_aim.draw_arc(Vector2.ZERO, 14, angle - 0.44, angle + 0.44, 16, tint, 2.0, true)
