class_name UITheme
## Shared Tolkien Dark-Gold UI StyleBox Builders for Shadows of Middle-earth (Godot 4.7).

const COL_GOLD := Color("#c9a14a")
const COL_GOLD_BRIGHT := Color("#fde047")
const COL_TEXT := Color("#e2e8f0")
const COL_MUTED := Color("#94a3b8")
const COL_MITHRIL := Color("#7dd3fc")
const COL_PARCHMENT := Color("#f0e1be")
const COL_PARCHMENT_DARK := Color("#dfd0a6")
const COL_INK := Color("#26170b")
const COL_INK_MUTED := Color("#5c4028")

static var _uncial_font: Font = null
static var _cinzel_font: Font = null
static var _active_modal_root: Control = null


static func set_active_modal_root(node: Control) -> void:
	_active_modal_root = node


static func clear_active_modal_root(node: Control = null) -> void:
	if node == null or _active_modal_root == node:
		_active_modal_root = null


static func get_active_modal_root() -> Control:
	if _active_modal_root != null and is_instance_valid(_active_modal_root) and _active_modal_root.is_inside_tree() and _active_modal_root.is_visible_in_tree():
		return _active_modal_root
	return null


static func collect_focusable_buttons(root_node: Node) -> Array[Button]:
	var out: Array[Button] = []
	_collect_buttons_rec(root_node, out)
	return out


static func _collect_buttons_rec(node: Node, out: Array[Button]) -> void:
	if node == null:
		return
	if node is Control and not (node as Control).visible:
		return
	if node is Button:
		var b: Button = node
		if b.visible and not b.disabled and b.focus_mode != Control.FOCUS_NONE and b.is_visible_in_tree():
			out.append(b)
	for child in node.get_children():
		_collect_buttons_rec(child, out)


static func ensure_control_visible_in_scrolls(ctrl: Control) -> void:
	if ctrl == null or not is_instance_valid(ctrl):
		return
	var cur: Node = ctrl.get_parent()
	while cur != null:
		if cur is ScrollContainer:
			(cur as ScrollContainer).ensure_control_visible(ctrl)
		cur = cur.get_parent()


static func get_tolkien_font() -> Font:
	if _uncial_font == null and ResourceLoader.exists("res://assets/fonts/UncialAntiqua-Regular.ttf"):
		_uncial_font = load("res://assets/fonts/UncialAntiqua-Regular.ttf")
	return _uncial_font


static func get_cinzel_font() -> Font:
	if _cinzel_font == null and ResourceLoader.exists("res://assets/fonts/Cinzel.ttf"):
		_cinzel_font = load("res://assets/fonts/Cinzel.ttf")
	return _cinzel_font


static func apply_display_font(ctrl: Control, use_uncial: bool = true) -> void:
	var f: Font = get_tolkien_font() if use_uncial else get_cinzel_font()
	if f != null:
		ctrl.add_theme_font_override("font", f)


static func make_tolkien_label(text_str: String, font_sz: int = 16, color: Color = COL_GOLD_BRIGHT, use_uncial: bool = true) -> Label:
	var lbl := make_label(text_str, font_sz, color)
	apply_display_font(lbl, use_uncial)
	return lbl


static func make_parchment_scroll(accent: Color, min_w: float = 300.0, min_h: float = 340.0) -> Dictionary:
	var wrap := VBoxContainer.new()
	wrap.custom_minimum_size = Vector2(min_w, 0.0)
	wrap.add_theme_constant_override("separation", 0)

	# Top carved walnut & gilded scroll roller
	wrap.add_child(_make_scroll_roller(accent))

	# Warm illuminated parchment sheet
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_right", 10)
	wrap.add_child(margin)

	var sheet := PanelContainer.new()
	sheet.custom_minimum_size = Vector2(min_w - 20.0, min_h)
	var sb := StyleBoxFlat.new()
	sb.bg_color = COL_PARCHMENT
	sb.border_color = Color("#8c622a")
	sb.border_width_left = 4
	sb.border_width_right = 4
	sb.border_width_top = 2
	sb.border_width_bottom = 2
	sb.set_corner_radius_all(3)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.55)
	sb.shadow_size = 10
	sb.shadow_offset = Vector2(0.0, 4.0)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	sheet.add_theme_stylebox_override("panel", sb)
	margin.add_child(sheet)

	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 7)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sheet.add_child(body)

	# Bottom carved walnut & gilded scroll roller
	wrap.add_child(_make_scroll_roller(accent))
	return {"root": wrap, "body": body, "panel": sheet}


static func _make_scroll_roller(accent: Color) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 0)
	row.alignment = BoxContainer.ALIGNMENT_CENTER

	var cap_l := PanelContainer.new()
	cap_l.custom_minimum_size = Vector2(14.0, 16.0)
	cap_l.add_theme_stylebox_override("panel", make_panel_style(Color("#c9983a"), Color("#5c3a14"), 2, 5, 0))
	row.add_child(cap_l)

	var rod := PanelContainer.new()
	rod.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rod.custom_minimum_size = Vector2(0.0, 14.0)
	var rsb := StyleBoxFlat.new()
	rsb.bg_color = Color("#5a3818")
	rsb.border_color = accent.lerp(Color("#d4af37"), 0.5)
	rsb.border_width_top = 2
	rsb.border_width_bottom = 2
	rsb.set_corner_radius_all(3)
	rod.add_theme_stylebox_override("panel", rsb)
	row.add_child(rod)

	var cap_r := PanelContainer.new()
	cap_r.custom_minimum_size = Vector2(14.0, 16.0)
	cap_r.add_theme_stylebox_override("panel", make_panel_style(Color("#c9983a"), Color("#5c3a14"), 2, 5, 0))
	row.add_child(cap_r)
	return row


static func make_panel(bg: Color = Color(0.063, 0.067, 0.102, 0.95), border: Color = Color("#c9a14a", 0.72), radius: int = 10, pad: int = 12) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(radius)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.55)
	sb.shadow_size = 8
	sb.shadow_offset = Vector2(0.0, 3.0)
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = pad
	sb.content_margin_bottom = pad
	return sb


static func make_panel_style(bg: Color, border: Color, border_w: int = 2, radius: int = 8, pad: int = 10) -> StyleBoxFlat:
	var sb := make_panel(bg, border, radius, pad)
	sb.set_border_width_all(border_w)
	return sb


static func make_label(text_str: String, font_sz: int = 14, color: Color = COL_TEXT) -> Label:
	var lbl := Label.new()
	lbl.text = text_str
	lbl.add_theme_font_size_override("font_size", font_sz)
	lbl.add_theme_color_override("font_color", color)
	return lbl


static func make_button(text_str: String, primary: bool = false, border_col: Color = Color("#c9a14a", 0.65)) -> Button:
	var btn := Button.new()
	btn.text = text_str
	style_button(btn, primary, border_col)
	return btn


static func style_button(btn: Button, primary: bool = false, border_col: Color = Color("#c9a14a", 0.65)) -> void:
	var normal := make_panel(
		Color("#b88226") if primary else Color(0.11, 0.13, 0.21, 0.92),
		Color("#fde047") if primary else border_col,
		6, 10
	)
	var hover := make_panel(
		Color("#d69e36") if primary else Color(0.16, 0.19, 0.29, 0.96),
		Color("#fff3b0") if primary else Color("#fde047"),
		6, 10
	)
	var focus_sb := make_panel(
		Color("#e5b142") if primary else Color(0.20, 0.24, 0.38, 0.99),
		Color("#fff9d6") if primary else Color("#fde047"),
		6, 10
	)
	focus_sb.set_border_width_all(3)
	focus_sb.shadow_color = Color("#fde047", 0.55)
	focus_sb.shadow_size = 10
	var disabled_sb := make_panel(Color(0.07, 0.08, 0.12, 0.65), Color(0.3, 0.34, 0.42, 0.35), 6, 10)
	btn.focus_mode = Control.FOCUS_ALL
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", hover)
	btn.add_theme_stylebox_override("focus", focus_sb)
	btn.add_theme_stylebox_override("disabled", disabled_sb)
	btn.add_theme_color_override("font_color", Color("#140f06") if primary else Color("#f1f5f9"))
	btn.add_theme_color_override("font_hover_color", Color("#140f06") if primary else Color("#fde047"))
	btn.add_theme_color_override("font_focus_color", Color("#140f06") if primary else Color("#fef08a"))
	btn.add_theme_color_override("font_disabled_color", Color("#64748b"))
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


static func focus_first_button(root_node: Node) -> Button:
	var btn := _find_first_focusable_button(root_node)
	if btn != null and btn.is_inside_tree():
		var safe_focus := func() -> void:
			if is_instance_valid(btn) and btn.is_inside_tree() and btn.is_visible_in_tree():
				btn.grab_focus()
		safe_focus.call_deferred()
	return btn


static func _find_first_focusable_button(node: Node) -> Button:
	if node == null:
		return null
	if node is Button:
		var b: Button = node
		if b.visible and not b.disabled and b.focus_mode != Control.FOCUS_NONE:
			return b
	for child in node.get_children():
		var found := _find_first_focusable_button(child)
		if found != null:
			return found
	return null
