class_name DemoWalletScreen
extends Control
## The four steps from playing to owning, next to the player's wallet and items.

var action: Button
var play: Button
var cancel: Button
var back: Button
var simulate: CheckButton

var _flow: DemoBeamFlow
var _next := Callable()
var _steps := make_steps()
var _title := DemoUi.label("", 28, DemoUi.CREAM, true)
var _message := DemoUi.paragraph("", 16)
var _address := DemoUi.label("", 24, DemoUi.AMBER, true)
var _address_note := DemoUi.paragraph("", 14, DemoUi.MUTED)
var _badge := DemoUi.badge("SIMULATED: not on a real blockchain")
var _items := GridContainer.new()
var _empty := DemoUi.paragraph("", 16, DemoUi.MUTED)


static func make_steps(short: bool = false) -> Array[DemoStepRow]:
	return [
		DemoStepRow.new(1, "Play", "Win a jar." if short else "Finish a round with %d or more points." % DemoGame.JAR_GOAL),
		DemoStepRow.new(2, "Log in", "Connect a Beam wallet." if short else "Google, Discord or Apple. This connects your wallet."),
		DemoStepRow.new(3, "Start a session", "Approve the game once." if short else "Approve the game once. Then claiming takes one click."),
		DemoStepRow.new(4, "Claim", "The jar is yours." if short else "The jar goes to your wallet. The game pays the fee."),
	]


func _init(game: DemoGame) -> void:
	_flow = game.flow
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var halves := DemoUi.row(18)
	halves.custom_minimum_size.y = 580
	center.add_child(halves)

	var left := _panel(halves, 520)
	left.add_child(_title)
	for step in _steps:
		left.add_child(step)
	_message.custom_minimum_size.y = 46
	_message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_message.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(_message)
	action = DemoUi.button("", func() -> void: _next.call(), true)
	cancel = DemoUi.button("Cancel", _flow.cancel)
	play = DemoUi.button("Play a round", game.start_round)
	for button: Button in [play, action, cancel]:
		left.add_child(button)

	var right := _panel(halves, 440)
	right.add_child(DemoUi.label("Your Beam wallet", 20, DemoUi.CREAM, true))
	right.add_child(_address)
	right.add_child(_address_note)
	right.add_child(_badge)
	right.add_child(HSeparator.new())
	right.add_child(DemoUi.label("Your items", 20, DemoUi.CREAM, true))
	right.add_child(_empty)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(scroll)
	_items.columns = 2
	_items.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_items)
	var bottom := DemoUi.row()
	right.add_child(bottom)
	simulate = CheckButton.new()
	simulate.text = "Simulate Beam"
	simulate.tooltip_text = "Turn off to use your own Beam API key."
	simulate.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	simulate.toggled.connect(_flow.set_simulated)
	bottom.add_child(simulate)
	back = DemoUi.button("Main menu", game.show_menu)
	bottom.add_child(back)
	_flow.changed.connect(refresh)


func refresh() -> void:
	var done: Array[bool] = [_flow.reward_ready, _flow.connected, _flow.has_session, false]
	var current := done.find(false)
	for i in 4:
		_steps[i].state = DemoStepRow.State.DONE if done[i] else DemoStepRow.State.CURRENT if i == current else DemoStepRow.State.LATER
	_title.text = "Claim your Firefly Jar" if _flow.reward_ready else "From playing to owning"
	_message.text = _flow.message
	_message.add_theme_color_override("font_color", DemoUi.ROSE if _flow.message_is_error else DemoUi.CREAM)

	action.visible = true
	if not _flow.connected:
		action.text = "Log in with Beam"
		_next = _flow.log_in
	elif not _flow.has_session:
		action.text = "Start a session"
		_next = _flow.start_session
	elif _flow.reward_ready:
		action.text = "Claim the jar"
		_next = _flow.claim
	else:
		action.visible = false
	action.disabled = _flow.busy
	# The bright button always belongs to the highlighted step.
	action.theme_type_variation = "PrimaryButton" if _flow.reward_ready else ""
	play.theme_type_variation = "" if _flow.reward_ready else "PrimaryButton"
	cancel.visible = _flow.waiting_for_browser
	play.visible = not _flow.reward_ready and not _flow.waiting_for_browser
	play.disabled = _flow.busy
	back.disabled = _flow.busy
	simulate.disabled = _flow.busy
	simulate.set_pressed_no_signal(_flow.simulated)

	_badge.visible = _flow.simulated
	if _flow.wallet.is_empty():
		_address.text = "Not connected" if not _flow.connected else "No wallet on this chain"
		_address_note.text = "Log in to connect one."
		_address.tooltip_text = ""
	else:
		_address.text = DemoUi.short_address(_flow.wallet)
		_address.tooltip_text = _flow.wallet
		_address.mouse_filter = Control.MOUSE_FILTER_STOP
		_address_note.text = ("Pretending to be on %s." if _flow.simulated else "Connected on %s.") % ("Beam mainnet" if Beam.config.chain_id == BeamConfig.BEAM_MAINNET else "Beam testnet" if Beam.config.chain_id == BeamConfig.BEAM_TESTNET else "chain %d" % Beam.config.chain_id)
	_address_note.visible = not (_flow.connected and _flow.wallet.is_empty())
	_empty.visible = _flow.items.is_empty()
	_empty.text = "Nothing here yet." if _flow.connected else "Your items appear here after you log in."
	for card in _items.get_children():
		_items.remove_child(card)
		card.queue_free()
	for i in range(_flow.items.size() - 1, -1, -1): # Newest first.
		_items.add_child(_item_card(_flow.items[i]))


func item_count() -> int:
	return _items.get_child_count()


static func picture_for(item: Dictionary, height: float) -> DemoPicture:
	var name_text := str(item.get("name", ""))
	var kind := DemoArt.Kind.JAR if name_text.contains("Jar") else DemoArt.Kind.LANTERN if name_text.contains("Lantern") else DemoArt.Kind.GEM
	var picture := DemoPicture.create(kind, height)
	if kind == DemoArt.Kind.LANTERN:
		picture.art_scale *= 0.85
	return picture


func _item_card(item: Dictionary) -> PanelContainer:
	var card := PanelContainer.new()
	card.theme_type_variation = "Card"
	card.clip_contents = true
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var content := DemoUi.column(2)
	card.add_child(content)
	content.add_child(picture_for(item, 66))
	for text: Label in [DemoUi.label(str(item["name"]), 16), DemoUi.label("Number " + str(item["assetId"]), 14, DemoUi.MUTED)]:
		text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		text.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		content.add_child(text)
	return card


func _panel(parent: Control, width: float) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = width
	parent.add_child(panel)
	var content := DemoUi.column(12)
	panel.add_child(content)
	return content
