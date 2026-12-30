extends Control
## In-run overlay: bars, timer, weapons, boss bar, damage numbers, merchant compass, touch sticks.

const UI := preload("res://scripts/ui/ui_kit.gd")
const MAX_NUMBERS := 28

var game
var screen
var controls
var _numbers: Array[Dictionary] = []
var _message := ""
var _message_color := Color.WHITE
var _message_time := 0.0
var _font: Font

func setup(game_ref, screen_ref, controls_ref) -> void:
	game = game_ref
	screen = screen_ref
	controls = controls_ref
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	game.hud_message.connect(func(text, color):
		_message = text
		_message_color = color
		_message_time = 3.5)
	game.damage_number.connect(_add_number)

func _add_number(pos: Vector3, amount: float, crit: bool, hurt: bool) -> void:
	if not visible or not Save.setting("numbers"):
		return
	if _numbers.size() >= MAX_NUMBERS:
		_numbers.pop_front()
	_numbers.append({"pos": pos + Vector3(randf_range(-0.3, 0.3), 0, 0), "text": str(int(ceil(amount))), "crit": crit, "hurt": hurt, "age": 0.0})

func reset() -> void:
	_numbers.clear()
	_message_time = 0.0

func _process(delta: float) -> void:
	if not visible or game.state == game.State.PAUSED or game.state == game.State.CHOOSING:
		queue_redraw()
		return
	_message_time -= delta
	for n in _numbers:
		n.age += delta
	while not _numbers.is_empty() and _numbers[0].age > 0.7:
		_numbers.pop_front()
	queue_redraw()

func _text(pos: Vector2, text: String, size: int, color: Color, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var w := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	if align == HORIZONTAL_ALIGNMENT_CENTER:
		pos.x -= w * 0.5
	elif align == HORIZONTAL_ALIGNMENT_RIGHT:
		pos.x -= w
	draw_string_outline(_font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 6, Color(0, 0, 0, 0.85))
	draw_string(_font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

func _bar(rect: Rect2, ratio: float, color: Color) -> void:
	draw_rect(rect, Color(0, 0.02, 0.04, 0.85))
	var cells := int(rect.size.x / 9.0)
	var filled := int(ceil(clampf(ratio, 0.0, 1.0) * cells))
	for i in filled:
		draw_rect(Rect2(rect.position + Vector2(2 + i * 9.0, 2), Vector2(7, rect.size.y - 4)), color)
	draw_rect(rect, Color(color, 0.7), false, 1.5)

func _draw() -> void:
	if game == null or game.state == game.State.ATTRACT:
		return
	_font = get_theme_default_font()
	var area: Rect2 = controls.safe_rect()
	var player = game.player
	for n in _numbers:
		if game.camera.is_position_behind(n.pos):
			continue
		var p: Vector2 = screen.project(game.camera, n.pos) - Vector2(0, n.age * 60.0)
		var color := Color(1.0, 0.35, 0.3) if n.hurt else (Color(1.0, 0.85, 0.2) if n.crit else Color.WHITE)
		color.a = clampf((0.7 - n.age) * 4.0, 0.0, 1.0)
		_text(p, n.text + ("!" if n.crit else ""), 30 if n.crit or n.hurt else 20, color, HORIZONTAL_ALIGNMENT_CENTER)
	for e in game.enemies.list:
		if e.elite or e.display_name != "":
			var p: Vector2 = screen.project(game.camera, e.pos + Vector3(0, 2.1 * e.size, 0))
			if e.display_name != "":
				_text(p - Vector2(0, 8), e.display_name, 17, Color(0.75, 0.55, 1.0), HORIZONTAL_ALIGNMENT_CENTER)
			_bar(Rect2(p - Vector2(32, 0), Vector2(64, 8)), e.hp / e.max_hp, Color(1.0, 0.7, 0.2))
	# experience across the top
	var top := area.position.y + 6.0
	_bar(Rect2(area.position.x + 10, top, area.size.x - 20, 14), float(game.xp) / game.xp_needed, Color(0.3, 0.75, 1.0))
	var x := area.position.x + 14.0
	_bar(Rect2(x, top + 24, 270, 24), player.hp / player.max_hp, Color(0.95, 0.28, 0.3))
	_text(Vector2(x + 135, top + 43), "HP %d / %d" % [int(ceil(player.hp)), int(player.max_hp)], 18, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	_text(Vector2(x, top + 72), "LV %d    ◆ %d    KILLS %d" % [game.level, game.coins, game.kills], 19, UI.ACCENT)
	var y := top + 100.0
	for w in game.weapons.owned:
		var d: WeaponData = w.data
		var color := d.evolved_color if w.evolved else d.color
		var title := d.evolved_name + " ★" if w.evolved else "%s %d" % [d.display_name, w.level]
		draw_rect(Rect2(x, y - 13, 6, 16), color)
		_text(Vector2(x + 14, y), title, 17, color.lightened(0.35))
		y += 24.0
	var cx := area.position.x + area.size.x * 0.5
	_text(Vector2(cx, top + 48), UI.time_text(game.time), 32, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	var boss = game.enemies.boss
	if boss != null:
		var w := minf(520.0, area.size.x * 0.4)
		_bar(Rect2(cx - w * 0.5, top + 60, w, 18), boss.hp / boss.max_hp, Color(1.0, 0.2, 0.45))
		_text(Vector2(cx, top + 100), boss.data.display_name, 20, Color(1.0, 0.5, 0.6), HORIZONTAL_ALIGNMENT_CENTER)
		_pointer(boss.pos, Color(1.0, 0.25, 0.4), "BOSS", area)
	elif not game.director.boss_spawned:
		_text(Vector2(cx, top + 70), "APEX IN " + UI.time_text(maxf(0.0, game.planet.boss_time - game.time)), 15, UI.DIM, HORIZONTAL_ALIGNMENT_CENTER)
	if game.merchant.active:
		# only a vague direction hint: the trader stays hidden until you look
		_pointer(game.merchant.position, Color(0.8, 0.55, 1.0, 0.55 + 0.35 * sin(Time.get_ticks_msec() * 0.005)), "?", area)
		if game.merchant.progress > 0.0:
			_bar(Rect2(cx - 90, area.end.y * 0.68, 180, 12), game.merchant.progress / 0.8, Color(0.8, 0.55, 1.0))
	if _message_time > 0.0 and (game.state == game.State.PLAYING or game.state == game.State.ENDING):
		var c := _message_color
		c.a = minf(1.0, _message_time)
		var size := 26 if _message.length() < 40 else 20
		_text(Vector2(cx, area.position.y + area.size.y * 0.24), _message, size, c, HORIZONTAL_ALIGNMENT_CENTER)
	controls.draw_overlay(self)

func _pointer(world_pos: Vector3, color: Color, text: String, area: Rect2) -> void:
	var p: Vector2 = screen.project(game.camera, world_pos)
	if not game.camera.is_position_behind(world_pos) and area.grow(-40).has_point(p):
		return
	var rel: Vector3 = (world_pos - game.player.position).rotated(Vector3.UP, -game.camera.yaw)
	var dir := Vector2(rel.x, rel.z).normalized()
	var at := area.get_center() + dir * Vector2(area.size.x * 0.34, area.size.y * 0.34)
	var side := dir.orthogonal() * 11.0
	draw_colored_polygon(PackedVector2Array([at + dir * 18.0, at + side, at - side]), color)
	_text(at - dir * 22.0 + Vector2(0, 6), text, 18, color, HORIZONTAL_ALIGNMENT_CENTER)
