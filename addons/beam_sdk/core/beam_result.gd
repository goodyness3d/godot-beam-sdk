class_name BeamResult
extends RefCounted
## Returned by every asynchronous Beam call. Check [member ok] before using [member data].

var ok: bool:
	get:
		return error == null
## The response. A Dictionary unless the method says otherwise; null on failure.
var data: Variant = null
var error: BeamError = null


static func success(value: Variant) -> BeamResult:
	var result := BeamResult.new()
	result.data = value
	return result


static func failure(beam_error: BeamError) -> BeamResult:
	var result := BeamResult.new()
	result.error = beam_error
	return result


static func fail(type: BeamError.Type, message: String) -> BeamResult:
	return failure(BeamError.create(type, message))
