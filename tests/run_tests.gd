extends Node
## Runs the test suites and exits with code 1 if anything fails.
## Pass suite names after "--" to run only those: crypto, client, transport, demo.

const SUITES := {
	"crypto": "res://tests/test_crypto.gd",
	"client": "res://tests/test_client.gd",
	"transport": "res://tests/test_transport.gd",
	"demo": "res://tests/test_demo.gd",
}


func _ready() -> void:
	var chosen := OS.get_cmdline_user_args()
	if chosen.is_empty():
		chosen = PackedStringArray(SUITES.keys())
	var failures := 0
	var passed := 0
	for suite_name in chosen:
		if not SUITES.has(suite_name):
			printerr("Unknown suite: ", suite_name)
			failures += 1
			continue
		var script: GDScript = load(SUITES[suite_name])
		if not script.can_instantiate():
			printerr("Could not load suite: ", suite_name)
			failures += 1
			continue
		for method in script.get_script_method_list():
			var test_name: String = method["name"]
			if not test_name.begins_with("test_"):
				continue
			var suite: BeamTestSuite = script.new()
			add_child(suite)
			await suite.call(test_name)
			if suite.checks == 0:
				suite.failures.append("made no checks")
			for failure in suite.failures:
				printerr("FAIL %s.%s: %s" % [suite_name, test_name, failure])
			failures += suite.failures.size()
			if suite.failures.is_empty():
				passed += 1
				print("ok   %s.%s" % [suite_name, test_name])
			suite.queue_free()
			await get_tree().process_frame
	print("%d tests passed, %d checks failed" % [passed, failures])
	get_tree().quit(1 if failures > 0 else 0)
