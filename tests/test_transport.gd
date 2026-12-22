extends BeamTestSuite
## Sends real HTTP requests to a tiny server inside this process.

var _server := TCPServer.new()
var _reply := ""
var _received := ""
var _peers: Array[StreamPeerTCP] = []


func _ready() -> void:
	check_equal(_server.listen(0, "127.0.0.1"), OK, "listen")


func _exit_tree() -> void:
	_server.stop()


func _process(_delta: float) -> void:
	if _server.is_connection_available():
		_peers.append(_server.take_connection())
	for peer in _peers.duplicate():
		peer.poll()
		if peer.get_available_bytes() > 0:
			_received += peer.get_utf8_string(peer.get_available_bytes())
		if _is_complete() and not _reply.is_empty():
			peer.put_data(_reply.to_utf8_buffer())
			peer.disconnect_from_host()
			_peers.erase(peer)


func test_round_trip() -> void:
	_reply = _http("200 OK", "{\"name\": \"Löwe\"}")
	var response := await _send(HTTPClient.METHOD_PATCH, "{\"a\":1}")
	check_equal(response, {"result": HTTPRequest.RESULT_SUCCESS, "status": 200, "body": "{\"name\": \"Löwe\"}"}, "response")
	check(_received.begins_with("PATCH /v1/test HTTP/1.1"), "request line")
	check(_received.contains("x-api-key: k"), "key header")
	check(_received.ends_with("{\"a\":1}"), "body")


func test_redirect_is_not_followed() -> void:
	_reply = "HTTP/1.1 302 Found\r\nLocation: http://127.0.0.1:1/elsewhere\r\nContent-Length: 0\r\nConnection: close\r\n\r\n"
	var response := await _send(HTTPClient.METHOD_GET, "")
	check(response["status"] != 200, "not a success")
	check_equal(_received.count("HTTP/1.1"), 1, "one request only")


func test_timeout() -> void:
	var response := await _send(HTTPClient.METHOD_GET, "", 0.3)
	check_equal(response["result"], HTTPRequest.RESULT_TIMEOUT, "timeout")


func _send(method: HTTPClient.Method, body: String, timeout: float = 5.0) -> Dictionary:
	var url := "http://127.0.0.1:%d/v1/test" % _server.get_local_port()
	return await BeamTransport.new().send(self, method, url, PackedStringArray(["x-api-key: k"]), body, timeout)


func _is_complete() -> bool:
	var split := _received.find("\r\n\r\n")
	if split < 0:
		return false
	var length := 0
	for line in _received.left(split).split("\r\n"):
		if line.to_lower().begins_with("content-length:"):
			length = int(line.get_slice(":", 1))
	return _received.substr(split + 4).to_utf8_buffer().size() >= length


func _http(status: String, body: String) -> String:
	return "HTTP/1.1 %s\r\nContent-Type: application/json\r\nContent-Length: %d\r\nConnection: close\r\n\r\n%s" % [status, body.to_utf8_buffer().size(), body]
