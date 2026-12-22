class_name DemoSimulatedTransport
extends BeamTransport
## Pretends to be Beam, so the demo runs without an API key or network.
## Responses follow the shapes in Beam's published API schema. Nothing is on-chain.

## Stands in for Beam's web page: "login", "session" or "confirm".
signal page_opened(page: String)

const WALLET := "0x5e11a0f1ef1e000000000000000000000000beef"
const CONTRACT := "0x5e11a0f1ef1e00000000000000000000000000c0"

enum Answer { WAITING, APPROVED, DECLINED }

var _answer := Answer.WAITING
var _session := {}
var _operations := {} # operation ID -> status
var _items: Array[Dictionary] = [_make_item("Old Lantern", 1)]


## Used as Beam.url_opener: shows the pretend page instead of a browser.
func open_page(url: String) -> Error:
	page_opened.emit(url.get_file())
	return OK


func answer(approved: bool) -> void:
	_answer = Answer.APPROVED if approved else Answer.DECLINED


func send(owner: Node, method: HTTPClient.Method, url: String, _headers: PackedStringArray, body: String, _timeout: float) -> Dictionary:
	await owner.get_tree().create_timer(0.15).timeout
	var input: Variant = JSON.parse_string(body) if not body.is_empty() else {}
	var path := url.trim_prefix("https://api.beta.onbeam.com").get_slice("?", 0)
	if path == "/v1/connection/request":
		return _reply(_request("login", input))
	if path == "/v2/player/sessions/request":
		_session = {"id": "sim-session", "isActive": true, "sessionAddress": input["address"],
			"startTime": _time(-60), "endTime": _time(24 * 60 * 60)}
		return _reply(_request("session", input))
	if path.begins_with("/v1/connection/request/"):
		return _reply({"id": "sim-request", "status": _answer_as("Connected", "Error"), "entityId": null})
	if path.begins_with("/v1/player/sessions/request/"):
		return _reply({"id": "sim-request", "status": _answer_as("Accepted", "Error"), "entityId": null})
	if path.ends_with("/active"):
		return _reply({"session": null if _session.is_empty() else _session})
	if path.begins_with("/v1/player/users/"):
		return _reply({"userId": "sim-user", "wallets": [{"address": WALLET, "chainId": 13337}], "entities": []})
	if path.begins_with("/v1/player/assets/users/"):
		return _reply({"data": _items})
	if path.begins_with("/v1/player/transactions/users/"):
		_answer = Answer.WAITING
		var new_id := "sim-operation-%d" % (_operations.size() + 1)
		_operations[new_id] = "Pending"
		return _reply(_operation(new_id))
	if path.begins_with("/v1/player/operation/") and _operations.has(path.get_file()):
		var id := path.get_file()
		if _operations[id] == "Pending":
			if method == HTTPClient.METHOD_PATCH or _answer == Answer.APPROVED:
				_operations[id] = "Executed"
				_items.append(_make_item("Firefly Jar", _items.size() + 1))
			elif _answer == Answer.DECLINED:
				_operations[id] = "Rejected"
		return _reply(_operation(id))
	return _reply({"message": "The simulation has no such endpoint.", "error": "not-found"}, 404)


func _request(page: String, input: Dictionary) -> Dictionary:
	_answer = Answer.WAITING
	return {"id": "sim-request", "status": "Pending", "entityId": input.get("entityId"), "url": "https://simulated.invalid/" + page}


func _answer_as(approved: String, declined: String) -> String:
	return ["Pending", approved, declined][_answer]


func _operation(id: String) -> Dictionary:
	return {"id": id, "status": _operations[id], "chainId": 13337, "updatedAt": _time(0),
		"url": "https://simulated.invalid/confirm",
		"actions": [{"id": "sim-action", "type": "CustomTransaction",
			"signature": {"type": "Message", "data": "0x" + "ab".repeat(32)}}]}


func _make_item(item_name: String, number: int) -> Dictionary:
	return {"name": item_name, "imageUrl": "", "assetType": "ERC721", "assetAddress": CONTRACT,
		"assetId": str(number), "supply": 1, "ownedQuantity": 1, "chainId": 13337}


func _time(offset: int) -> String:
	return Time.get_datetime_string_from_unix_time(int(Time.get_unix_time_from_system()) + offset) + ".000Z"


func _reply(data: Dictionary, status: int = 200) -> Dictionary:
	return {"result": HTTPRequest.RESULT_SUCCESS, "status": status, "body": JSON.stringify(data)}
