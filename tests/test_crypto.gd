extends BeamTestSuite


func test_keccak() -> void:
	check_equal(_keccak(""), "c5d2460186f7233c927e7db2dcc703c0e500b653ca82273b7bfad8045d85a470", "empty")
	check_equal(_keccak("abc"), "4e03657aea45a94fc7d47ba826c8d667c0d1e6e33a64a036ec44f58fa12d6c45", "abc")
	# Lengths around the 136-byte block, checked against Godot-independent values.
	var file: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/keccak_vectors.json"))
	for length: String in file:
		check_equal(_keccak("a".repeat(int(length))), file[length], length + " bytes")


func test_known_addresses() -> void:
	# Private key 1, and the first account of the public "test test … junk" mnemonic.
	check_equal(BeamKeyPair.from_private_hex("0x" + "1".lpad(64, "0")).address,
		"0x7E5F4552091A69125d5DfCb7b8C2659029395Bdf", "key 1")
	check_equal(BeamKeyPair.from_private_hex("0xac0974bec39a17e36ba4a6b4d238ff944bacb478cbed5efcae784d7bf4f2ff80").address,
		"0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266", "junk account 0")


func test_known_message_signature() -> void:
	# The example in the web3.js documentation for eth.accounts.sign.
	var keys := BeamKeyPair.from_private_hex("0x4c0883a69102937d6231471b5dbb6204fe5129617082792ae468d01a3f362318")
	check_equal(keys.sign_message("Some data".to_utf8_buffer()),
		"0xb91467e570a6466aa9e9876cbcd013baba02900b8979d43fe208a4a4f339f5fd6007e74cd82e037b800186422fc2da167c747ef045e5d18a5f5d4300f8e1a0291c", "web3.js example")


func test_reference_vectors() -> void:
	var vectors: Array = JSON.parse_string(FileAccess.get_file_as_string("res://tests/secp256k1_vectors.json"))
	check_equal(vectors.size(), 20, "vector count")
	for vector: Dictionary in vectors:
		var key: PackedByteArray = vector["key"].hex_decode()
		check_equal(BeamSecp256k1.public_key(key).hex_encode(), vector["public"], "public key of " + vector["key"])
		check_equal(BeamSecp256k1.sign_hash(vector["hash"].hex_decode(), key).hex_encode(), vector["signature"], "signature by " + vector["key"])


func test_rejects_bad_keys() -> void:
	check(BeamKeyPair.from_private_hex("") == null, "empty")
	check(BeamKeyPair.from_private_hex("0x1234") == null, "short")
	check(BeamKeyPair.from_private_hex("0x" + "zz".repeat(32)) == null, "not hex")
	check(BeamKeyPair.from_private_hex("0x" + "00".repeat(32)) == null, "zero")
	check(BeamKeyPair.from_private_hex("0xfffffffffffffffffffffffffffffffebaaedce6af48a03bbfd25e8cd0364141") == null, "curve order")


func test_generated_keys_are_unique_and_reload() -> void:
	var a := BeamKeyPair.generate()
	var b := BeamKeyPair.generate()
	check(a.address != b.address, "unique")
	check_equal(BeamKeyPair.from_private_hex(a.get_private_hex()).address, a.address, "reload")


func test_signing_is_fast_enough() -> void:
	var keys := BeamKeyPair.generate()
	var start := Time.get_ticks_msec()
	keys.sign_hash("ab".repeat(32).hex_decode())
	var elapsed := Time.get_ticks_msec() - start
	print("     one signature took %d ms" % elapsed)
	check(elapsed < 1000, "took %d ms" % elapsed)


func _keccak(text: String) -> String:
	return BeamKeccak256.digest(text.to_utf8_buffer()).hex_encode()
