class_name BeamError
extends RefCounted
## Describes why a Beam call failed. Branch on [member type]; show or log [member message].

enum Type {
	CONFIG, ## Missing API key or invalid settings.
	INVALID_INPUT, ## An argument was rejected before any request was sent.
	NETWORK, ## Beam could not be reached.
	UNAUTHORIZED, ## API key missing, wrong, or for the other environment (401/403).
	NOT_FOUND, ## The user, request or operation does not exist (404).
	RATE_LIMITED, ## Too many requests (429).
	API, ## Any other 4xx response.
	SERVER, ## 5xx response.
	BAD_RESPONSE, ## The response was not in the documented format.
	TIMED_OUT, ## The player did not finish in the browser in time.
	CANCELLED, ## cancel_pending() was called.
	REJECTED, ## The player declined.
	FAILED, ## Beam reported that the flow or operation failed.
	NO_SESSION, ## Session signing was required, but no valid session exists.
	STORAGE, ## The session key could not be created or saved.
}

var type: Type
var message: String
var http_status: int = 0
## Beam's machine-readable code, for example "api-missing-key".
var api_code: String = ""
## Quote this when contacting Beam support.
var trace_id: String = ""


static func create(error_type: Type, text: String) -> BeamError:
	var error := BeamError.new()
	error.type = error_type
	error.message = text
	return error


static func from_response(status: int, body: Variant) -> BeamError:
	var kind := Type.API
	if status == 401 or status == 403:
		kind = Type.UNAUTHORIZED
	elif status == 404:
		kind = Type.NOT_FOUND
	elif status == 429:
		kind = Type.RATE_LIMITED
	elif status >= 500:
		kind = Type.SERVER
	elif status < 400:
		kind = Type.BAD_RESPONSE
	var error := create(kind, "Beam returned HTTP %d." % status)
	error.http_status = status
	if body is Dictionary:
		if body.get("message") is String:
			error.message = body["message"]
		if body.get("error") is String:
			error.api_code = body["error"]
		if body.get("traceId") is String:
			error.trace_id = body["traceId"]
	return error


## True if trying the same call again may work.
func is_transient() -> bool:
	return type in [Type.NETWORK, Type.RATE_LIMITED, Type.SERVER]


func _to_string() -> String:
	return "BeamError.%s: %s" % [Type.keys()[type], message]
