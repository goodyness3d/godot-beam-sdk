class_name DemoBackdrop
extends Control
## The night meadow behind every screen.

## Shows a few drifting fireflies. Turned off during a round, so nobody chases them.
var ambient := true

var _time := 0.0
var _stars: Array[Vector3] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var random := RandomNumberGenerator.new()
	random.seed = 11
	for i in 70:
		_stars.append(Vector3(random.randf(), random.randf() * 0.55, random.randf()))


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	var w := size.x
	var h := size.y
	var top := Color("0c1730")
	var low := Color("2a5359")
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(w, 0), Vector2(w, h), Vector2(0, h)]), PackedColorArray([top, top, low, low]))
	for star in _stars:
		draw_circle(Vector2(star.x * w, star.y * h), 0.8 + star.z, Color(1, 1, 0.9, 0.35 + 0.35 * sin(_time * (0.5 + star.z) + star.z * 20.0)))
	var moon := Vector2(w * 0.83, h * 0.2)
	DemoArt.glow(self, moon, 150.0, Color(0.95, 0.93, 0.75, 0.28))
	draw_circle(moon, 36.0, Color("f3ecd0"))
	draw_circle(moon + Vector2(-10, -8), 7.0, Color("ddd5b5"))
	draw_circle(moon + Vector2(12, 9), 5.0, Color("ddd5b5"))
	_draw_hill(h * 0.66, 34.0, 0.0052, 1.0, Color("1d4148"))
	_draw_trees(h * 0.80, Color("15333a"))
	_draw_hill(h * 0.80, 22.0, 0.0071, 4.0, Color("15333a"))
	_draw_hill(h * 0.92, 12.0, 0.011, 2.0, Color("0d252a"))
	if ambient:
		for i in 9:
			var at := Vector2(
				w * fposmod(0.11 * i + 0.03 * sin(_time * 0.21 + i * 2.0), 1.0),
				h * (0.62 + 0.24 * sin(_time * 0.17 + i * 1.9)))
			DemoArt.firefly(self, at, 0.42, _time * 0.8 + i * 1.3)
		draw_set_transform(Vector2.ZERO)
	for i in int(w / 11.0) + 1:
		var x := i * 11.0 + 5.0 * sin(i * 12.9)
		var tall := 20.0 + 16.0 * absf(sin(i * 4.7))
		var sway := 5.0 * sin(_time * 1.1 + i * 0.35)
		draw_colored_polygon(PackedVector2Array([Vector2(x - 3.0, h), Vector2(x + 3.0, h), Vector2(x + sway, h - tall)]), Color("0a1c20"))


func _draw_hill(base: float, height: float, frequency: float, phase: float, color: Color) -> void:
	var points := PackedVector2Array()
	for i in 41:
		var x := size.x * i / 40.0
		points.append(Vector2(x, base - height * sin(x * frequency + phase)))
	points.append(size)
	points.append(Vector2(0, size.y))
	draw_colored_polygon(points, color)


func _draw_trees(base: float, color: Color) -> void:
	for i in int(size.x / 58.0) + 1:
		var x := i * 58.0 + 20.0 * sin(i * 7.3)
		var tall := 62.0 + 34.0 * absf(sin(i * 3.1))
		var foot := base + 22.0
		for tier in 3:
			var width := 24.0 - tier * 5.0
			var y := foot - tall * 0.26 * tier
			draw_colored_polygon(PackedVector2Array([Vector2(x - width, y), Vector2(x + width, y), Vector2(x, y - tall * 0.5)]), color)
