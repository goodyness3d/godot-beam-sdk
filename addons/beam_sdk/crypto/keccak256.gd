class_name BeamKeccak256
extends RefCounted
## Keccak-256 as used by Ethereum (original 0x01 padding, not NIST SHA3-256).
##
## Each 64-bit lane is stored as two 32-bit halves, because GDScript integers
## are signed and shifting negative values is not reliable.

const _RATE := 136
const _M := 0xFFFFFFFF
const _RC_HI: Array[int] = [
	0x0, 0x0, 0x80000000, 0x80000000, 0x0, 0x0, 0x80000000, 0x80000000,
	0x0, 0x0, 0x0, 0x0, 0x0, 0x80000000, 0x80000000, 0x80000000,
	0x80000000, 0x80000000, 0x0, 0x80000000, 0x80000000, 0x80000000, 0x0, 0x80000000,
]
const _RC_LO: Array[int] = [
	0x00000001, 0x00008082, 0x0000808A, 0x80008000, 0x0000808B, 0x80000001, 0x80008081, 0x00008009,
	0x0000008A, 0x00000088, 0x80008009, 0x8000000A, 0x8000808B, 0x0000008B, 0x00008089, 0x00008003,
	0x00008002, 0x00000080, 0x0000800A, 0x8000000A, 0x80008081, 0x00008080, 0x80000001, 0x80008008,
]
const _ROT: Array[int] = [
	1, 3, 6, 10, 15, 21, 28, 36, 45, 55, 2, 14, 27, 41, 56, 8, 25, 43, 62, 18, 39, 61, 20, 44,
]
const _PI: Array[int] = [
	10, 7, 11, 17, 18, 3, 5, 16, 8, 21, 24, 4, 15, 23, 19, 13, 12, 2, 20, 14, 22, 9, 6, 1,
]


static func digest(message: PackedByteArray) -> PackedByteArray:
	var data := message.duplicate()
	var pad := _RATE - (data.size() % _RATE)
	var start := data.size()
	data.resize(start + pad)
	for i in range(start, data.size()):
		data[i] = 0
	data[start] = data[start] | 0x01
	data[data.size() - 1] = data[data.size() - 1] | 0x80

	var lo := PackedInt64Array()
	var hi := PackedInt64Array()
	lo.resize(25)
	hi.resize(25)
	lo.fill(0)
	hi.fill(0)
	for block in range(0, data.size(), _RATE):
		for i in 17:
			lo[i] = lo[i] ^ data.decode_u32(block + i * 8)
			hi[i] = hi[i] ^ data.decode_u32(block + i * 8 + 4)
		_permute(lo, hi)

	var out := PackedByteArray()
	out.resize(32)
	for i in 4:
		out.encode_u32(i * 8, lo[i])
		out.encode_u32(i * 8 + 4, hi[i])
	return out


static func _permute(lo: PackedInt64Array, hi: PackedInt64Array) -> void:
	var cl := PackedInt64Array([0, 0, 0, 0, 0])
	var ch := PackedInt64Array([0, 0, 0, 0, 0])
	for r in 24:
		# Theta
		for x in 5:
			cl[x] = lo[x] ^ lo[x + 5] ^ lo[x + 10] ^ lo[x + 15] ^ lo[x + 20]
			ch[x] = hi[x] ^ hi[x + 5] ^ hi[x + 10] ^ hi[x + 15] ^ hi[x + 20]
		for x in 5:
			var nl := cl[(x + 1) % 5]
			var nh := ch[(x + 1) % 5]
			var dl := cl[(x + 4) % 5] ^ (((nl << 1) | (nh >> 31)) & _M)
			var dh := ch[(x + 4) % 5] ^ (((nh << 1) | (nl >> 31)) & _M)
			for y in range(0, 25, 5):
				lo[x + y] = lo[x + y] ^ dl
				hi[x + y] = hi[x + y] ^ dh
		# Rho and pi
		var tl := lo[1]
		var th := hi[1]
		for i in 24:
			var j := _PI[i]
			var n := _ROT[i]
			var al := tl
			var ah := th
			if n >= 32:
				al = th
				ah = tl
				n -= 32
			tl = lo[j]
			th = hi[j]
			lo[j] = ((al << n) | (ah >> (32 - n))) & _M
			hi[j] = ((ah << n) | (al >> (32 - n))) & _M
		# Chi
		for y in range(0, 25, 5):
			for x in 5:
				cl[x] = lo[y + x]
				ch[x] = hi[y + x]
			for x in 5:
				lo[y + x] = cl[x] ^ ((cl[(x + 1) % 5] ^ _M) & cl[(x + 2) % 5])
				hi[y + x] = ch[x] ^ ((ch[(x + 1) % 5] ^ _M) & ch[(x + 2) % 5])
		# Iota
		lo[0] = lo[0] ^ _RC_LO[r]
		hi[0] = hi[0] ^ _RC_HI[r]
