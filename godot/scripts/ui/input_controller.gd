extends Node
## Multitouch joystick + camera gesture, plus keyboard / mouse for desktop.

const STICK_RADIUS := 90.0

var game
var menus
var touch_mode := false
var _move_finger := -1
var _origin := Vector2.ZERO
var _knob := Vector2.ZERO
## finger index -> last position, for camera drag and pinch
var _look := {}
var _mouse_look := false

func setup(game_ref, menus_ref) -> void:
	game = game_ref
	menus = menus_ref
	process_mode = Node.PROCESS_MODE_ALWAYS
	touch_mode = DisplayServer.is_touchscreen_available() and (OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios"))

## Area free of notches and system bars, in UI coordinates.
func safe_rect() -> Rect2:
	var view := get_viewport().get_visible_rect()
	if not OS.has_feature("mobile"):
		return view.grow(-4)
	var safe := Rect2(DisplayServer.get_display_safe_area())
	var win := Vector2(DisplayServer.window_get_size())
	if safe.size.x <= 0 or win.x <= 0:
		return view
	var k := view.size / win
	return Rect2(safe.position * k, safe.size * k).intersection(view)

func button_rects() -> Dictionary:
	var a := safe_rect()
	var s := Vector2(74, 74)
	var right := a.end.x - s.x - 14
	return {
		"pause": Rect2(Vector2(right, a.position.y + 32), s),
		"zoom_in": Rect2(Vector2(right, a.position.y + 122), s),
		"zoom_out": Rect2(Vector2(right, a.position.y + 208), s),
	}

func release_all() -> void:
	_move_finger = -1
	_look.clear()
	_mouse_look = false
	if game.player:
		game.player.move_input = Vector2.ZERO

func _playing() -> bool:
	return game.state == game.State.PLAYING

func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.physical_keycode:
		KEY_ESCAPE, KEY_P:
			menus.toggle_pause()
		KEY_1, KEY_2, KEY_3:
			menus.pick_card(key.physical_keycode - KEY_1)
		KEY_R:
			menus.try_reroll()

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		touch_mode = true
		_touch(event)
	elif event is InputEventScreenDrag:
		_drag(event)
	elif event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_RIGHT or event.button_index == MOUSE_BUTTON_MIDDLE:
			_mouse_look = event.pressed
		elif event.pressed and _playing():
			if event.button_index == MOUSE_BUTTON_WHEEL_UP:
				game.camera.zoom(-1.0)
			elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				game.camera.zoom(1.0)
			elif event.button_index == MOUSE_BUTTON_LEFT:
				var pressed_button := false
				for id in button_rects():
					if button_rects()[id].has_point(event.position):
						_press(id)
						pressed_button = true
				if not pressed_button:
					_mouse_look = true
		if event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			_mouse_look = false
	elif event is InputEventMouseMotion and _mouse_look and _playing():
		game.camera.orbit(-event.relative.x * 0.006 * float(Save.setting("cam_sens")))

func _press(id: String) -> void:
	match id:
		"pause": menus.toggle_pause()
		"zoom_in": game.camera.zoom(-2.0)
		"zoom_out": game.camera.zoom(2.0)

func _touch(event: InputEventScreenTouch) -> void:
	if not event.pressed:
		if event.index == _move_finger:
			_move_finger = -1
			game.player.move_input = Vector2.ZERO
		_look.erase(event.index)
		return
	if not _playing():
		return
	for id in button_rects():
		if button_rects()[id].grow(6).has_point(event.position):
			_press(id)
			return
	if event.position.x < get_viewport().get_visible_rect().size.x * 0.45 and _move_finger == -1:
		_move_finger = event.index
		_origin = event.position
		_knob = event.position
	else:
		_look[event.index] = event.position

func _drag(event: InputEventScreenDrag) -> void:
	if not _playing():
		return
	if event.index == _move_finger:
		var delta := event.position - _origin
		# the base follows a finger that travels past the rim
		if delta.length() > STICK_RADIUS:
			_origin = event.position - delta.normalized() * STICK_RADIUS
			delta = event.position - _origin
		_knob = event.position
		var v := delta / STICK_RADIUS
		game.player.move_input = Vector2.ZERO if v.length() < 0.12 else v.limit_length(1.0)
	elif _look.has(event.index):
		if _look.size() >= 2:
			var other := Vector2.ZERO
			for k in _look:
				if k != event.index:
					other = _look[k]
			var before: float = _look[event.index].distance_to(other)
			game.camera.zoom((before - event.position.distance_to(other)) * 0.03)
		else:
			game.camera.orbit(-event.relative.x * 0.008 * float(Save.setting("cam_sens")))
		_look[event.index] = event.position

func _process(delta: float) -> void:
	if not _playing():
		if _move_finger != -1 or not _look.is_empty():
			release_all()
		return
	if _move_finger == -1:
		var v := Vector2.ZERO
		if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
			v.x -= 1
		if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
			v.x += 1
		if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
			v.y -= 1
		if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
			v.y += 1
		game.player.move_input = v.normalized()
	if Input.is_physical_key_pressed(KEY_Q):
		game.camera.orbit(-delta * 2.2)
	if Input.is_physical_key_pressed(KEY_E):
		game.camera.orbit(delta * 2.2)

func draw_overlay(canvas: Control) -> void:
	if not _playing():
		return
	var rects := button_rects()
	var font := canvas.get_theme_default_font()
	var glyphs := {"pause": "II", "zoom_in": "+", "zoom_out": "-"}
	for id in rects:
		var r: Rect2 = rects[id]
		canvas.draw_rect(r, Color(0.01, 0.05, 0.08, 0.6))
		canvas.draw_rect(r, Color(0.34, 0.95, 0.72, 0.7), false, 2.0)
		canvas.draw_string(font, r.position + Vector2(0, r.size.y * 0.66), glyphs[id], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 32, Color(0.85, 1.0, 0.95))
	if not touch_mode:
		var a := safe_rect()
		canvas.draw_string(font, Vector2(a.position.x + 14, a.end.y - 12), "WASD move · drag / Q E rotate · wheel zoom · ESC pause", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.7, 0.85, 0.85, 0.7))
		return
	var base := _origin
	var knob := _knob
	if _move_finger == -1:
		var a := safe_rect()
		base = Vector2(a.position.x + 170, a.end.y - 150)
		knob = base
	canvas.draw_arc(base, STICK_RADIUS, 0, TAU, 48, Color(0.34, 0.95, 0.72, 0.45), 3.0)
	canvas.draw_circle(knob, 36.0, Color(0.34, 0.95, 0.72, 0.35))
	var end := safe_rect().end
	canvas.draw_string(font, Vector2(end.x - 430, end.y - 16), "drag right side to rotate · pinch zoom", HORIZONTAL_ALIGNMENT_RIGHT, 414, 15, Color(0.7, 0.85, 0.85, 0.55))
