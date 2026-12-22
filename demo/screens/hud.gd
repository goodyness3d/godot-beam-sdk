class_name DemoHud
extends Control
## Score, clock and countdown during a round.

var pause: Button

var _score := DemoUi.label("0", 44, DemoUi.CREAM, true)
var _goal := DemoUi.label("", 16, DemoUi.MUTED)
var _clock := DemoUi.label("30", 44, DemoUi.CREAM, true)
var _bar := ProgressBar.new()
var _big := DemoUi.label("", 130, DemoUi.AMBER, true)
var _hint := DemoUi.label("Catch the fireflies. Keep away from the moths.", 24, DemoUi.CREAM)


func _init(game: DemoGame) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var jar := DemoPicture.create(DemoArt.Kind.JAR, 70)
	jar.position = FireflyField.JAR_SPOT - jar.custom_minimum_size / 2.0
	add_child(jar)
	_score.position = Vector2(100, 8)
	add_child(_score)
	_goal.position = Vector2(102, 62)
	add_child(_goal)
	_clock.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_place_top(_clock, 100, 6, 58)
	add_child(_clock)
	_bar.show_percentage = false
	_bar.max_value = FireflyField.ROUND_SECONDS
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0, 0, 0, 0.4)
	track.set_corner_radius_all(4)
	var fill := StyleBoxFlat.new()
	fill.bg_color = DemoUi.AMBER
	fill.set_corner_radius_all(4)
	_bar.add_theme_stylebox_override("background", track)
	_bar.add_theme_stylebox_override("fill", fill)
	_place_top(_bar, 260, 68, 8)
	add_child(_bar)
	pause = DemoUi.button("Pause (Esc)", game.pause_round)
	pause.focus_mode = Control.FOCUS_NONE # The arrow keys belong to the lantern.
	pause.anchor_left = 1.0
	pause.anchor_right = 1.0
	pause.offset_left = -180
	pause.offset_right = -20
	pause.offset_top = 18
	add_child(pause)
	for text: Label in [_big, _hint]:
		text.set_anchors_preset(Control.PRESET_FULL_RECT)
		text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		text.mouse_filter = Control.MOUSE_FILTER_IGNORE
		text.add_theme_constant_override("outline_size", 14)
		text.add_theme_color_override("font_outline_color", DemoUi.INK)
		add_child(text)
	_big.offset_bottom = -90
	_hint.offset_top = 150
	for text: Label in [_score, _goal, _clock]:
		text.mouse_filter = Control.MOUSE_FILTER_IGNORE
		text.add_theme_constant_override("outline_size", 8)
		text.add_theme_color_override("font_outline_color", DemoUi.INK)


func refresh(field: FireflyField) -> void:
	_score.text = str(field.score)
	var reached := field.score >= DemoGame.JAR_GOAL
	_goal.text = "Enough for a jar. Hold on!" if reached else "%d more to win a jar" % (DemoGame.JAR_GOAL - field.score)
	_goal.add_theme_color_override("font_color", DemoUi.GLOW if reached else DemoUi.CREAM)
	var seconds := ceili(field.time_left)
	_clock.text = str(seconds)
	_clock.add_theme_color_override("font_color", DemoUi.ROSE if seconds <= 5 else DemoUi.CREAM)
	_bar.value = field.time_left


func show_countdown(number: int) -> void:
	_big.text = str(number) if number > 0 else "Go!"
	_hint.visible = number > 0
	_big.modulate.a = 1.0
	var tween := create_tween()
	tween.tween_property(_big, "modulate:a", 0.0 if number == 0 else 0.35, 0.8).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)


## Makes the score jump, so a catch or a hit is felt.
func pulse(color: Color) -> void:
	_score.pivot_offset = _score.size / 2.0
	_score.scale = Vector2.ONE * 1.35
	_score.self_modulate = color
	var tween := create_tween().set_parallel()
	tween.tween_property(_score, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(_score, "self_modulate", Color.WHITE, 0.35)


func _place_top(node: Control, width: float, top: float, height: float) -> void:
	node.anchor_left = 0.5
	node.anchor_right = 0.5
	node.offset_left = -width / 2.0
	node.offset_right = width / 2.0
	node.offset_top = top
	node.offset_bottom = top + height
	if node is Label:
		node.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
