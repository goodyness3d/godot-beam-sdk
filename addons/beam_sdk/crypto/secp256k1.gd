class_name BeamSecp256k1
extends RefCounted
## Pure GDScript secp256k1: public key derivation and deterministic ECDSA
## (RFC 6979, low-s, with recovery id).
##
## Numbers are 10 little-endian limbs of 26 bits, so limb products and their
## sums always fit in GDScript's signed 64-bit integers.
##
## SECURITY: this code is not constant-time and has not been audited. Use it for
## short-lived, contract-limited session keys, never for a player's main wallet.

const _LIMBS := 10
const _BASE := 1 << 26
const _MASK := _BASE - 1
const _TOP_BITS := 22 # bits of limb 9 that lie below 2^256
const _TOP_MASK := (1 << _TOP_BITS) - 1

const _P_HEX := "fffffffffffffffffffffffffffffffffffffffffffffffffffffffefffffc2f"
const _N_HEX := "fffffffffffffffffffffffffffffffebaaedce6af48a03bbfd25e8cd0364141"
const _GX_HEX := "79be667ef9dcbbac55a06295ce870b07029bfcdb2dce28d959f2815b16f81798"
const _GY_HEX := "483ada7726a3c4655da4fbfc0e1108a8fd17b448a68554199c47d08ffb10d4b8"


class Modulus:
	var value: PackedInt64Array
	var fold_256: PackedInt64Array # 2^256 mod m
	var fold_260: PackedInt64Array # 2^260 mod m
	var minus_two: PackedByteArray # exponent for Fermat inversion


static var _p: Modulus
static var _n: Modulus
static var _g_table: Array = []


static func is_valid_private_key(key: PackedByteArray) -> bool:
	if key.size() != 32:
		return false
	_setup()
	var d := _from_bytes(key)
	return not _is_zero(d) and _compare(d, _n.value) < 0


## Returns the 64-byte uncompressed public key (x || y), or empty if invalid.
static func public_key(private_key: PackedByteArray) -> PackedByteArray:
	if not is_valid_private_key(private_key):
		return PackedByteArray()
	var point := _to_affine(_multiply_g(private_key))
	return _to_bytes(point[0]) + _to_bytes(point[1])


## Signs a 32-byte hash. Returns 65 bytes (r || s || v, v = 27/28), or empty on bad input.
static func sign_hash(hash: PackedByteArray, private_key: PackedByteArray) -> PackedByteArray:
	if hash.size() != 32 or not is_valid_private_key(private_key):
		return PackedByteArray()
	var d := _from_bytes(private_key)
	var z := _from_bytes(hash)
	_subtract_if_needed(z, _n.value)

	# RFC 6979 nonce generation with HMAC-SHA256.
	var seed := private_key + _to_bytes(z)
	var k := PackedByteArray()
	var v := PackedByteArray()
	k.resize(32)
	v.resize(32)
	k.fill(0)
	v.fill(1)
	k = _hmac(k, v + PackedByteArray([0]) + seed)
	v = _hmac(k, v)
	k = _hmac(k, v + PackedByteArray([1]) + seed)
	v = _hmac(k, v)
	while true:
		v = _hmac(k, v)
		if is_valid_private_key(v):
			var point := _to_affine(_multiply_g(v))
			var r: PackedInt64Array = point[0].duplicate()
			var recovery: int = point[1][0] & 1
			if _compare(r, _n.value) >= 0:
				_subtract_if_needed(r, _n.value)
				recovery |= 2
			var s := _mul(_invert(_from_bytes(v), _n), _add(z, _mul(r, d, _n), _n), _n)
			if not _is_zero(r) and not _is_zero(s):
				var negated := _sub(_zero(), s, _n)
				if _compare(negated, s) < 0:
					s = negated
					recovery ^= 1
				return _to_bytes(r) + _to_bytes(s) + PackedByteArray([27 + recovery])
		k = _hmac(k, v + PackedByteArray([0]))
		v = _hmac(k, v)
	return PackedByteArray()


static func _hmac(key: PackedByteArray, message: PackedByteArray) -> PackedByteArray:
	return Crypto.new().hmac_digest(HashingContext.HASH_SHA256, key, message)


static func _setup() -> void:
	if _p != null:
		return
	_n = _make_modulus(_N_HEX, "14551231950b75fc4402da1732fc9bebf", "14551231950b75fc4402da1732fc9bebf0")
	_p = _make_modulus(_P_HEX, "1000003d1", "1000003d10")


static func _make_modulus(value: String, fold_256: String, fold_260: String) -> Modulus:
	var m := Modulus.new()
	m.value = _from_hex(value)
	m.fold_256 = _trim(_from_hex(fold_256))
	m.fold_260 = _trim(_from_hex(fold_260))
	var exponent := m.value.duplicate()
	exponent[0] -= 2 # the lowest limb of p and n is far above 2
	m.minus_two = _to_bytes(exponent)
	return m


# --- Modular arithmetic. Inputs and outputs are fully reduced. ---


static func _zero() -> PackedInt64Array:
	var out := PackedInt64Array()
	out.resize(_LIMBS)
	out.fill(0)
	return out


static func _is_zero(a: PackedInt64Array) -> bool:
	for limb in a:
		if limb != 0:
			return false
	return true


static func _compare(a: PackedInt64Array, b: PackedInt64Array) -> int:
	for i in range(_LIMBS - 1, -1, -1):
		if a[i] != b[i]:
			return 1 if a[i] > b[i] else -1
	return 0


static func _subtract_if_needed(a: PackedInt64Array, m: PackedInt64Array) -> void:
	while _compare(a, m) >= 0:
		var borrow := 0
		for i in _LIMBS:
			var v := a[i] - m[i] - borrow
			borrow = 0
			if v < 0:
				v += _BASE
				borrow = 1
			a[i] = v


static func _add(a: PackedInt64Array, b: PackedInt64Array, m: Modulus) -> PackedInt64Array:
	var out := _zero()
	var carry := 0
	for i in _LIMBS:
		var v := a[i] + b[i] + carry
		out[i] = v & _MASK
		carry = v >> 26
	_subtract_if_needed(out, m.value)
	return out


static func _sub(a: PackedInt64Array, b: PackedInt64Array, m: Modulus) -> PackedInt64Array:
	var out := _zero()
	var carry := 0
	for i in _LIMBS:
		var v := a[i] + m.value[i] - b[i] + carry
		carry = 0
		if v < 0:
			v += _BASE
			carry = -1
		elif v >= _BASE:
			v -= _BASE
			carry = 1
		out[i] = v
	_subtract_if_needed(out, m.value)
	return out


static func _mul(a: PackedInt64Array, b: PackedInt64Array, m: Modulus) -> PackedInt64Array:
	var wide := PackedInt64Array()
	wide.resize(_LIMBS * 2)
	wide.fill(0)
	for i in _LIMBS:
		var ai := a[i]
		if ai == 0:
			continue
		for j in _LIMBS:
			wide[i + j] += ai * b[j]
	return _reduce(wide, m)


static func _reduce(wide: PackedInt64Array, m: Modulus) -> PackedInt64Array:
	var w := _carry(wide)
	# Replace everything above 2^260 with its equivalent modulo m.
	while w.size() > _LIMBS:
		var next := w.slice(0, _LIMBS)
		var high := w.slice(_LIMBS)
		var needed := high.size() + m.fold_260.size()
		while next.size() < needed:
			next.append(0)
		for i in high.size():
			var h := high[i]
			for j in m.fold_260.size():
				next[i + j] += h * m.fold_260[j]
		w = _carry(next)
	# Same for the last few bits above 2^256.
	while w[9] > _TOP_MASK:
		var top := w[9] >> _TOP_BITS
		w[9] = w[9] & _TOP_MASK
		for j in m.fold_256.size():
			w[j] += top * m.fold_256[j]
		w = _carry(w)
	_subtract_if_needed(w, m.value)
	return w


static func _carry(w: PackedInt64Array) -> PackedInt64Array:
	var carry := 0
	for i in w.size():
		var v := w[i] + carry
		w[i] = v & _MASK
		carry = v >> 26
	while carry > 0:
		w.append(carry & _MASK)
		carry = carry >> 26
	var size := w.size()
	while size > _LIMBS and w[size - 1] == 0:
		size -= 1
	w.resize(size)
	return w


static func _invert(a: PackedInt64Array, m: Modulus) -> PackedInt64Array:
	var out := _zero()
	out[0] = 1
	for byte in m.minus_two:
		for bit in range(7, -1, -1):
			out = _mul(out, out, m)
			if (byte >> bit) & 1:
				out = _mul(out, a, m)
	return out


# --- Curve points in Jacobian coordinates [x, y, z]; z = 0 is infinity. ---


static func _double(point: Array) -> Array:
	if _is_zero(point[2]):
		return point
	var a := _mul(point[0], point[0], _p)
	var b := _mul(point[1], point[1], _p)
	var c := _mul(b, b, _p)
	var xb := _add(point[0], b, _p)
	var d := _sub(_sub(_mul(xb, xb, _p), a, _p), c, _p)
	d = _add(d, d, _p)
	var e := _add(_add(a, a, _p), a, _p)
	var x := _sub(_mul(e, e, _p), _add(d, d, _p), _p)
	var c8 := _add(c, c, _p)
	c8 = _add(c8, c8, _p)
	c8 = _add(c8, c8, _p)
	var y := _sub(_mul(e, _sub(d, x, _p), _p), c8, _p)
	var z := _mul(point[1], point[2], _p)
	return [x, y, _add(z, z, _p)]


static func _add_points(p1: Array, p2: Array) -> Array:
	if _is_zero(p1[2]):
		return p2
	if _is_zero(p2[2]):
		return p1
	var z1z1 := _mul(p1[2], p1[2], _p)
	var z2z2 := _mul(p2[2], p2[2], _p)
	var u1 := _mul(p1[0], z2z2, _p)
	var u2 := _mul(p2[0], z1z1, _p)
	var s1 := _mul(p1[1], _mul(p2[2], z2z2, _p), _p)
	var s2 := _mul(p2[1], _mul(p1[2], z1z1, _p), _p)
	var h := _sub(u2, u1, _p)
	var r := _sub(s2, s1, _p)
	if _is_zero(h):
		return _double(p1) if _is_zero(r) else [_zero(), _zero(), _zero()]
	var hh := _mul(h, h, _p)
	var hhh := _mul(h, hh, _p)
	var v := _mul(u1, hh, _p)
	var x := _sub(_sub(_mul(r, r, _p), hhh, _p), _add(v, v, _p), _p)
	var y := _sub(_mul(r, _sub(v, x, _p), _p), _mul(s1, hhh, _p), _p)
	return [x, y, _mul(h, _mul(p1[2], p2[2], _p), _p)]


static func _multiply_g(scalar: PackedByteArray) -> Array:
	if _g_table.is_empty():
		var one := _zero()
		one[0] = 1
		var g := [_from_hex(_GX_HEX), _from_hex(_GY_HEX), one]
		_g_table = [[_zero(), _zero(), _zero()], g]
		for i in range(2, 16):
			_g_table.append(_add_points(_g_table[i - 1], g))
	var out: Array = _g_table[0]
	for byte in scalar:
		for nibble in [byte >> 4, byte & 15]:
			for i in 4:
				out = _double(out)
			out = _add_points(out, _g_table[nibble])
	return out


static func _to_affine(point: Array) -> Array:
	var inverse := _invert(point[2], _p)
	var squared := _mul(inverse, inverse, _p)
	return [_mul(point[0], squared, _p), _mul(point[1], _mul(squared, inverse, _p), _p)]


# --- Conversions ---


static func _from_hex(hex: String) -> PackedInt64Array:
	return _from_bytes(hex.lpad(64, "0").hex_decode())


static func _from_bytes(bytes: PackedByteArray) -> PackedInt64Array:
	var out := _zero()
	var acc := 0
	var bits := 0
	var limb := 0
	for i in range(bytes.size() - 1, -1, -1):
		acc |= bytes[i] << bits
		bits += 8
		if bits >= 26:
			out[limb] = acc & _MASK
			limb += 1
			acc = acc >> 26
			bits -= 26
	out[limb] = acc
	return out


static func _to_bytes(limbs: PackedInt64Array) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(32)
	var acc := 0
	var bits := 0
	var limb := 0
	for i in range(31, -1, -1):
		if bits < 8 and limb < _LIMBS:
			acc |= limbs[limb] << bits
			limb += 1
			bits += 26
		out[i] = acc & 0xFF
		acc = acc >> 8
		bits -= 8
	return out


static func _trim(limbs: PackedInt64Array) -> PackedInt64Array:
	var size := limbs.size()
	while size > 1 and limbs[size - 1] == 0:
		size -= 1
	return limbs.slice(0, size)
