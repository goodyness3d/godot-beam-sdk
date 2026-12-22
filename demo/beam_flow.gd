class_name DemoBeamFlow
extends Node
## Everything this demo does with the Beam SDK. The screens only show its state.
## This is the file to read if you want to use the SDK in your own game.

signal changed
## The reward was accepted. "item" is empty if it is not in the player's list yet.
signal claimed(item: Dictionary)

const SESSION_SECONDS := 24 * 60 * 60

## Your real game should use its own player ID here.
var player_id := ""
var simulated := true
var simulation: DemoSimulatedTransport

var connected := false
var wallet := ""
var has_session := false
var reward_ready := false
var items: Array = []
var message := ""
var message_is_error := false
var busy := false
var waiting_for_browser := false

var _live_transport: BeamTransport
var _live_opener: Callable
# Kept until the claim is settled, so a retry never sends the reward twice.
var _operation_id := ""
var _operation_signed := false


func _ready() -> void:
	_live_transport = Beam.transport
	_live_opener = Beam.url_opener
	Beam.browser_opened.connect(_on_browser_opened)


func _exit_tree() -> void:
	Beam.cancel_pending()
	Beam.transport = _live_transport
	Beam.url_opener = _live_opener


func set_simulated(on: bool) -> void:
	simulated = on
	connected = false
	wallet = ""
	has_session = false
	items = []
	_operation_id = ""
	message = ""
	message_is_error = false
	if on:
		simulation = DemoSimulatedTransport.new()
		Beam.config = BeamConfig.new()
		Beam.config.publishable_api_key = "simulated"
		Beam.config.poll_interval_seconds = 0.3
		Beam.transport = simulation
		Beam.storage = BeamStorage.new("user://demo_simulated_sessions.dat")
		Beam.url_opener = simulation.open_page
	else:
		simulation = null
		Beam.config = BeamConfig.load_from()
		Beam.transport = _live_transport
		Beam.storage = BeamStorage.new()
		Beam.url_opener = _live_opener
		if not Beam.config.get_problem().is_empty():
			message = Beam.config.get_problem()
			message_is_error = true
	changed.emit()


## Step 2: connect the player's Beam wallet.
func log_in() -> void:
	_begin("Contacting Beam…")
	var login := await Beam.connect_user(player_id)
	if not login.ok:
		_end(login.error.message, true)
		return
	await _load_player()


## Picks up a player who logged in earlier on this device. Never opens the browser.
func restore() -> void:
	if connected or busy or simulated or not Beam.config.get_problem().is_empty():
		return
	_begin("Checking for your wallet…")
	var session := await Beam.get_active_session(player_id)
	if session.ok:
		await _load_player()
	elif session.error.type == BeamError.Type.NO_SESSION:
		_end("")
	else:
		_end(session.error.message, true)


## Step 3: one approval, so that claiming does not open the browser.
func start_session() -> void:
	_begin("Contacting Beam…")
	var session := await Beam.create_session(player_id, SESSION_SECONDS)
	has_session = session.ok
	if session.ok:
		_end("Session started. Claiming no longer needs the browser.")
	else:
		_end(session.error.message, true)


## Step 4: send the reward to the player's wallet. The game pays the gas.
func claim() -> void:
	_begin("Sending your reward…")
	var result := await _send_reward()
	if not result.ok:
		if result.error.type == BeamError.Type.NO_SESSION:
			has_session = false
		_end(result.error.message, true)
		return
	if result.data["status"] != "Executed":
		_end("Beam is still processing your reward. Try again in a moment to check on it.")
		return
	_operation_id = ""
	reward_ready = false
	var new_item := await _find_new_item()
	_end("Reward claimed. You paid no gas.")
	claimed.emit(new_item)


func cancel() -> void:
	Beam.cancel_pending()


func _load_player() -> void:
	var user := await Beam.get_user(player_id)
	if not user.ok:
		_end(user.error.message, true)
		return
	connected = true
	wallet = ""
	for entry: Dictionary in user.data["wallets"]:
		if int(entry["chainId"]) == Beam.config.chain_id:
			wallet = entry["address"]
	has_session = (await Beam.get_active_session(player_id)).ok
	var problem := await _load_items()
	if problem.is_empty():
		_end("Wallet connected." if not wallet.is_empty() else "Logged in, but this player has no wallet on this chain yet.")
	else:
		_end("Logged in, but your items could not be loaded: " + problem, true)


func _send_reward() -> BeamResult:
	if _operation_id.is_empty():
		var created := await _create_reward()
		if not created.ok:
			return created
		_operation_id = created.data["id"]
		_operation_signed = false
	var result: BeamResult
	if _operation_signed:
		result = await Beam.get_operation(_operation_id)
	else:
		result = await Beam.sign_operation(player_id, _operation_id)
		_operation_signed = result.ok
	# Beam may need a few more seconds after signing.
	for attempt in 8:
		if not result.ok or result.data["status"] in ["Executed", "Rejected", "Error"]:
			break
		await get_tree().create_timer(1.5).timeout
		result = await Beam.get_operation(_operation_id)
	if result.ok and result.data["status"] in ["Rejected", "Error"]:
		result = BeamResult.fail(BeamError.Type.FAILED, "Beam could not complete this claim.")
	if not result.ok and result.error.type in [BeamError.Type.REJECTED, BeamError.Type.FAILED, BeamError.Type.NOT_FOUND]:
		_operation_id = "" # Finished without a reward: the next try starts fresh.
	return result


func _create_reward() -> BeamResult:
	var settings := ConfigFile.new()
	settings.load(BeamConfig.LOCAL_FILE)
	var contract := str(settings.get_value("demo", "contract_address", ""))
	if simulated:
		contract = DemoSimulatedTransport.CONTRACT
	if contract.is_empty():
		return BeamResult.fail(BeamError.Type.CONFIG, "Set [demo] contract_address in beam_config.local.cfg to claim on testnet.")
	if wallet.is_empty():
		return BeamResult.fail(BeamError.Type.CONFIG, "This player has no wallet on this chain yet.")
	var arguments: Array = settings.get_value("demo", "function_args", ["{wallet}", 1])
	return await Beam.create_transaction(player_id, [{
		"contractAddress": contract,
		"functionName": str(settings.get_value("demo", "function_name", "mint")),
		"functionArgs": arguments.map(func(value: Variant) -> Variant:
			return wallet if value is String and value == "{wallet}" else value),
	}])


## Returns an empty text, or what went wrong.
func _load_items() -> String:
	var result := await Beam.get_assets(player_id, {"limit": 50})
	if not result.ok:
		return result.error.message
	items = result.data["data"]
	return ""


func _find_new_item() -> Dictionary:
	var before := {}
	for item: Dictionary in items:
		before[_item_key(item)] = int(item["ownedQuantity"])
	for attempt in 4:
		if attempt > 0:
			await get_tree().create_timer(1.5).timeout
		if (await _load_items()).is_empty():
			for item: Dictionary in items:
				if int(item["ownedQuantity"]) > before.get(_item_key(item), 0):
					return item
	return {}


func _item_key(item: Dictionary) -> String:
	return "%s/%s" % [item["assetAddress"], item["assetId"]]


func _on_browser_opened(_url: String) -> void:
	waiting_for_browser = true
	message = "Waiting for the simulated page…" if simulated else "Continue in your browser, then come back here."
	changed.emit()


func _begin(text: String) -> void:
	busy = true
	message = text
	message_is_error = false
	changed.emit()


func _end(text: String, is_error: bool = false) -> void:
	busy = false
	waiting_for_browser = false
	message = text
	message_is_error = is_error
	changed.emit()
