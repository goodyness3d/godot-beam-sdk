extends BeamTestSuite
## Presses the demo's own buttons in simulated mode.

const SAVE := "user://test_demo_player.cfg"

var game: DemoGame


func _ready() -> void:
	_delete(SAVE)
	game = (load("res://demo/demo.tscn") as PackedScene).instantiate()
	game.save_path = SAVE # Never touch the player's own best score.
	add_child(game)
	game.flow.set_simulated(true)
	Beam.storage = BeamStorage.new("user://test_demo_sessions.dat")
	Beam.config.poll_interval_seconds = 0.01


func _exit_tree() -> void:
	_delete(SAVE)
	_delete("user://test_demo_sessions.dat")


func test_menu_to_claim() -> void:
	check(game.menu.visible, "starts at the main menu")
	game.menu.how_to.pressed.emit()
	check(game.how_to.visible and not game.menu.visible, "how to play opens")
	game.how_to.play.pressed.emit()
	check(game.hud.visible and game.field.countdown > 0.0, "countdown runs")
	await _finish_round(DemoGame.JAR_GOAL)
	check(game.results.visible and game.results.claim.visible, "results offer the claim")
	check_equal(game.best, DemoGame.JAR_GOAL, "best score")

	game.results.claim.pressed.emit()
	var wallet := game.wallet
	check(wallet.visible, "wallet screen")
	check_equal(wallet.action.text, "Log in with Beam", "step 2")
	wallet.action.pressed.emit()
	await _wait_for(func() -> bool: return game.simulated_page.visible, "login page")
	check(wallet.back.disabled, "cannot leave while waiting")
	game.simulated_page.buttons[0].pressed.emit()
	await _wait_until_idle()
	check_equal(game.flow.wallet, DemoSimulatedTransport.WALLET, "wallet address")
	check_equal(wallet._address.text, "0x5e11…beef", "shortened address on screen")
	check(wallet._badge.visible, "labelled as simulated")
	check_equal(wallet.item_count(), 1, "starting items")

	check_equal(wallet.action.text, "Start a session", "step 3")
	wallet.action.pressed.emit()
	await _wait_for(func() -> bool: return game.simulated_page.visible, "session page")
	game.simulated_page.buttons[0].pressed.emit()
	await _wait_until_idle()

	check_equal(wallet.action.text, "Claim the jar", "step 4")
	wallet.action.pressed.emit()
	await _wait_until_idle()
	check(not game.simulated_page.visible, "claim needs no page")
	check(game.owned.visible, "ownership message: " + game.flow.message)
	check_equal(game.owned._title.text, "You now own this item", "title")
	check_equal(game.owned._name.text, "Firefly Jar, number 2", "item")
	check(game.owned._badge.visible, "ownership labelled as simulated")
	game.owned.done.pressed.emit()
	check_equal(wallet.item_count(), 2, "item is listed")
	check(not game.flow.reward_ready and not wallet.action.visible, "one claim per jar")
	check_equal(wallet.play.theme_type_variation, &"PrimaryButton", "playing is the next step again")


func test_low_score_wins_nothing() -> void:
	game.menu.play.pressed.emit()
	await _finish_round(DemoGame.JAR_GOAL - 1)
	check(not game.results.claim.visible, "no claim")
	check(not game.flow.reward_ready, "no reward")


func test_pause() -> void:
	game.start_round()
	game.field.countdown = 0.0
	game.hud.pause.pressed.emit()
	var left := game.field.time_left
	for i in 5:
		await get_tree().process_frame
	check(game.pause.visible, "pause screen")
	check_equal(game.field.time_left, left, "clock stopped")
	game.pause.resume.pressed.emit()
	for i in 3:
		await get_tree().process_frame
	check(game.field.time_left < left and not game.pause.visible, "clock runs again")
	game.pause_round()
	game.pause.menu.pressed.emit()
	check(game.menu.visible and not game.field.is_active(), "back to the menu")


func test_catching_and_moths() -> void:
	var field := game.field
	game.start_round()
	field.countdown = 0.0
	field.score = 5
	field._lantern = Vector2(400, 300)
	for bug in field._bugs:
		bug["position"] = Vector2(900, 500)
	# A fast sweep must catch what it passes over.
	field._bugs[0]["position"] = Vector2(300, 300)
	field._check_touch(0, Vector2(200, 300))
	check_equal([field.score, field.caught], [6, 1], "firefly adds one")
	var moth := FireflyField.FIREFLIES
	field._bugs[moth]["position"] = Vector2(400, 300)
	field._check_touch(moth, field._lantern)
	field._check_touch(moth, field._lantern)
	check_equal([field.score, field.moths_hit], [3, 1], "moth costs three, once")
	field._stunned = 0.0
	field.score = 1
	field._check_touch(moth, field._lantern)
	check_equal(field.score, 0, "never below zero")


func test_cancel_and_decline() -> void:
	game.show_wallet()
	game.wallet.action.pressed.emit()
	await _wait_for(func() -> bool: return game.simulated_page.visible, "login page")
	game.simulated_page.buttons.back().pressed.emit()
	await _wait_until_idle()
	check(not game.flow.connected, "cancelled login")
	check(game.wallet.visible and not game.wallet.action.disabled, "can try again")
	await _approve_next()
	check(game.flow.connected, "second try works")
	game.wallet.action.pressed.emit()
	await _wait_for(func() -> bool: return game.simulated_page.visible, "session page")
	game.simulated_page.buttons.back().pressed.emit()
	await _wait_until_idle()
	check(not game.flow.has_session and game.flow.message_is_error, "declined session")


func test_live_mode_without_key_explains_itself() -> void:
	if FileAccess.file_exists(BeamConfig.LOCAL_FILE):
		check(true, "skipped: this project has a real key")
		return
	game.show_wallet()
	game.wallet.simulate.button_pressed = false
	check(game.flow.message.contains("beam_config.local.cfg"), "tells what to do")
	check(not game.wallet._badge.visible, "not labelled as simulated")


## If the answer to a claim is lost, trying again must not send a second jar.
func test_lost_answer_does_not_claim_twice() -> void:
	game.flow.reward_ready = true
	game.show_wallet()
	await _approve_next()
	await _approve_next()
	var flaky := FlakyTransport.new()
	flaky.inner = game.flow.simulation
	Beam.transport = flaky
	game.wallet.action.pressed.emit()
	await _wait_until_idle()
	check(game.flow.message_is_error and game.flow.reward_ready, "the first try reports the problem")
	game.wallet.action.pressed.emit()
	await _wait_until_idle()
	check(game.owned.visible, "the second try finds the jar")
	check_equal(game.flow.items.size(), 2, "one jar only")


## Performs the signing request, but loses its answer once.
class FlakyTransport extends BeamTransport:
	var inner: BeamTransport
	var _failed := false

	func send(owner: Node, method: HTTPClient.Method, url: String, headers: PackedStringArray, body: String, timeout: float) -> Dictionary:
		var response: Dictionary = await inner.send(owner, method, url, headers, body, timeout)
		if method == HTTPClient.METHOD_PATCH and not _failed:
			_failed = true
			return {"result": HTTPRequest.RESULT_CONNECTION_ERROR, "status": 0, "body": ""}
		return response


func _approve_next() -> void:
	game.wallet.action.pressed.emit()
	await _wait_for(func() -> bool: return game.simulated_page.visible, "page")
	game.simulated_page.buttons[0].pressed.emit()
	await _wait_until_idle()


func _finish_round(score: int) -> void:
	game.field.countdown = 0.0
	game.field._bugs.clear()
	game.field.score = score
	game.field.time_left = 0.001
	for i in 3:
		await get_tree().process_frame


func _wait_until_idle() -> void:
	await _wait_for(func() -> bool: return not game.flow.busy, "finished")


func _wait_for(condition: Callable, what: String) -> void:
	var deadline := Time.get_ticks_msec() + 10000
	while not condition.call() and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	check(condition.call(), "timed out: " + what)


func _delete(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
