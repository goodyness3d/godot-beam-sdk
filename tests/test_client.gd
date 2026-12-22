extends BeamTestSuite

const E := "player-1"
const CONNECT := "POST /v1/connection/request"
const CONNECT_POLL := "GET /v1/connection/request/c1"
const SESSION := "POST /v2/player/sessions/request"
const SESSION_POLL := "GET /v1/player/sessions/request/s1"
const OP := "GET /v1/player/operation/op1"
const OP_PATCH := "PATCH /v1/player/operation/op1"
const URL := "https://identity.beta.onbeam.com/x"
const HASH := "0xabababababababababababababababababababababababababababababababab"

var beam: BeamClient
var api: BeamMockTransport
var opened: Array[String] = []
var _path := "user://test_sessions_%d.dat" % OS.get_process_id()


func _ready() -> void:
	beam = BeamClient.new()
	beam.config = BeamConfig.new()
	beam.config.publishable_api_key = "test-key"
	beam.config.poll_interval_seconds = 0.001
	beam.config.browser_timeout_seconds = 5.0
	api = BeamMockTransport.new()
	beam.transport = api
	beam.storage = BeamStorage.new(_path)
	beam.url_opener = func(url: String) -> Error:
		opened.append(url)
		return OK
	add_child(beam)


func _exit_tree() -> void:
	if FileAccess.file_exists(_path):
		DirAccess.remove_absolute(_path)


# --- Settings and errors ---


func test_autoload_is_registered() -> void:
	check(get_node_or_null("/root/Beam") is BeamClient, "autoload exists")


func test_defaults_are_testnet() -> void:
	var config := BeamConfig.new()
	check_equal(config.get_base_url(), "https://api.beta.onbeam.com", "base URL")
	check_equal(config.chain_id, 13337, "chain")


func test_missing_key_sends_nothing() -> void:
	beam.config.publishable_api_key = ""
	check_error(await beam.connect_user(E), BeamError.Type.CONFIG, "no key")
	check_equal(api.requests.size(), 0, "requests")


func test_mainnet_on_beta_is_refused() -> void:
	beam.config.chain_id = BeamConfig.BEAM_MAINNET
	check_error(await beam.get_user(E), BeamError.Type.CONFIG, "mainnet on beta")


func test_errors_are_typed() -> void:
	var cases := {
		400: BeamError.Type.API, 401: BeamError.Type.UNAUTHORIZED, 403: BeamError.Type.UNAUTHORIZED,
		404: BeamError.Type.NOT_FOUND, 429: BeamError.Type.RATE_LIMITED, 503: BeamError.Type.SERVER,
		302: BeamError.Type.BAD_RESPONSE,
	}
	for status: int in cases:
		api = BeamMockTransport.new()
		beam.transport = api
		api.on("GET /v1/player/users/" + E, {"status": status, "message": "why", "error": "some-code", "traceId": "t1"}, status)
		var result := await beam.get_user(E)
		check_error(result, cases[status], "HTTP %d" % status)
		check_equal([result.error.message, result.error.api_code, result.error.trace_id, result.error.http_status], ["why", "some-code", "t1", status], "details")


func test_malformed_responses() -> void:
	for body: Variant in ["<html>", "", "[]", "null", {"unexpected": 1}, {"wallets": null}]:
		api = BeamMockTransport.new()
		beam.transport = api
		api.on("GET /v1/player/users/" + E, body)
		check_error(await beam.get_user(E), BeamError.Type.BAD_RESPONSE, str(body))
	api.on("GET /v1/player/users/html-error", "<html>Bad gateway</html>", 502)
	check_error(await beam.get_user("html-error"), BeamError.Type.SERVER, "HTML error page")


func test_network_failure() -> void:
	api.on_network_failure("GET /v1/player/users/" + E)
	check_error(await beam.get_user(E), BeamError.Type.NETWORK, "offline")


# --- Login ---


func test_connect_user() -> void:
	_mock_connect(["Pending", "Pending", "Connected"])
	var result := await beam.connect_user(E, BeamClient.AuthProvider.GOOGLE)
	check(result.ok, "ok: %s" % result.error)
	check_equal(result.data["entityId"], E, "entity")
	check_equal(opened, [URL], "opened")
	check_equal(api.count(CONNECT_POLL), 3, "polls")
	check_equal(api.body_of(CONNECT), {"entityId": E, "authProvider": "Google", "chainId": 13337.0}, "body")
	check(api.requests[0]["headers"].has("x-api-key: test-key"), "key header")


func test_connect_without_entity_omits_it() -> void:
	_mock_connect(["Connected"])
	check((await beam.connect_user()).ok, "ok")
	check(not api.body_of(CONNECT).has("entityId"), "no entityId")


func test_connect_failures() -> void:
	check_error(await beam.connect_user("ab"), BeamError.Type.INVALID_INPUT, "short ID")
	_mock_connect(["Error"])
	check_error(await beam.connect_user(E), BeamError.Type.FAILED, "Beam error")


func test_unsafe_url_is_not_opened() -> void:
	api.on(CONNECT, {"id": "c1", "url": "file:///C:/Windows/System32/calc.exe"})
	check_error(await beam.connect_user(E), BeamError.Type.BAD_RESPONSE, "file URL")
	check_equal(opened.size(), 0, "opened")


func test_browser_cannot_open() -> void:
	_mock_connect(["Connected"])
	beam.url_opener = func(_url: String) -> Error: return FAILED
	check_error(await beam.connect_user(E), BeamError.Type.FAILED, "no browser")


func test_polling_survives_brief_outage() -> void:
	api.on(CONNECT, {"id": "c1", "url": URL})
	api.on_network_failure(CONNECT_POLL)
	api.on(CONNECT_POLL, {}, 503)
	api.on(CONNECT_POLL, {"id": "c1", "status": "Connected", "entityId": E})
	check((await beam.connect_user(E)).ok, "recovered")


func test_polling_stops_on_permanent_error() -> void:
	api.on(CONNECT, {"id": "c1", "url": URL})
	api.on(CONNECT_POLL, {}, 404)
	check_error(await beam.connect_user(E), BeamError.Type.NOT_FOUND, "gone")


func test_timeout_and_cancel() -> void:
	_mock_connect(["Pending"])
	beam.config.browser_timeout_seconds = 0.05
	check_error(await beam.connect_user(E), BeamError.Type.TIMED_OUT, "timeout")
	beam.config.browser_timeout_seconds = 5.0
	api.on_request = func(route: String) -> void:
		if route == CONNECT_POLL:
			beam.cancel_pending()
	check_error(await beam.connect_user(E), BeamError.Type.CANCELLED, "cancel")


func test_cancel_before_browser_opens() -> void:
	_mock_connect(["Pending"])
	api.on_request = func(_route: String) -> void: beam.cancel_pending()
	check_error(await beam.connect_user(E), BeamError.Type.CANCELLED, "cancel")
	check_equal(opened.size(), 0, "opened")


# --- Sessions ---


func test_create_session() -> void:
	_mock_session(E)
	var contracts: Array[String] = ["0x01"]
	var result := await beam.create_session(E, 3600, contracts)
	check(result.ok, "ok: %s" % result.error)
	var session: BeamSession = result.data
	check_equal(session.entity_id, E, "entity")
	check(session.is_active(), "active")
	var body := api.body_of(SESSION)
	check_equal(body["address"], session.address, "registered address")
	check_equal(body["contracts"], ["0x01"], "contracts")
	check(absf(BeamSession.parse_time(body["suggestedExpiry"]) - Time.get_unix_time_from_system() - 3600.0) < 5.0, "expiry")
	check(not JSON.stringify(api.requests).contains(_saved_key(E).trim_prefix("0x")), "private key never sent")
	# A second call reuses it without the browser.
	check((await beam.create_session(E)).ok, "reuse")
	check_equal(opened.size(), 1, "browser opened once")


func test_create_session_with_assigned_entity() -> void:
	_mock_session("0xassigned")
	var result := await beam.create_session()
	check(result.ok, "ok: %s" % result.error)
	check_equal(result.data.entity_id, "0xassigned", "entity")
	check(not _saved_key("0xassigned").is_empty(), "stored under assigned ID")


func test_failed_session_keeps_nothing() -> void:
	api.on(SESSION, {"id": "s1", "url": URL})
	api.on(SESSION_POLL, {"id": "s1", "status": "Error", "entityId": E})
	check_error(await beam.create_session(E), BeamError.Type.FAILED, "error status")
	check(_saved_key(E).is_empty(), "no key stored")


func test_outage_does_not_replace_session() -> void:
	var keys := _store_key(E)
	api.on_network_failure(_active_route(E, keys.address))
	check_error(await beam.create_session(E), BeamError.Type.NETWORK, "offline")
	check_equal(_saved_key(E), keys.get_private_hex(), "key kept")


func test_unusable_sessions() -> void:
	check_error(await beam.get_active_session(E), BeamError.Type.NO_SESSION, "nothing stored")
	var keys := _store_key(E)
	var route := _active_route(E, keys.address)
	var bad := {
		"null": {"session": null},
		"missing": {},
		"expired": {"session": _session_data(keys.address, -7200, -3600)},
		"future": {"session": _session_data(keys.address, 3600, 7200)},
		"other key": {"session": _session_data("0x" + "11".repeat(20), -60, 3600)},
	}
	for name: String in bad:
		api = BeamMockTransport.new()
		beam.transport = api
		api.on(route, bad[name])
		check_error(await beam.get_active_session(E), BeamError.Type.NO_SESSION, name)
	api = BeamMockTransport.new()
	beam.transport = api
	api.on(route, {"session": {"id": "s1"}})
	check_error(await beam.get_active_session(E), BeamError.Type.BAD_RESPONSE, "incomplete")


func test_revoke_and_forget() -> void:
	var keys := _mock_active_session(E)
	api.on("POST /v1/player/sessions/users/%s/revoke" % E, _operation("Pending", [{"id": "a", "type": "SessionRevoke"}]))
	api.on(OP, _operation("Executed"))
	var result := await beam.revoke_session(E)
	check(result.ok, "ok: %s" % result.error)
	check_equal(api.body_of("POST /v1/player/sessions/users/%s/revoke" % E)["address"].to_lower(), keys.address.to_lower(), "address")
	check_equal(opened.size(), 1, "player confirms in browser")
	check(_saved_key(E).is_empty(), "key deleted")


func test_storage() -> void:
	_store_key(E)
	var raw := FileAccess.get_file_as_bytes(_path).hex_encode()
	check(not raw.contains(_saved_key(E).to_utf8_buffer().hex_encode()), "not stored as plain text")
	var broken := FileAccess.open(_path, FileAccess.WRITE)
	broken.store_string("damaged")
	broken.close()
	check_equal(beam.storage.read("anything"), "", "damaged file reads as empty")
	check_equal(beam.storage.write("k", "v"), OK, "damaged file is replaced")
	check_equal(beam.storage.read("k"), "v", "read back")


# --- Assets ---


func test_assets() -> void:
	api.on("POST /v1/player/assets/users/a%2Fb%20c", {"data": [{"name": "Lamp", "assetId": "7"}]})
	var result := await beam.get_assets("a/b c", {"limit": 5})
	check(result.ok, "ok: %s" % result.error)
	check_equal(result.data["data"][0]["assetId"], "7", "asset")
	check_equal(api.requests[0]["body"], {"chainId": 13337.0, "limit": 5.0}, "body")


func test_balances() -> void:
	api.on("GET /v1/player/assets/users/%s/currencies" % E, {"data": []})
	api.on("GET /v1/player/assets/users/%s/native" % E, {"nativeTokenBalance": {"symbol": "BEAM", "balance": "123456789012345678901"}})
	check((await beam.get_currencies(E)).ok, "currencies")
	var native := await beam.get_native_balance(E)
	check_equal(native.data["nativeTokenBalance"]["balance"], "123456789012345678901", "large balance stays exact")
	check(api.requests[0]["url"].ends_with("?chainId=13337"), "chain in query")


# --- Operations ---


func test_create_operations() -> void:
	api.on("POST /v1/player/transactions/users/" + E, _operation("Pending"), 201)
	var calls: Array[Dictionary] = [{"contractAddress": "0x01", "functionName": "mint", "functionArgs": ["0x02", 1]}]
	check((await beam.create_transaction(E, calls)).ok, "transaction")
	check_equal(api.requests[0]["body"]["sponsor"], true, "sponsored by default")
	api.on("POST /v1/player/assets/users/%s/transfer-asset" % E, _operation("Pending"), 201)
	var transfers: Array[Dictionary] = [{"assetAddress": "0x01", "assetId": "1", "receiverEntityId": "friend"}]
	check((await beam.create_asset_transfer(E, transfers, false)).ok, "transfer")
	check_equal(api.requests[1]["body"]["sponsor"], false, "not sponsored")


func test_invalid_operations_send_nothing() -> void:
	var none: Array[Dictionary] = []
	var incomplete: Array[Dictionary] = [{"assetAddress": "0x01"}]
	var many: Array[Dictionary] = []
	for i in 10:
		many.append({"contractAddress": "0x01", "functionName": "f"})
	check_error(await beam.create_transaction(E, none), BeamError.Type.INVALID_INPUT, "none")
	check_error(await beam.create_transaction(E, many), BeamError.Type.INVALID_INPUT, "ten")
	check_error(await beam.create_transaction(E, incomplete), BeamError.Type.INVALID_INPUT, "incomplete")
	check_error(await beam.create_asset_transfer(E, incomplete), BeamError.Type.INVALID_INPUT, "no receiver")
	check_equal(api.requests.size(), 0, "requests")


func test_sign_with_session() -> void:
	var keys := _mock_active_session(E)
	api.on(OP, _operation("Pending", [
		{"id": "a1", "type": "CustomTransaction", "signature": {"type": "Message", "data": HASH}},
		{"id": "a2", "type": "MarketplaceListAsset", "signature": {"type": "TypedData", "hash": HASH, "data": {}}},
	]))
	api.on(OP_PATCH, _operation("Executed"))
	var result := await beam.sign_operation(E, "op1")
	check(result.ok, "ok: %s" % result.error)
	check_equal(opened.size(), 0, "no browser")
	var bytes := BeamKeyPair.decode_hex(HASH)
	check_equal(api.body_of(OP_PATCH), {"status": "Pending", "actions": [
		{"id": "a1", "signature": keys.sign_message(bytes)},
		{"id": "a2", "signature": keys.sign_hash(bytes)},
	]}, "signatures")


func test_sign_falls_back_to_browser() -> void:
	api.on(OP, _operation("Pending"))
	api.on(OP, _operation("Pending"))
	api.on(OP, _operation("Executed"))
	var result := await beam.sign_operation(E, "op1")
	check(result.ok, "ok: %s" % result.error)
	check_equal(opened.size(), 1, "browser")
	check_equal(api.count(OP_PATCH), 0, "not signed locally")


func test_session_only_never_opens_browser() -> void:
	api.on(OP, _operation("Pending"))
	check_error(await beam.sign_operation(E, "op1", BeamClient.SigningMode.SESSION), BeamError.Type.NO_SESSION, "no session")
	api = BeamMockTransport.new()
	beam.transport = api
	_mock_active_session(E)
	api.on(OP, _operation("Pending", [{"id": "a", "type": "SessionRevoke", "signature": {}}]))
	check_error(await beam.sign_operation(E, "op1", BeamClient.SigningMode.SESSION), BeamError.Type.INVALID_INPUT, "revoke")
	check_equal(opened.size(), 0, "browser")


func test_unknown_signature_type_is_refused() -> void:
	for signature: Dictionary in [{"type": "New", "data": HASH}, {"type": "Message", "data": "hello"}, {"type": "TypedData", "hash": "0x12"}, {}]:
		api = BeamMockTransport.new()
		beam.transport = api
		_mock_active_session(E)
		api.on(OP, _operation("Pending", [{"id": "a", "type": "Sign", "signature": signature}]))
		check_error(await beam.sign_operation(E, "op1"), BeamError.Type.BAD_RESPONSE, str(signature))
		check_equal(api.count(OP_PATCH), 0, "nothing sent")


func test_rejected_and_failed_operations() -> void:
	api.on(OP, _operation("Pending"))
	api.on(OP, _operation("Rejected"))
	check_error(await beam.sign_operation(E, "op1"), BeamError.Type.REJECTED, "rejected")
	api = BeamMockTransport.new()
	beam.transport = api
	_mock_active_session(E)
	api.on(OP, _operation("Pending"))
	api.on(OP_PATCH, _operation("Error"))
	check_error(await beam.sign_operation(E, "op1"), BeamError.Type.FAILED, "error")


func test_retrying_failed_operation_waits_for_change() -> void:
	var old := _operation("Rejected")
	old["updatedAt"] = "2025-01-01T00:00:00.000Z"
	api.on(OP, old)
	api.on(OP, old)
	api.on(OP, old)
	api.on(OP, _operation("Executed"))
	check((await beam.sign_operation(E, "op1", BeamClient.SigningMode.BROWSER)).ok, "ok")
	check_equal(api.count(OP), 4, "polls")


func test_executed_operation_is_not_signed_again() -> void:
	api.on(OP, _operation("Executed"))
	check((await beam.sign_operation(E, "op1")).ok, "ok")
	check_equal(opened.size(), 0, "browser")


# --- Helpers ---


func _mock_connect(statuses: Array) -> void:
	api.on(CONNECT, {"id": "c1", "status": "Pending", "url": URL})
	for status: String in statuses:
		api.on(CONNECT_POLL, {"id": "c1", "status": status, "entityId": E})


## Approves whatever address the client registers.
func _mock_session(entity: String) -> void:
	api.on(SESSION, {"id": "s1", "status": "Pending", "url": URL})
	api.on(SESSION_POLL, {"id": "s1", "status": "Pending", "entityId": null})
	api.on(SESSION_POLL, {"id": "s1", "status": "Accepted", "entityId": entity})
	api.on_request = func(route: String) -> void:
		if route == SESSION:
			var address: String = api.requests.back()["body"]["address"]
			api.on(_active_route(entity, address), {"session": _session_data(address, -60, 3600)})


func _mock_active_session(entity: String) -> BeamKeyPair:
	var keys := _store_key(entity)
	api.on(_active_route(entity, keys.address), {"session": _session_data(keys.address, -60, 3600)})
	return keys


func _active_route(entity: String, address: String) -> String:
	return "GET /v2/player/sessions/users/%s/%s/active" % [entity, address]


func _session_data(address: String, from: int, to: int) -> Dictionary:
	var now := int(Time.get_unix_time_from_system())
	return {"id": "s1", "isActive": true, "sessionAddress": address,
		"startTime": Time.get_datetime_string_from_unix_time(now + from) + ".123Z",
		"endTime": Time.get_datetime_string_from_unix_time(now + to) + ".123Z"}


func _operation(status: String, actions: Array = [{"id": "a1", "type": "CustomTransaction", "signature": {"type": "Message", "data": HASH}}]) -> Dictionary:
	return {"id": "op1", "status": status, "url": URL, "chainId": 13337, "updatedAt": Time.get_datetime_string_from_system(true) + ".000Z", "actions": actions}


func _store_key(entity: String) -> BeamKeyPair:
	var keys := BeamKeyPair.generate()
	beam.storage.write("https://api.beta.onbeam.com|" + entity, keys.get_private_hex())
	return keys


func _saved_key(entity: String) -> String:
	return beam.storage.read("https://api.beta.onbeam.com|" + entity)
