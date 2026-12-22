class_name DemoArt
extends RefCounted
## Every picture in the demo, drawn with code. Each function draws around the
## point "at", about 40 units tall at a scale of 1.

enum Kind { FIREFLY, MOTH, LANTERN, JAR, GEM }

static var _glow_texture: GradientTexture2D


static func draw(on: CanvasItem, kind: Kind, at: Vector2, scale: float, time: float) -> void:
	match kind:
		Kind.FIREFLY: firefly(on, at, scale, time)
		Kind.MOTH: moth(on, at, scale, time)
		Kind.LANTERN: lantern(on, at, scale, time)
		Kind.JAR: jar(on, at, scale, time)
		Kind.GEM: gem(on, at, scale)
	on.draw_set_transform(Vector2.ZERO)


static func glow(on: CanvasItem, at: Vector2, radius: float, color: Color) -> void:
	if _glow_texture == null:
		var gradient := Gradient.new()
		gradient.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
		gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.35), Color(1, 1, 1, 0)])
		_glow_texture = GradientTexture2D.new()
		_glow_texture.gradient = gradient
		_glow_texture.fill = GradientTexture2D.FILL_RADIAL
		_glow_texture.fill_from = Vector2(0.5, 0.5)
		_glow_texture.fill_to = Vector2(1.0, 0.5)
		_glow_texture.width = 128
		_glow_texture.height = 128
	on.draw_set_transform(Vector2.ZERO)
	on.draw_texture_rect(_glow_texture, Rect2(at - Vector2.ONE * radius, Vector2.ONE * radius * 2.0), false, color)


static func firefly(on: CanvasItem, at: Vector2, scale: float, time: float) -> void:
	var light := 0.7 + 0.3 * sin(time * 4.0)
	glow(on, at + Vector2(0, 6) * scale, 34.0 * scale, Color(0.82, 1.0, 0.36, 0.75 * light))
	var flap := 0.35 * sin(time * 38.0)
	for side: float in [-1.0, 1.0]:
		on.draw_set_transform(at + Vector2(side * 6.0, -4.0) * scale, side * (0.9 + flap), Vector2(0.45, 1.0) * scale)
		on.draw_circle(Vector2(0, -7), 9.0, Color(0.85, 0.95, 1.0, 0.45))
	on.draw_set_transform(at + Vector2(0, 7) * scale, 0.0, Vector2(0.8, 1.15) * scale)
	on.draw_circle(Vector2.ZERO, 7.5, Color(0.92, 1.0, 0.45).lerp(Color.WHITE, 0.35 * light))
	on.draw_set_transform(at + Vector2(0, -3) * scale, 0.0, Vector2(0.75, 1.0) * scale)
	on.draw_circle(Vector2.ZERO, 6.0, Color("4b3526"))
	on.draw_set_transform(at, 0.0, Vector2.ONE * scale)
	on.draw_circle(Vector2(0, -10), 3.8, Color("e0633f"))
	on.draw_line(Vector2(-1.5, -12), Vector2(-5, -18), Color("4b3526"), 1.3, true)
	on.draw_line(Vector2(1.5, -12), Vector2(5, -18), Color("4b3526"), 1.3, true)


static func moth(on: CanvasItem, at: Vector2, scale: float, time: float) -> void:
	var open := 0.78 + 0.22 * sin(time * 16.0)
	for side: float in [-1.0, 1.0]:
		on.draw_set_transform(at, 0.0, Vector2(side * open, 1.0) * scale)
		on.draw_colored_polygon(PackedVector2Array([Vector2(1, 2), Vector2(17, 4), Vector2(20, 13), Vector2(12, 20), Vector2(3, 12)]), Color("8f7d92"))
		on.draw_colored_polygon(PackedVector2Array([Vector2(1, -6), Vector2(13, -19), Vector2(28, -17), Vector2(27, -4), Vector2(17, 6), Vector2(2, 5)]), Color("cbb8c0"))
		on.draw_polyline(PackedVector2Array([Vector2(13, -19), Vector2(28, -17), Vector2(27, -4), Vector2(17, 6)]), Color("e8705f"), 2.0, true)
		on.draw_circle(Vector2(18, -8), 4.8, Color("5a4358"))
		on.draw_circle(Vector2(18, -8), 2.2, Color("e8705f"))
	on.draw_set_transform(at, 0.0, Vector2(0.55, 1.3) * scale)
	on.draw_circle(Vector2(0, 1), 9.0, Color("5a4358"))
	on.draw_set_transform(at, 0.0, Vector2.ONE * scale)
	on.draw_circle(Vector2(0, -11), 4.6, Color("6f566c"))
	on.draw_line(Vector2(-2, -14), Vector2(-9, -22), Color("cbb8c0"), 1.6, true)
	on.draw_line(Vector2(2, -14), Vector2(9, -22), Color("cbb8c0"), 1.6, true)


static func lantern(on: CanvasItem, at: Vector2, scale: float, time: float, light: float = 1.0) -> void:
	var flicker := light * (0.92 + 0.08 * sin(time * 9.0) * sin(time * 5.3))
	glow(on, at, 120.0 * scale, Color(1.0, 0.72, 0.3, 0.42 * flicker))
	glow(on, at, 52.0 * scale, Color(1.0, 0.85, 0.5, 0.6 * flicker))
	on.draw_set_transform(at, 0.08 * sin(time * 3.0), Vector2.ONE * scale)
	var metal := Color("6b4a2e")
	on.draw_arc(Vector2(0, -17), 9.0, PI, TAU, 16, metal, 2.6, true)
	on.draw_rect(Rect2(-10, -12, 20, 25), Color(1.0, 0.86, 0.5).lerp(Color("6d5a3c"), 1.0 - flicker))
	on.draw_colored_polygon(PackedVector2Array([Vector2(-5, 10), Vector2(-4, 0), Vector2(0, -8), Vector2(4, 0), Vector2(5, 10)]), Color(1.0, 0.98, 0.85, 0.35 + 0.65 * light))
	for x: float in [-10.0, 0.0, 10.0]:
		on.draw_line(Vector2(x, -12), Vector2(x, 13), metal, 1.8 if x == 0.0 else 2.8)
	on.draw_colored_polygon(PackedVector2Array([Vector2(-14, -11), Vector2(-7, -18), Vector2(7, -18), Vector2(14, -11)]), metal)
	on.draw_rect(Rect2(-13, 12, 26, 5), metal)


static func jar(on: CanvasItem, at: Vector2, scale: float, time: float, bugs: int = 5) -> void:
	if bugs > 0:
		glow(on, at + Vector2(0, 3) * scale, 44.0 * scale, Color(0.85, 1.0, 0.4, 0.4 + 0.08 * sin(time * 2.0)))
	on.draw_set_transform(at, 0.0, Vector2.ONE * scale)
	var glass := PackedVector2Array([
		Vector2(-10, -13), Vector2(-15, -7), Vector2(-16, -2), Vector2(-16, 15), Vector2(-13, 20),
		Vector2(13, 20), Vector2(16, 15), Vector2(16, -2), Vector2(15, -7), Vector2(10, -13),
	])
	on.draw_colored_polygon(glass, Color(0.62, 0.85, 0.85, 0.24))
	for i in bugs:
		var spot := Vector2(9.0 * sin(time * (0.7 + i * 0.13) + i * 2.4), 4.0 + 10.0 * sin(time * (0.9 + i * 0.11) + i * 1.7))
		glow(on, at + spot * scale, 8.0 * scale, Color(0.85, 1.0, 0.4, 0.8))
		on.draw_circle(at + spot * scale, 1.9 * scale, Color(0.96, 1.0, 0.7))
	on.draw_set_transform(at, 0.0, Vector2.ONE * scale)
	glass.append(glass[0])
	on.draw_polyline(glass, Color(0.86, 0.97, 0.95, 0.85), 1.6, true)
	on.draw_line(Vector2(-11.5, -3), Vector2(-11.5, 12), Color(1, 1, 1, 0.55), 2.0, true)
	on.draw_rect(Rect2(-12, -20, 24, 7), Color("b9793f"))
	on.draw_rect(Rect2(-12, -20, 24, 2.5), Color("dba566"))


static func gem(on: CanvasItem, at: Vector2, scale: float) -> void:
	on.draw_set_transform(at, 0.0, Vector2.ONE * scale)
	on.draw_colored_polygon(PackedVector2Array([Vector2(-16, -5), Vector2(-9, -15), Vector2(9, -15), Vector2(16, -5), Vector2(0, 17)]), Color("5fb7ad"))
	on.draw_colored_polygon(PackedVector2Array([Vector2(-6, -5), Vector2(0, -15), Vector2(6, -5), Vector2(0, 17)]), Color("9fe0d3"))
