class_name DemoHowToScreen
extends Control

var play: Button
var back: Button


func _init(game: DemoGame) -> void:
	var content := DemoUi.centered_panel(self, 960)
	content.add_theme_constant_override("separation", 16)
	content.add_child(DemoUi.label("How to play", 34, DemoUi.CREAM, true))
	var cards := DemoUi.row(16)
	content.add_child(cards)
	cards.add_child(_card(DemoArt.Kind.LANTERN, "Move your lantern", "It follows your mouse. The arrow keys work too.", DemoUi.AMBER))
	cards.add_child(_card(DemoArt.Kind.FIREFLY, "Firefly: +1", "Touch the glowing fireflies to catch them.", DemoUi.GLOW))
	cards.add_child(_card(DemoArt.Kind.MOTH, "Moth: −%d" % FireflyField.MOTH_PENALTY, "Keep away. Moths chase your light.", DemoUi.ROSE))
	content.add_child(DemoUi.paragraph("You have %d seconds. Finish with %d or more points to win a Firefly Jar." % [int(FireflyField.ROUND_SECONDS), DemoGame.JAR_GOAL], 20))
	content.add_child(HSeparator.new())
	content.add_child(DemoUi.label("Keep your jar with Beam", 20, DemoUi.CREAM, true))
	var steps := DemoUi.row(20)
	content.add_child(steps)
	for step in DemoWalletScreen.make_steps(true):
		step.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		steps.add_child(step)
	var buttons := DemoUi.row()
	buttons.alignment = BoxContainer.ALIGNMENT_END
	content.add_child(buttons)
	back = DemoUi.button("Back", game.show_menu)
	play = DemoUi.button("Play", game.start_round, true)
	play.custom_minimum_size.x = 200
	buttons.add_child(back)
	buttons.add_child(play)


func _card(kind: DemoArt.Kind, title: String, text: String, color: Color) -> PanelContainer:
	var card := PanelContainer.new()
	card.theme_type_variation = "Card"
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var content := DemoUi.column(4)
	card.add_child(content)
	var picture := DemoPicture.create(kind, 104)
	picture.art_scale = 1.9
	content.add_child(picture)
	var heading := DemoUi.label(title, 22, color, true)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(heading)
	var detail := DemoUi.paragraph(text, 16, DemoUi.CREAM)
	detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(detail)
	return card
