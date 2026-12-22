class_name BeamSession
extends RefCounted
## An active session: a local key the player allowed to sign for this game's contracts.

const _CLOCK_MARGIN := 30.0

var id: String
var entity_id: String
var address: String
var start_time: float
var end_time: float


## Builds a session from the API response, or returns null if it is malformed.
static func from_api(entity: String, raw: Dictionary) -> BeamSession:
	for field in ["id", "sessionAddress", "startTime", "endTime"]:
		if not raw.get(field) is String:
			return null
	var session := BeamSession.new()
	session.id = raw["id"]
	session.entity_id = entity
	session.address = raw["sessionAddress"]
	session.start_time = parse_time(raw["startTime"])
	session.end_time = parse_time(raw["endTime"])
	return session


func is_active() -> bool:
	var now := Time.get_unix_time_from_system() + _CLOCK_MARGIN
	return start_time <= now and end_time > now


## Parses the API's UTC timestamps, for example "2025-05-14T12:34:41.804Z".
static func parse_time(text: String) -> float:
	return float(Time.get_unix_time_from_datetime_string(text.left(19)))
