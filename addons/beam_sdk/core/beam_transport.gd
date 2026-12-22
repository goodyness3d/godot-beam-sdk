class_name BeamTransport
extends RefCounted
## Sends HTTP requests. Replace Beam.transport to mock the API in tests.

## Returns {"result": HTTPRequest.Result, "status": int, "body": String}.
func send(owner: Node, method: HTTPClient.Method, url: String, headers: PackedStringArray, body: String, timeout: float) -> Dictionary:
	var request := HTTPRequest.new()
	request.timeout = timeout
	request.max_redirects = 0 # Never forward the API key to another host.
	owner.add_child(request)
	var failure := {"result": HTTPRequest.RESULT_REQUEST_FAILED, "status": 0, "body": ""}
	if request.request(url, headers, method, body) != OK:
		request.queue_free()
		return failure
	var response: Array = await request.request_completed
	request.queue_free()
	return {
		"result": response[0],
		"status": response[1],
		"body": (response[3] as PackedByteArray).get_string_from_utf8(),
	}
