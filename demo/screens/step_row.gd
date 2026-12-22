class_name DemoStepRow
extends HBoxContainer
## One numbered step: a circle with a number or a tick, a title and one line of help.

enum State { LATER, CURRENT, DONE }

var state := State.LATER:
	set(value):
		state = value
		_title.add_theme_color_override("font_color", DemoUi.AMBER if value == State.CURRENT else DemoUi.CREAM)
		modulate.a = 0.62 if value == State.LATER else 1.0
		_circle.queue_redraw()

var _number: int
var _circle := Control.new()
var _title: Label
var _detail: Label


func _init(number: int, title: String, detail: String) -> void:
	_number = number
	add_theme_constant_override("separation", 14)
	_circle.custom_minimum_size = Vector2(38, 38)
	_circle.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_circle.draw.connect(_draw_circle)
	add_child(_circle)
	var texts := DemoUi.column(0)
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(texts)
	_title = DemoUi.label(title, 20, DemoUi.CREAM, true)
	_detail = DemoUi.paragraph(detail, 15, DemoUi.MUTED)
	texts.add_child(_title)
	texts.add_child(_detail)


func _draw_circle() -> void:
	var middle := Vector2(19, 19)
	match state:
		State.DONE:
			_circle.draw_circle(middle, 18.0, DemoUi.GLOW)
			_circle.draw_polyline(PackedVector2Array([Vector2(11, 20), Vector2(17, 26), Vector2(28, 13)]), DemoUi.INK, 3.5, true)
			return
		State.CURRENT:
			_circle.draw_circle(middle, 18.0, DemoUi.AMBER)
		State.LATER:
			_circle.draw_arc(middle, 17.0, 0.0, TAU, 40, DemoUi.MUTED, 2.0, true)
	var color := DemoUi.INK if state == State.CURRENT else DemoUi.CREAM
	_circle.draw_string(DemoUi.bold_font(), Vector2(0, 26), str(_number), HORIZONTAL_ALIGNMENT_CENTER, 38, 20, color)
