class_name UIThemeFactory
extends RefCounted

const NAVY_DEEP := Color("#0B1224")
const NAVY_CARD := Color("#121E3A")
const NAVY_PANEL := Color("#17264A")
const NAVY_GLASS := Color(0.05, 0.09, 0.19, 0.88)
const GOLD := Color("#E6B84C")
const GOLD_BRIGHT := Color("#F6D87A")
const GOLD_DARK := Color("#8A621B")
const CYAN := Color("#38D9F5")
const TEXT_LIGHT := Color("#EDF2FF")
const TEXT_MUTED := Color("#9FB1D6")
const SUCCESS := Color("#3CD485")
const DANGER := Color("#F25F5C")


static func make_style(
	bg: Color,
	border: Color = Color(0.24, 0.36, 0.62, 0.7),
	border_width: int = 1,
	radius: int = 10,
	pad_h: int = 12,
	pad_v: int = 8
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_width)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	return sb


static func style_panel(panel: Control, bg: Color = NAVY_GLASS, border: Color = GOLD, border_width: int = 1, radius: int = 12) -> void:
	panel.add_theme_stylebox_override("panel", make_style(bg, border, border_width, radius, 14, 10))


static func style_button(
	btn: Button,
	bg: Color = NAVY_PANEL,
	border: Color = Color("#3A5288"),
	text_color: Color = TEXT_LIGHT,
	radius: int = 10,
	border_width: int = 2
) -> void:
	btn.add_theme_stylebox_override("normal", make_style(bg, border, border_width, radius, 14, 10))
	btn.add_theme_stylebox_override("hover", make_style(bg.lightened(0.12), border.lightened(0.15), border_width, radius, 14, 10))
	btn.add_theme_stylebox_override("pressed", make_style(bg.darkened(0.15), GOLD_BRIGHT, border_width, radius, 14, 10))
	btn.add_theme_stylebox_override("disabled", make_style(Color(0.12, 0.14, 0.2, 0.7), Color(0.25, 0.28, 0.36, 0.6), 1, radius, 14, 10))
	btn.add_theme_color_override("font_color", text_color)
	btn.add_theme_color_override("font_hover_color", text_color)
	btn.add_theme_color_override("font_pressed_color", text_color)
	btn.add_theme_color_override("font_disabled_color", Color(0.55, 0.6, 0.7))
	btn.focus_mode = Control.FOCUS_NONE


static func style_gold_cta(btn: Button) -> void:
	style_button(btn, Color("#D19A2E"), GOLD_BRIGHT, Color("#101420"), 14, 3)
	btn.add_theme_font_size_override("font_size", 22)


static func style_tab_button(btn: Button, active: bool) -> void:
	if active:
		style_button(btn, Color("#243A70"), GOLD_BRIGHT, GOLD_BRIGHT, 10, 2)
	else:
		style_button(btn, Color(0.08, 0.13, 0.26, 0.92), Color("#2D4375"), TEXT_LIGHT, 10, 1)


static func make_pill_label(text: String, bg: Color = NAVY_CARD, border: Color = GOLD, font_size: int = 14) -> PanelContainer:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", make_style(bg, border, 1, 14, 12, 6))
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", TEXT_LIGHT)
	pc.add_child(lbl)
	return pc
