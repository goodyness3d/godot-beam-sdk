class_name DemoResultsScreen
extends Control

var claim: Button
var again: Button
var menu: Button

var _title := DemoUi.label("", 34, DemoUi.CREAM, true)
var _score := DemoUi.label("", 84, DemoUi.AMBER, true)
var _detail := DemoUi.label("", 18, DemoUi.MUTED)
var _best := DemoUi.label("", 20, DemoUi.CREAM, true)
var _reward := DemoUi.paragraph("", 18)
var _jar := DemoPicture.create(DemoArt.Kind.JAR, 84)


func _init(game: DemoGame) -> void:
	var content := DemoUi.centered_panel(self, 600)
	for text: Label in [_title, _score, _detail, _best]:
		text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		content.add_child(text)
	var card := PanelContainer.new()
	card.theme_type_variation = "Card"
	content.add_child(card)
	var reward := DemoUi.row(16)
	card.add_child(reward)
	reward.add_child(_jar)
	_reward.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	reward.add_child(_reward)
	claim = DemoUi.button("Claim your jar", game.show_wallet, true)
	content.add_child(claim)
	var pair := DemoUi.row()
	content.add_child(pair)
	again = DemoUi.button("Play again", game.start_round)
	menu = DemoUi.button("Main menu", game.show_menu)
	for button: Button in [again, menu]:
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pair.add_child(button)


func refresh(field: FireflyField, score: int, best: int, is_new_best: bool, reward_ready: bool) -> void:
	var won := score >= DemoGame.JAR_GOAL
	_title.text = "You won a Firefly Jar!" if won else "Time's up"
	_score.text = str(score)
	_detail.text = "Fireflies caught: %d     Moths touched: %d" % [field.caught, field.moths_hit]
	_best.text = "New best score!" if is_new_best else "Best score: %d" % best
	if won:
		_reward.text = "Claim it to keep it: connect a Beam wallet and the jar becomes an item you own."
	elif reward_ready:
		_reward.text = "No new jar this time, but the one you won earlier is still waiting to be claimed."
	else:
		_reward.text = "Finish with %d or more points to win a Firefly Jar." % DemoGame.JAR_GOAL
	_jar.modulate.a = 1.0 if won or reward_ready else 0.35
	claim.visible = reward_ready
	again.theme_type_variation = "" if reward_ready else "PrimaryButton"
