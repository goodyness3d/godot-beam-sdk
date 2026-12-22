class_name DemoOwnedScreen
extends Control
## The payoff: tells the player what they now own, and where it is.

var done: Button
var again: Button

var _content: VBoxContainer
var _picture_slot := CenterContainer.new()
var _title := DemoUi.label("", 34, DemoUi.CREAM, true)
var _name := DemoUi.label("", 24, DemoUi.AMBER, true)
var _where := DemoUi.paragraph("", 17)
var _badge := DemoUi.badge("SIMULATED: not on a real blockchain")


func _init(game: DemoGame) -> void:
	DemoUi.dim(self)
	_content = DemoUi.centered_panel(self, 560)
	_content.add_child(_picture_slot)
	for text: Label in [_title, _name, _where]:
		text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_content.add_child(text)
	_badge.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_content.add_child(_badge)
	done = DemoUi.button("See my items", game.close_owned, true)
	again = DemoUi.button("Play again", game.start_round)
	_content.add_child(done)
	_content.add_child(again)


func open(item: Dictionary, wallet: String, simulated: bool) -> void:
	for child in _picture_slot.get_children():
		child.queue_free()
	var shown := item if not item.is_empty() else {"name": "Firefly Jar"}
	_picture_slot.add_child(DemoWalletScreen.picture_for(shown, 170))
	_badge.visible = simulated
	_name.visible = not item.is_empty()
	if item.is_empty():
		_title.text = "Your reward was sent"
		_where.text = "Beam accepted it for wallet %s. It can take a moment to show up in your items." % DemoUi.short_address(wallet)
	else:
		_title.text = "You now own this item"
		_name.text = "%s, number %s" % [item["name"], item["assetId"]]
		_where.text = "It is in your wallet, %s. You paid no fee." % DemoUi.short_address(wallet)
