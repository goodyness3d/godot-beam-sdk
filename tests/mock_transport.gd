class_name BeamMockTransport
extends BeamTransport
## Serves scripted responses and records every request.

var requests: Array[Dictionary] = []
## Called with each request, e.g. to cancel in the middle of a flow.
var on_request := Callable()

var _routes := {}


## Queues a response for e.g. "GET /v1/player/users/abc". The last one repeats.
func on(route: String, data: Variant, status: int = 200) -> void:
	var body: String = data if data is String else JSON.stringify(data)
	_add(route, {"result": HTTPRequest.RESULT_SUCCESS, "status": status, "body": body})


func on_network_failure(route: String) -> void:
	_add(route, {"result": HTTPRequest.RESULT_CANT_CONNECT, "status": 0, "body": ""})


func count(route: String) -> int:
	return requests.filter(func(r: Dictionary) -> bool: return r["route"] == route).size()


func body_of(route: String) -> Dictionary:
	for request in requests:
		if request["route"] == route:
			return request["body"]
	return {}


func send(_owner: Node, method: HTTPClient.Method, url: String, headers: PackedStringArray, body: String, _timeout: float) -> Dictionary:
	var verb: String = {HTTPClient.METHOD_GET: "GET", HTTPClient.METHOD_POST: "POST", HTTPClient.METHOD_PATCH: "PATCH"}.get(method, "?")
	var path := url.trim_prefix("https://api.beta.onbeam.com")
	var route := "%s %s" % [verb, path.get_slice("?", 0)]
	requests.append({
		"route": route, "url": url, "headers": headers,
		"body": JSON.parse_string(body) if not body.is_empty() else {},
	})
	_dump(verb, url, body)
	if on_request.is_valid():
		on_request.call(route)
	if not _routes.has(route):
		return {"result": HTTPRequest.RESULT_SUCCESS, "status": 418, "body": "{\"message\": \"No mock for %s\"}" % route}
	var queue: Array = _routes[route]
	return queue.pop_front() if queue.size() > 1 else queue[0]


## Appends requests to BEAM_TEST_DUMP, for checking against Beam's API schema
## with tests/check_schema.py.
func _dump(verb: String, url: String, body: String) -> void:
	var path := OS.get_environment("BEAM_TEST_DUMP")
	if path.is_empty():
		return
	var file := FileAccess.open(path, FileAccess.READ_WRITE if FileAccess.file_exists(path) else FileAccess.WRITE)
	file.seek_end()
	file.store_line(JSON.stringify({"method": verb, "url": url, "body": body}))


func _add(route: String, response: Dictionary) -> void:
	_routes.get_or_add(route, []).append(response)
