class_name BeamKeyPair
extends RefCounted
## An Ethereum key pair used as a Beam session key.

## Checksummed (EIP-55) address, for example "0x7E5F…5Bdf".
var address: String:
	get:
		return _address

var _private_key: PackedByteArray
var _address: String


static func generate() -> BeamKeyPair:
	var crypto := Crypto.new()
	var bytes := crypto.generate_random_bytes(32)
	while not BeamSecp256k1.is_valid_private_key(bytes):
		if bytes.size() != 32:
			return null # The platform has no secure random source.
		bytes = crypto.generate_random_bytes(32)
	return from_private_hex(bytes.hex_encode())


## Returns null if the key is malformed.
static func from_private_hex(hex: String) -> BeamKeyPair:
	var bytes := decode_hex(hex)
	if not BeamSecp256k1.is_valid_private_key(bytes):
		return null
	var pair := BeamKeyPair.new()
	pair._private_key = bytes
	pair._address = _checksum(BeamKeccak256.digest(BeamSecp256k1.public_key(bytes)).slice(12).hex_encode())
	return pair


## Secret. Never log or transmit this.
func get_private_hex() -> String:
	return "0x" + _private_key.hex_encode()


## Signs bytes as an Ethereum message (EIP-191 "personal_sign").
func sign_message(message: PackedByteArray) -> String:
	var prefix := PackedByteArray([0x19])
	prefix.append_array(("Ethereum Signed Message:\n%d" % message.size()).to_utf8_buffer())
	return sign_hash(BeamKeccak256.digest(prefix + message))


## Signs a 32-byte hash directly, as needed for EIP-712 typed data.
func sign_hash(hash: PackedByteArray) -> String:
	var signature := BeamSecp256k1.sign_hash(hash, _private_key)
	return "" if signature.is_empty() else "0x" + signature.hex_encode()


## Decodes "0x…" hex. Returns an empty array if the text is not valid hex.
static func decode_hex(text: String) -> PackedByteArray:
	var hex := text.trim_prefix("0x")
	if hex.is_empty() or hex.length() % 2 != 0:
		return PackedByteArray()
	for c in hex.to_lower():
		if not "0123456789abcdef".contains(c):
			return PackedByteArray()
	return hex.hex_decode()


static func _checksum(hex: String) -> String:
	var hash := BeamKeccak256.digest(hex.to_utf8_buffer()).hex_encode()
	var out := "0x"
	for i in hex.length():
		out += hex[i].to_upper() if hash[i].hex_to_int() >= 8 else hex[i]
	return out
