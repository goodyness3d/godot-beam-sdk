class_name BeamClient
extends Node
## Client for Beam's Player API. Available everywhere as the "Beam" autoload.
##
## Every asynchronous method returns a [BeamResult]:
## [codeblock]
## var login := await Beam.connect_user("player-42")
## if not login.ok:
##     print(login.error.message)
## [/codeblock]

## Emitted when the player has to continue in the browser. Show a "waiting" message.
signal browser_opened(url: String)

enum AuthProvider { ANY, GOOGLE, DISCORD, APPLE }
enum SigningMode {
	AUTO, ## Use the session if there is one, otherwise open the browser.
	SESSION, ## Never open the browser; fail with NO_SESSION instead.
	BROWSER, ## Always ask the player in the browser.
}

const _PROVIDERS: Array[String] = ["Any", "Google", "Discord", "Apple"]
const _OPERATION_STATES: Array[String] = ["Pending", "Signed", "Rejected", "Executed", "Error"]

var config := BeamConfig.load_from()
var storage := BeamStorage.new()
var transport := BeamTransport.new()
## Opens a URL and returns an Error. Replace it to use an in-app browser.
var url_opener: Callable = func(url: String) -> Error: return OS.shell_open(url)

var _cancel_token := 0


## Stops waiting for the browser. Pending calls return a CANCELLED error.
func cancel_pending() -> void:
	_cancel_token += 1


# --- Players ---


## Asks the player to log in and connects them to this game.
##
## [param entity_id] is your own ID for the player (3–250 characters). Leave it empty
## to let Beam assign one; read it from [code]data.entityId[/code].
func connect_user(entity_id: String = "", provider: AuthProvider = AuthProvider.ANY) -> BeamResult:
	var token := _cancel_token
	var body := {"chainId": config.chain_id, "authProvider": _PROVIDERS[provider]}
	if not entity_id.is_empty():
		var problem := _check_entity(entity_id)
		if problem:
			return problem
		body["entityId"] = entity_id
	var created := await _call_api(HTTPClient.METHOD_POST, "/v1/connection/request", body, ["id", "url"])
	if not created.ok:
		return created
	var finished := await _finish_in_browser(created.data, "/v1/connection/request/", token)
	if finished.ok and finished.data["status"] != "Connected":
		return BeamResult.fail(BeamError.Type.FAILED, "Beam could not connect this player.")
	return finished


## Returns the player's profile, including their wallets.
func get_user(entity_id: String) -> BeamResult:
	var problem := _check_entity(entity_id)
	if problem:
		return problem
	return await _call_api(HTTPClient.METHOD_GET, "/v1/player/users/" + entity_id.uri_encode(), null, ["wallets"])


# --- Sessions ---


## Asks the player to approve a session, so that later operations need no browser.
## Also connects the player if needed. Returns a [BeamSession] in [code]data[/code];
## if a valid session already exists, returns that one without opening the browser.
##
## [param expires_in_seconds] is a suggestion the player can change; 0 leaves it to Beam.
## [param contracts] limits the session; empty means all of your game's contracts.
func create_session(entity_id: String = "", expires_in_seconds: int = 0, contracts: Array[String] = [], provider: AuthProvider = AuthProvider.ANY) -> BeamResult:
	var token := _cancel_token
	if not entity_id.is_empty():
		var existing := await get_active_session(entity_id)
		if existing.ok or existing.error.type != BeamError.Type.NO_SESSION:
			return existing
	var keys := BeamKeyPair.generate()
	if keys == null:
		return BeamResult.fail(BeamError.Type.STORAGE, "Could not create a secure session key on this device.")

	var body := {
		"address": keys.address,
		"chainId": config.chain_id,
		"authProvider": _PROVIDERS[provider],
	}
	if not entity_id.is_empty():
		body["entityId"] = entity_id
	if not contracts.is_empty():
		body["contracts"] = contracts
	if expires_in_seconds > 0:
		var expiry := int(Time.get_unix_time_from_system()) + expires_in_seconds
		body["suggestedExpiry"] = Time.get_datetime_string_from_unix_time(expiry) + ".000Z"
	var created := await _call_api(HTTPClient.METHOD_POST, "/v2/player/sessions/request", body, ["id", "url"])
	if not created.ok:
		return created
	var finished := await _finish_in_browser(created.data, "/v1/player/sessions/request/", token)
	if not finished.ok:
		return finished
	if finished.data["status"] != "Accepted":
		return BeamResult.fail(BeamError.Type.FAILED, "Beam could not create the session.")

	var final_entity := entity_id
	if finished.data.get("entityId") is String:
		final_entity = finished.data["entityId"]
	if final_entity.is_empty():
		return BeamResult.fail(BeamError.Type.BAD_RESPONSE, "Beam did not say which player approved the session.")
	if storage.write(_storage_key(final_entity), keys.get_private_hex()) != OK:
		return BeamResult.fail(BeamError.Type.STORAGE, "The session key could not be saved on this device.")
	return await get_active_session(final_entity)


## Returns the [BeamSession] usable on this device, or a NO_SESSION error.
## Always checks with Beam, because the player can revoke a session at any time.
func get_active_session(entity_id: String) -> BeamResult:
	return await _find_session(entity_id, config.chain_id)


## Asks the player to revoke this device's session, then deletes the local key.
func revoke_session(entity_id: String) -> BeamResult:
	var token := _cancel_token
	var active := await get_active_session(entity_id)
	if not active.ok:
		return active
	var body := {"address": (active.data as BeamSession).address, "chainId": config.chain_id}
	var path := "/v1/player/sessions/users/%s/revoke" % entity_id.uri_encode()
	var created := await _call_api(HTTPClient.METHOD_POST, path, body, ["id", "status", "url"])
	if not created.ok:
		return created
	var revoked := await _sign_in_browser(created.data, token)
	if revoked.ok:
		forget_session(entity_id)
	return revoked


## Deletes the local session key, for example when switching players. The session
## itself stays valid on Beam until it expires; use [method revoke_session] to end it.
func forget_session(entity_id: String) -> void:
	storage.remove(_storage_key(entity_id))


# --- Assets ---


## Lists the player's NFTs. [param options] may contain contract, limit, continuation,
## includeAttributes, sortBy and sortDirection. The items are in [code]data.data[/code].
func get_assets(entity_id: String, options: Dictionary = {}) -> BeamResult:
	var problem := _check_entity(entity_id)
	if problem:
		return problem
	var body := {"chainId": config.chain_id}
	body.merge(options, true)
	return await _call_api(HTTPClient.METHOD_POST, _assets_path(entity_id), body, ["data"])


## Lists the player's ERC-20 tokens in [code]data.data[/code].
func get_currencies(entity_id: String) -> BeamResult:
	var problem := _check_entity(entity_id)
	if problem:
		return problem
	var path := "%s/currencies?chainId=%d" % [_assets_path(entity_id), config.chain_id]
	return await _call_api(HTTPClient.METHOD_GET, path, null, ["data"])


## Returns the player's BEAM balance in [code]data.nativeTokenBalance[/code].
func get_native_balance(entity_id: String) -> BeamResult:
	var problem := _check_entity(entity_id)
	if problem:
		return problem
	var path := "%s/native?chainId=%d" % [_assets_path(entity_id), config.chain_id]
	return await _call_api(HTTPClient.METHOD_GET, path, null, ["nativeTokenBalance"])


# --- Operations ---


## Creates an operation that calls up to nine contract functions. Nothing happens until
## it is signed with [method sign_operation]. Your game pays the gas unless
## [param sponsor] is false.
##
## Each interaction: [code]{"contractAddress": "0x…", "functionName": "mint",
## "functionArgs": [], "value": "0"}[/code]; the last two are optional.
func create_transaction(entity_id: String, interactions: Array[Dictionary], sponsor: bool = true) -> BeamResult:
	var problem := _check_entity(entity_id)
	if problem:
		return problem
	if interactions.is_empty() or interactions.size() > 9:
		return BeamResult.fail(BeamError.Type.INVALID_INPUT, "A transaction needs 1 to 9 interactions.")
	for interaction in interactions:
		if not (interaction.has("contractAddress") and interaction.has("functionName")):
			return BeamResult.fail(BeamError.Type.INVALID_INPUT, "Each interaction needs contractAddress and functionName.")
	var body := {"interactions": interactions, "sponsor": sponsor, "chainId": config.chain_id}
	return await _call_api(HTTPClient.METHOD_POST, "/v1/player/transactions/users/" + entity_id.uri_encode(), body, ["id", "status", "url"])


## Creates an operation that transfers NFTs. Sign it with [method sign_operation].
##
## Each transfer: [code]{"assetAddress": "0x…", "assetId": "1", "amountToTransfer": 1}[/code]
## plus receiverEntityId or receiverWalletAddress.
func create_asset_transfer(entity_id: String, transfers: Array[Dictionary], sponsor: bool = true) -> BeamResult:
	var problem := _check_entity(entity_id)
	if problem:
		return problem
	if transfers.is_empty():
		return BeamResult.fail(BeamError.Type.INVALID_INPUT, "There is nothing to transfer.")
	for transfer in transfers:
		if not (transfer.has("assetAddress") and transfer.has("assetId")
				and (transfer.has("receiverEntityId") or transfer.has("receiverWalletAddress"))):
			return BeamResult.fail(BeamError.Type.INVALID_INPUT, "Each transfer needs assetAddress, assetId and a receiver.")
	var body := {"assets": transfers, "sponsor": sponsor, "chainId": config.chain_id}
	return await _call_api(HTTPClient.METHOD_POST, _assets_path(entity_id) + "/transfer-asset", body, ["id", "status", "url"])


func get_operation(operation_id: String) -> BeamResult:
	if operation_id.is_empty():
		return BeamResult.fail(BeamError.Type.INVALID_INPUT, "operation_id is empty.")
	return await _call_api(HTTPClient.METHOD_GET, "/v1/player/operation/" + operation_id.uri_encode(), null, ["id", "status", "url"])


## Signs an operation with the player's session, or in the browser.
##
## On success, [code]data.status[/code] is "Executed", "Signed" or "Pending". If it is
## "Pending", Beam accepted the signature but has not finished: check again later with
## [method get_operation].
func sign_operation(entity_id: String, operation_id: String, mode: SigningMode = SigningMode.AUTO) -> BeamResult:
	var token := _cancel_token
	var problem := _check_entity(entity_id)
	if problem:
		return problem
	var fetched := await get_operation(operation_id)
	if not fetched.ok:
		return fetched
	var operation: Dictionary = fetched.data
	if operation["status"] == "Executed":
		return fetched
	if mode != SigningMode.BROWSER:
		if _is_session_signable(operation):
			var chain := int(operation.get("chainId", config.chain_id))
			var session := await _find_session(entity_id, chain)
			if session.ok:
				return await _sign_with_session(entity_id, operation)
			if session.error.type != BeamError.Type.NO_SESSION or mode == SigningMode.SESSION:
				return session
		elif mode == SigningMode.SESSION:
			return BeamResult.fail(BeamError.Type.INVALID_INPUT, "This operation can only be signed in the browser.")
	if token != _cancel_token:
		return _cancelled()
	return await _sign_in_browser(operation, token)


# --- Internals ---


func _assets_path(entity_id: String) -> String:
	return "/v1/player/assets/users/" + entity_id.uri_encode()


func _storage_key(entity_id: String) -> String:
	return "%s|%s" % [config.get_base_url(), entity_id]


func _check_entity(entity_id: String) -> BeamResult:
	if entity_id.length() < 3 or entity_id.length() > 250:
		return BeamResult.fail(BeamError.Type.INVALID_INPUT, "entity_id must be 3 to 250 characters long.")
	return null


func _cancelled() -> BeamResult:
	return BeamResult.fail(BeamError.Type.CANCELLED, "Cancelled.")


func _find_session(entity_id: String, chain_id: int) -> BeamResult:
	var problem := _check_entity(entity_id)
	if problem:
		return problem
	var none := BeamResult.fail(BeamError.Type.NO_SESSION, "There is no active session on this device.")
	var keys := BeamKeyPair.from_private_hex(storage.read(_storage_key(entity_id)))
	if keys == null:
		return none
	var path := "/v2/player/sessions/users/%s/%s/active?chainId=%d" % [entity_id.uri_encode(), keys.address, chain_id]
	var response := await _call_api(HTTPClient.METHOD_GET, path)
	if not response.ok:
		return none if response.error.type == BeamError.Type.NOT_FOUND else response
	if not response.data.get("session") is Dictionary:
		return none
	var session := BeamSession.from_api(entity_id, response.data["session"])
	if session == null:
		return BeamResult.fail(BeamError.Type.BAD_RESPONSE, "Beam returned an incomplete session.")
	if not session.is_active() or session.address.to_lower() != keys.address.to_lower():
		return none
	return BeamResult.success(session)


## A session can only sign when every action comes with something to sign.
func _is_session_signable(operation: Dictionary) -> bool:
	if not operation.get("actions") is Array or operation["actions"].is_empty():
		return false
	for action: Variant in operation["actions"]:
		if not action is Dictionary or action.get("type") == "SessionRevoke" or not action.get("signature") is Dictionary:
			return false
	return true


func _sign_with_session(entity_id: String, operation: Dictionary) -> BeamResult:
	var keys := BeamKeyPair.from_private_hex(storage.read(_storage_key(entity_id)))
	if keys == null:
		return BeamResult.fail(BeamError.Type.NO_SESSION, "The session key is no longer on this device.")
	var signed: Array[Dictionary] = []
	for action: Dictionary in operation["actions"]:
		var request: Dictionary = action["signature"]
		var signature := ""
		match request.get("type"):
			"Message":
				var message := BeamKeyPair.decode_hex(str(request.get("data", "")))
				if not message.is_empty():
					signature = keys.sign_message(message)
			"TypedData":
				signature = keys.sign_hash(BeamKeyPair.decode_hex(str(request.get("hash", ""))))
		if signature.is_empty():
			return BeamResult.fail(BeamError.Type.BAD_RESPONSE, "Beam sent something to sign that this SDK does not understand.")
		signed.append({"id": str(action.get("id", "")), "signature": signature})
	var path := "/v1/player/operation/" + str(operation["id"]).uri_encode()
	var response := await _call_api(HTTPClient.METHOD_PATCH, path, {"status": "Pending", "actions": signed}, ["id", "status"])
	return _check_operation(response)


func _sign_in_browser(operation: Dictionary, token: int) -> BeamResult:
	# When an operation that already failed is retried, wait until it changes.
	var status_before: String = operation["status"]
	var updated_before: Variant = operation.get("updatedAt")
	var is_waiting := func(latest: Dictionary) -> bool:
		return latest["status"] == "Pending" or (
			status_before != "Pending" and latest.get("updatedAt") == updated_before)
	return _check_operation(await _finish_in_browser(operation, "/v1/player/operation/", token, is_waiting))


func _check_operation(result: BeamResult) -> BeamResult:
	if not result.ok:
		return result
	match result.data["status"]:
		"Rejected":
			return BeamResult.fail(BeamError.Type.REJECTED, "The player declined this operation.")
		"Error":
			return BeamResult.fail(BeamError.Type.FAILED, "Beam could not complete this operation.")
	if not result.data["status"] in _OPERATION_STATES:
		return BeamResult.fail(BeamError.Type.BAD_RESPONSE, "Unknown operation status: %s" % result.data["status"])
	return result


## Opens request.url, then polls until the request is no longer waiting.
func _finish_in_browser(request: Dictionary, poll_path: String, token: int, is_waiting := Callable()) -> BeamResult:
	if token != _cancel_token:
		return _cancelled()
	var url: String = request["url"]
	if not url.begins_with("https://"):
		return BeamResult.fail(BeamError.Type.BAD_RESPONSE, "Beam returned a login address that is not secure.")
	if url_opener.call(url) != OK:
		return BeamResult.fail(BeamError.Type.FAILED, "The browser could not be opened.")
	browser_opened.emit(url)

	var deadline := Time.get_ticks_msec() + int(config.browser_timeout_seconds * 1000.0)
	while Time.get_ticks_msec() < deadline:
		await get_tree().create_timer(config.poll_interval_seconds, true, false, true).timeout
		if token != _cancel_token:
			return _cancelled()
		var response := await _call_api(HTTPClient.METHOD_GET, poll_path + str(request["id"]).uri_encode(), null, ["status"])
		if token != _cancel_token:
			return _cancelled()
		if not response.ok:
			if response.error.is_transient():
				continue # A brief network drop should not end the login.
			return response
		var waiting: bool = is_waiting.call(response.data) if is_waiting.is_valid() else response.data["status"] == "Pending"
		if not waiting:
			return response
	return BeamResult.fail(BeamError.Type.TIMED_OUT, "Timed out waiting for the browser.")


func _call_api(method: HTTPClient.Method, path: String, body: Variant = null, required: Array[String] = []) -> BeamResult:
	var problem := config.get_problem()
	if not problem.is_empty():
		return BeamResult.fail(BeamError.Type.CONFIG, problem)
	var headers := PackedStringArray(["accept: application/json", "x-api-key: " + config.publishable_api_key])
	var payload := ""
	if body != null:
		headers.append("Content-Type: application/json")
		payload = JSON.stringify(body)
	var response: Dictionary = await transport.send(
		self, method, config.get_base_url() + path, headers, payload, config.request_timeout_seconds)
	if response["result"] != HTTPRequest.RESULT_SUCCESS:
		return BeamResult.fail(BeamError.Type.NETWORK, "Could not reach Beam. Check the internet connection.")

	var status: int = response["status"]
	var json := JSON.new()
	var parsed: Variant = json.data if json.parse(response["body"]) == OK else null
	if status < 200 or status >= 300:
		return BeamResult.failure(BeamError.from_response(status, parsed))
	if not parsed is Dictionary:
		return BeamResult.fail(BeamError.Type.BAD_RESPONSE, "Beam's response was not a JSON object.")
	for field in required:
		var value: Variant = parsed.get(field)
		if value == null or (field in ["id", "url", "status"] and not value is String):
			return BeamResult.fail(BeamError.Type.BAD_RESPONSE, "Beam's response has no valid \"%s\"." % field)
	return BeamResult.success(parsed)
