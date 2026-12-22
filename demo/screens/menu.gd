class_name DemoMenuScreen
extends Control

var play: Button
var how_to: Button
var wallet: Button
var quit: Button
var sound: Button

var _best := DemoUi.label("", 18, DemoUi.MUTED)
var _badge := DemoUi.badge("SIMULATED BEAM: no real blockchain activity")


func _init(game: DemoGame) -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 90)
	margin.add_theme_constant_override("margin_right", 90)
	margin.add_theme_constant_override("margin_top", 30)
	margin.add_theme_constant_override("margin_bottom", 30)
	add_child(margin)
	var halves := DemoUi.row(40)
	margin.add_child(halves)

	var left := DemoUi.column(12)
	left.alignment = BoxContainer.ALIGNMENT_CENTER
	left.custom_minimum_size.x = 470
	halves.add_child(left)
	left.add_child(DemoUi.label("Firefly Jar", 76, DemoUi.CREAM, true))
	left.add_child(DemoUi.paragraph("Catch fireflies with your lantern. Dodge the moths. Win a jar you can keep.", 21, DemoUi.CREAM))
	left.add_child(_best)
	play = DemoUi.button("Play", game.start_round, true)
	how_to = DemoUi.button("How to play", game.show_how_to)
	wallet = DemoUi.button("Wallet and items", game.show_wallet)
	sound = DemoUi.button("", game.toggle_sound)
	quit = DemoUi.button("Quit", game.quit)
	quit.visible = not OS.has_feature("web")
	for button: Button in [play, how_to, wallet]:
		left.add_child(button)
	var pair := DemoUi.row()
	for button: Button in [sound, quit]:
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pair.add_child(button)
	left.add_child(pair)
	left.add_child(_badge)

	var jar := DemoPicture.create(DemoArt.Kind.JAR, 330)
	jar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	halves.add_child(jar)


func refresh(best: int, muted: bool, simulated: bool) -> void:
	_best.text = "Best score: %d" % best if best > 0 else "A 30-second game"
	sound.text = "Sound: off" if muted else "Sound: on"
	_badge.visible = simulated
