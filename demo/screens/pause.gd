class_name DemoPauseScreen
extends Control

var resume: Button
var restart: Button
var menu: Button


func _init(game: DemoGame) -> void:
	DemoUi.dim(self)
	var content := DemoUi.centered_panel(self, 380)
	content.add_child(DemoUi.label("Paused", 34, DemoUi.CREAM, true))
	resume = DemoUi.button("Resume", game.resume_round, true)
	restart = DemoUi.button("Start again", game.start_round)
	menu = DemoUi.button("Main menu", game.show_menu)
	for button: Button in [resume, restart, menu]:
		content.add_child(button)
