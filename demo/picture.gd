class_name DemoPicture
extends Control
## Shows one animated picture inside a layout.

var kind: DemoArt.Kind
var art_scale := 1.0

var _time := 0.0


static func create(picture: DemoArt.Kind, height: float) -> DemoPicture:
	var node := DemoPicture.new()
	node.kind = picture
	node.art_scale = height / 56.0
	node.custom_minimum_size = Vector2(height * 1.1, height)
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return node


func _process(delta: float) -> void:
	_time += delta
	if is_visible_in_tree():
		queue_redraw()


func _draw() -> void:
	DemoArt.draw(self, kind, size / 2.0, art_scale, _time)
