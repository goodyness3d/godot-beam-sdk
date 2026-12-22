class_name FireflyField
extends Control
## The game: for 30 seconds, sweep the lantern over fireflies and dodge the moths.

signal countdown_changed(number: int) ## 3, 2, 1, then 0 for "Go!"
signal firefly_caught(streak: int)
signal moth_touched
signal final_seconds(seconds: int)
signal round_finished(score: int)

const ROUND_SECONDS := 30.0
const MOTH_PENALTY := 3
const CATCH_RADIUS := 36.0
const MOTH_RADIUS := 30.0
const FIREFLIES := 9
const MOTHS := 3
const TOP := 96.0 # Keeps insects out from under the score.
const KEY_SPEED := 620.0
const JAR_SPOT := Vector2(56, 50) # Where the score's jar is drawn.

var score := 0
var caught := 0
var moths_hit := 0
var time_left := 0.0
var countdown := 0.0
var paused := false

var _bugs: Array[Dictionary] = []
var _effects: Array[Dictionary] = []
var _lantern := Vector2.ZERO
var _last_mouse := Vector2.ZERO
var _streak := 0
var _stunned := 0.0
var _shake := 0.0
var _time := 0.0


func is_active() -> bool:
	return time_left > 0.0


func start_round() -> void:
	score = 0
	caught = 0
	moths_hit = 0
	paused = false
	time_left = ROUND_SECONDS
	countdown = 3.0
	_streak = 0
	_stunned = 0.0
	_shake = 0.0
	_effects.clear()
	_bugs.clear()
	_lantern = size / 2.0
	_last_mouse = get_local_mouse_position()
	for i in FIREFLIES + MOTHS:
		_bugs.append(_new_bug(i >= FIREFLIES))
	countdown_changed.emit(3)


func stop() -> void:
	time_left = 0.0
	countdown = 0.0
	paused = false
	_bugs.clear()
	_effects.clear()
	queue_redraw()


func _process(delta: float) -> void:
	if paused or not is_active():
		return
	_time += delta
	var before := _lantern
	_move_lantern(delta)
	if countdown > 0.0:
		var shown := ceili(countdown)
		countdown = maxf(0.0, countdown - delta)
		if ceili(countdown) != shown:
			countdown_changed.emit(ceili(countdown))
	else:
		_stunned = maxf(0.0, _stunned - delta)
		_shake = maxf(0.0, _shake - delta)
		for i in _bugs.size():
			_move_bug(_bugs[i], delta)
			_check_touch(i, before)
		_count_down(delta)
	for effect in _effects:
		effect["age"] += delta
	_effects = _effects.filter(func(e: Dictionary) -> bool: return e["age"] < e["life"])
	queue_redraw()


func _count_down(delta: float) -> void:
	var shown := ceili(time_left)
	time_left = maxf(0.0, time_left - delta)
	if time_left <= 0.0:
		var final_score := score
		stop()
		round_finished.emit(final_score)
	elif ceili(time_left) != shown and ceili(time_left) <= 5:
		final_seconds.emit(ceili(time_left))


func _move_lantern(delta: float) -> void:
	var mouse := get_local_mouse_position()
	if mouse != _last_mouse:
		_lantern = mouse
		_last_mouse = mouse
	_lantern += Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down") * KEY_SPEED * delta
	_lantern = _lantern.clamp(Vector2.ZERO, size)


func _new_bug(is_moth: bool) -> Dictionary:
	var at := Vector2(randf_range(40.0, size.x - 40.0), randf_range(TOP, size.y - 40.0))
	if is_moth: # Moths fly in from the sides.
		at.x = -40.0 if randf() < 0.5 else size.x + 40.0
	else: # Never appear right under the lantern.
		for attempt in 8:
			if at.distance_to(_lantern) > CATCH_RADIUS * 4.0:
				break
			at = Vector2(randf_range(40.0, size.x - 40.0), randf_range(TOP, size.y - 40.0))
	return {
		"moth": is_moth, "position": at, "angle": randf() * TAU,
		"speed": randf_range(60.0, 90.0) if is_moth else randf_range(50.0, 115.0),
		"phase": randf() * 10.0, "born": _time,
	}


func _move_bug(bug: Dictionary, delta: float) -> void:
	var at: Vector2 = bug["position"]
	var speed: float = bug["speed"]
	if bug["moth"]:
		# Moths are drawn to the light, and hurry near the end.
		var wanted := (_lantern - at).angle()
		if _stunned > 0.0:
			wanted += PI # Scatter after a hit, so one mistake costs only once.
		bug["angle"] = rotate_toward(bug["angle"], wanted, 1.5 * delta)
		speed *= 1.0 + 0.5 * (1.0 - time_left / ROUND_SECONDS)
	else:
		bug["angle"] += randf_range(-4.0, 4.0) * delta
		if not Rect2(30.0, TOP, size.x - 60.0, size.y - TOP - 30.0).has_point(at):
			var middle := Vector2(size.x, size.y + TOP) / 2.0
			bug["angle"] = rotate_toward(bug["angle"], (middle - at).angle(), 6.0 * delta)
	bug["position"] = at + Vector2.from_angle(bug["angle"]) * speed * delta


func _check_touch(index: int, lantern_before: Vector2) -> void:
	var bug := _bugs[index]
	var at: Vector2 = bug["position"]
	# Test the whole sweep, so fast mouse movements do not jump over anything.
	var distance := at.distance_to(Geometry2D.get_closest_point_to_segment(at, lantern_before, _lantern))
	if bug["moth"]:
		if distance > MOTH_RADIUS or _stunned > 0.0:
			return
		_stunned = 1.2
		_shake = 0.4
		_streak = 0
		moths_hit += 1
		score = maxi(0, score - MOTH_PENALTY)
		_effects.append({"text": "−%d" % MOTH_PENALTY, "color": DemoUi.ROSE, "position": at, "age": 0.0, "life": 1.0})
		moth_touched.emit()
	else:
		if distance > CATCH_RADIUS:
			return
		_streak += 1
		caught += 1
		score += 1
		_effects.append({"text": "+1", "color": DemoUi.GLOW, "position": at, "age": 0.0, "life": 0.7})
		_effects.append({"text": "", "position": at, "age": 0.0, "life": 0.55})
		_bugs[index] = _new_bug(false)
		firefly_caught.emit(_streak)


func _draw() -> void:
	if not is_active():
		return
	var shake := Vector2.from_angle(_time * 90.0) * 22.0 * _shake
	for bug in _bugs:
		var at: Vector2 = bug["position"] + shake
		var grow := clampf((_time - bug["born"]) * 3.0, 0.0, 1.0)
		if bug["moth"]:
			DemoArt.moth(self, at, 1.05 * maxf(grow, 0.05), _time + bug["phase"])
		else:
			DemoArt.firefly(self, at, 0.85 * maxf(grow, 0.05), _time + bug["phase"])
	var light := 1.0 if _stunned <= 0.0 else 0.35 + 0.25 * sin(_time * 40.0)
	DemoArt.lantern(self, _lantern + shake, 1.15, _time, light)
	draw_set_transform(Vector2.ZERO)
	if _shake > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.9, 0.3, 0.25, 0.45 * _shake))
	for effect in _effects:
		var progress: float = effect["age"] / effect["life"]
		var start: Vector2 = effect["position"]
		if effect["text"] == "": # A spark that flies into the jar.
			var at := start.lerp(JAR_SPOT, ease(progress, 2.2))
			DemoArt.glow(self, at, 18.0, Color(0.85, 1.0, 0.4, 0.9))
			draw_circle(at, 4.0, Color(0.97, 1.0, 0.75))
		else:
			var color: Color = effect["color"]
			color.a = 1.0 - progress
			var text_at := start + Vector2(-50.0, -24.0 - 46.0 * progress)
			draw_string_outline(DemoUi.bold_font(), text_at, effect["text"], HORIZONTAL_ALIGNMENT_CENTER, 100.0, 30, 8, Color(0.05, 0.1, 0.12, color.a))
			draw_string(DemoUi.bold_font(), text_at, effect["text"], HORIZONTAL_ALIGNMENT_CENTER, 100.0, 30, color)
