class_name UITheme
## Shared Tolkien Dark-Gold UI StyleBox Builders for Shadows of Middle-earth (Godot 4.7).

static func make_panel(bg: Color = Color(0.06, 0.075, 0.125, 0.94), border: Color = Color("#c9a14a", 0.65), radius: int = 8, pad: int = 12) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = pad
	sb.content_margin_bottom = pad
	return sb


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
	var disabled_sb := make_panel(Color(0.07, 0.08, 0.12, 0.65), Color(0.3, 0.34, 0.42, 0.35), 6, 10)
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", hover)
	btn.add_theme_stylebox_override("disabled", disabled_sb)
	btn.add_theme_color_override("font_color", Color("#140f06") if primary else Color("#f1f5f9"))
	btn.add_theme_color_override("font_hover_color", Color("#140f06") if primary else Color("#fde047"))
	btn.add_theme_color_override("font_disabled_color", Color("#64748b"))
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
