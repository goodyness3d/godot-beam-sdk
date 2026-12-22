class_name DemoGame
extends Control
## Firefly Jar: switches between screens and runs the round.
## All use of the Beam SDK is in beam_flow.gd.

const JAR_GOAL := 10

## Where the best score, sound setting and player ID are kept.
var save_path := "user://demo_player.cfg"
var flow := DemoBeamFlow.new()
var field := FireflyField.new()
var menu: DemoMenuScreen
var how_to: DemoHowToScreen
var hud: DemoHud
var pause: DemoPauseScreen
var results: DemoResultsScreen
var wallet: DemoWalletScreen
var simulated_page: DemoSimulatedPage
var owned: DemoOwnedScreen
var best := 0

var _backdrop := DemoBackdrop.new()
var _sounds := DemoSounds.new()
var _screens: Array[Control] = []
var _save := ConfigFile.new()


func _ready() -> void:
	theme = DemoUi.make_theme()
	_save.load(save_path)
	best = int(_save.get_value("player", "best", 0))
	_sounds.muted = bool(_save.get_value("player", "muted", false))
	flow.player_id = _load_player_id()
	add_child(_sounds)
	add_child(flow)
	add_child(_backdrop)
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(field)
	field.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	field.mouse_filter = Control.MOUSE_FILTER_IGNORE

	menu = DemoMenuScreen.new(self)
	how_to = DemoHowToScreen.new(self)
	hud = DemoHud.new(self)
	pause = DemoPauseScreen.new(self)
	results = DemoResultsScreen.new(self)
	wallet = DemoWalletScreen.new(self)
	simulated_page = DemoSimulatedPage.new(flow)
	owned = DemoOwnedScreen.new(self)
	_screens = [menu, how_to, hud, results, wallet, pause, simulated_page, owned]
	for screen in _screens:
		add_child(screen)
		screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		screen.hide()

	field.countdown_changed.connect(_on_countdown)
	field.firefly_caught.connect(_on_firefly_caught)
	field.moth_touched.connect(_on_moth_touched)
	field.final_seconds.connect(func(_seconds: int) -> void: _sounds.play("tick"))
	field.round_finished.connect(_on_round_finished)
	flow.changed.connect(_on_flow_changed)
	flow.claimed.connect(_on_claimed)
	flow.set_simulated(Beam.config.publishable_api_key.is_empty())
	show_menu()


func _process(_delta: float) -> void:
	if field.is_active():
		hud.refresh(field)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready():
		pause_round()


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"):
		return
	get_viewport().set_input_as_handled()
	if pause.visible:
		resume_round()
	elif field.is_active():
		pause_round()
	elif owned.visible:
		close_owned()
	elif how_to.visible or results.visible or (wallet.visible and not flow.busy):
		show_menu()


# --- Screens ---


func show_menu() -> void:
	field.stop()
	menu.refresh(best, _sounds.muted, flow.simulated)
	_show_only(menu, menu.play)


func show_how_to() -> void:
	_show_only(how_to, how_to.play)


func show_wallet() -> void:
	wallet.refresh()
	_show_only(wallet, wallet.action if flow.reward_ready else wallet.play)
	flow.restore()


func toggle_sound() -> void:
	_sounds.muted = not _sounds.muted
	_save.set_value("player", "muted", _sounds.muted)
	_save.save(save_path)
	menu.refresh(best, _sounds.muted, flow.simulated)


func close_owned() -> void:
	owned.hide()
	show_wallet()


func quit() -> void:
	_sounds.queue_free()
	await get_tree().create_timer(0.1).timeout # Let the audio thread let go of the music.
	get_tree().quit()


# --- The round ---


func start_round() -> void:
	_show_only(hud, null)
	_backdrop.ambient = false
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN if DisplayServer.get_name() != "headless" else Input.MOUSE_MODE_VISIBLE
	field.start_round()
	hud.refresh(field)


func pause_round() -> void:
	if not field.is_active() or field.paused:
		return
	field.paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_show_over(pause, pause.resume)


func resume_round() -> void:
	pause.hide()
	field.paused = false
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN if DisplayServer.get_name() != "headless" else Input.MOUSE_MODE_VISIBLE


func _on_countdown(number: int) -> void:
	hud.show_countdown(number)
	_sounds.play("tick" if number > 0 else "go")


func _on_firefly_caught(streak: int) -> void:
	hud.pulse(DemoUi.GLOW)
	_sounds.play("catch", minf(1.0 + 0.05 * (streak - 1), 1.6))


func _on_moth_touched() -> void:
	hud.pulse(DemoUi.ROSE)
	_sounds.play("moth")


func _on_round_finished(score: int) -> void:
	var is_new_best := score > best
	if is_new_best:
		best = score
		_save.set_value("player", "best", best)
		_save.save(save_path)
	if score >= JAR_GOAL:
		flow.reward_ready = true
	_sounds.play("win" if score >= JAR_GOAL else "lose")
	results.refresh(field, score, best, is_new_best, flow.reward_ready)
	_show_only(results, results.claim if flow.reward_ready else results.again)


# --- Beam ---


func _on_flow_changed() -> void:
	if flow.simulation != null and not flow.simulation.page_opened.is_connected(_on_page_opened):
		flow.simulation.page_opened.connect(_on_page_opened)
	if not flow.busy:
		simulated_page.hide()


func _on_page_opened(page: String) -> void:
	simulated_page.open(page)
	_show_over(simulated_page, simulated_page.buttons[0])


func _on_claimed(item: Dictionary) -> void:
	_sounds.play("owned")
	owned.open(item, flow.wallet, flow.simulated)
	_show_over(owned, owned.done)


# --- Helpers ---


func _show_only(screen: Control, focus: Button) -> void:
	for other in _screens:
		if other != screen:
			other.hide()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_backdrop.ambient = true
	if screen != hud and not is_same(screen, menu):
		_sounds.play("click")
	_show_over(screen, focus)


## Fades a screen in, on top of whatever is there.
func _show_over(screen: Control, focus: Button) -> void:
	screen.modulate.a = 0.0
	screen.show()
	var tween := screen.create_tween()
	tween.tween_property(screen, "modulate:a", 1.0, 0.22)
	if focus != null:
		focus.grab_focus(true) # Ready for the keyboard, without a visible outline yet.


func _load_player_id() -> String:
	var id := str(_save.get_value("player", "id", ""))
	if id.is_empty():
		id = "godot-demo-" + Crypto.new().generate_random_bytes(8).hex_encode()
		_save.set_value("player", "id", id)
		_save.save(save_path)
	return id
