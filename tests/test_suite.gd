class_name BeamTestSuite
extends Node

var checks := 0
var failures: Array[String] = []


func check(condition: bool, what: String) -> void:
	checks += 1
	if not condition:
		failures.append(what)


func check_equal(actual: Variant, expected: Variant, what: String) -> void:
	check(actual == expected, "%s: expected %s, got %s" % [what, expected, actual])


func check_error(result: BeamResult, type: BeamError.Type, what: String) -> void:
	if result.ok:
		check(false, what + ": expected an error, got success")
	else:
		check_equal(BeamError.Type.keys()[result.error.type], BeamError.Type.keys()[type], what)
