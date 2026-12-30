extends RefCounted
## Shared sci-fi theme and widget helpers.

const ACCENT := Color(0.34, 0.95, 0.72)
const DIM := Color(0.55, 0.68, 0.72)
const PANEL := Color(0.015, 0.04, 0.065, 0.9)

static func box(bg: Color, border: Color, width := 2, pad := 12) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(width)
	s.set_corner_radius_all(3)
	s.set_content_margin_all(pad)
	return s

static func theme() -> Theme:
	var t := Theme.new()
	# bundled so glyph coverage and column alignment match on every platform
	t.default_font = preload("res://fonts/DejaVuSansMono.ttf")
	t.default_font_size = 20
	t.set_stylebox("normal", "Button", box(Color(0.02, 0.09, 0.11, 0.94), Color(ACCENT, 0.55)))
	t.set_stylebox("hover", "Button", box(Color(0.05, 0.2, 0.19, 0.96), ACCENT))
	t.set_stylebox("pressed", "Button", box(Color(0.1, 0.35, 0.29, 1.0), Color.WHITE))
	t.set_stylebox("disabled", "Button", box(Color(0.03, 0.05, 0.07, 0.85), Color(0.3, 0.36, 0.4, 0.5)))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", Color(0.86, 1.0, 0.95))
	t.set_color("font_disabled_color", "Button", Color(0.45, 0.52, 0.55))
	t.set_stylebox("panel", "PanelContainer", box(PANEL, Color(ACCENT, 0.4), 2, 18))
	t.set_color("font_color", "Label", Color(0.85, 0.94, 0.96))
	t.set_color("font_outline_color", "Label", Color(0, 0, 0, 0.9))
	t.set_constant("outline_size", "Label", 4)
	return t

static func label(text: String, size := 20, color := Color(0.85, 0.94, 0.96), center := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if center:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

static func button(text: String, action: Callable, min_size := Vector2(260, 56), size := 22) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.add_theme_font_size_override("font_size", size)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(func():
		Audio.play("ui")
		action.call())
	return b

static func column(sep := 12) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	return v

static func row(sep := 14) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	return h

static func time_text(seconds: float) -> String:
	return "%02d:%02d" % [int(seconds) / 60, int(seconds) % 60]
