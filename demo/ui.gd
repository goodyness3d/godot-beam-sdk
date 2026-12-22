class_name DemoUi
extends RefCounted
## Colours, theme and small building blocks shared by the demo's screens.

const INK := Color("0d1d25")
const CREAM := Color("f7f0dd")
const MUTED := Color("b3c7c1")
const AMBER := Color("ffc65c")
const GLOW := Color("d6f26b")
const ROSE := Color("ff8f7d")

static var _bold: FontVariation


static func bold_font() -> Font:
	if _bold == null:
		_bold = FontVariation.new()
		_bold.base_font = ThemeDB.fallback_font
		_bold.variation_embolden = 0.9
	return _bold


static func make_theme() -> Theme:
	var theme := Theme.new()
	theme.default_font_size = 18
	theme.set_color("font_color", "Label", CREAM)
	theme.set_stylebox("panel", "PanelContainer", _box(Color("0e2129"), Color(1, 1, 1, 0.12), 18, 28, 24))
	_style_button(theme, "Button", Color("2a5863"), Color("37707d"), CREAM, Color(1, 1, 1, 0.22))
	theme.set_type_variation("PrimaryButton", "Button")
	_style_button(theme, "PrimaryButton", AMBER, Color("ffd88c"), INK, Color.TRANSPARENT)
	theme.set_type_variation("Badge", "PanelContainer")
	theme.set_stylebox("panel", "Badge", _box(Color("4a3a1a"), AMBER, 12, 12, 5))
	theme.set_type_variation("Card", "PanelContainer")
	theme.set_stylebox("panel", "Card", _box(Color("17333b"), Color(1, 1, 1, 0.08), 12, 14, 12))
	return theme


static func _style_button(theme: Theme, type: String, normal: Color, hover: Color, text: Color, border: Color) -> void:
	theme.set_stylebox("normal", type, _box(normal, border, 12, 22, 10))
	theme.set_stylebox("hover", type, _box(hover, border, 12, 22, 10))
	theme.set_stylebox("pressed", type, _box(normal.darkened(0.2), border, 12, 22, 10))
	theme.set_stylebox("disabled", type, _box(Color("1a3037"), Color.TRANSPARENT, 12, 22, 10))
	var focus := _box(Color.TRANSPARENT, CREAM, 12, 22, 10)
	focus.set_border_width_all(3)
	theme.set_stylebox("focus", type, focus)
	theme.set_font_size("font_size", type, 20)
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		theme.set_color(state, type, text)
	theme.set_color("font_disabled_color", type, Color("7f959a"))


static func _box(fill: Color, border: Color, radius: int, side: int, vertical: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(0 if border.a == 0.0 else 1)
	box.set_corner_radius_all(radius)
	box.content_margin_left = side
	box.content_margin_right = side
	box.content_margin_top = vertical
	box.content_margin_bottom = vertical
	return box


static func label(text: String, font_size: int = 18, color: Color = CREAM, bold: bool = false) -> Label:
	var node := Label.new()
	node.text = text
	node.add_theme_font_size_override("font_size", font_size)
	node.add_theme_color_override("font_color", color)
	if bold:
		node.add_theme_font_override("font", bold_font())
	return node


## A label that wraps to the width of its container.
static func paragraph(text: String, font_size: int = 18, color: Color = CREAM) -> Label:
	var node := label(text, font_size, color)
	node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return node


static func button(text: String, action: Callable, primary: bool = false) -> Button:
	var node := Button.new()
	node.text = text
	node.custom_minimum_size.y = 50.0
	node.pressed.connect(action)
	if primary:
		node.theme_type_variation = "PrimaryButton"
	return node


static func badge(text: String) -> PanelContainer:
	var node := PanelContainer.new()
	node.theme_type_variation = "Badge"
	node.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.add_child(label(text, 14, AMBER, true))
	return node


static func column(separation: int = 12) -> VBoxContainer:
	var node := VBoxContainer.new()
	node.add_theme_constant_override("separation", separation)
	return node


static func row(separation: int = 12) -> HBoxContainer:
	var node := HBoxContainer.new()
	node.add_theme_constant_override("separation", separation)
	return node


## Adds a centred panel to a full-screen control and returns the column inside it.
static func centered_panel(screen: Control, width: float) -> VBoxContainer:
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	screen.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = width
	center.add_child(panel)
	var content := column()
	panel.add_child(content)
	return content


static func dim(screen: Control) -> void:
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.05, 0.07, 0.72)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	screen.add_child(shade)


static func short_address(address: String) -> String:
	return address if address.length() < 14 else address.left(6) + "…" + address.right(4)
