extends Node3D
## Simulates all enemies as pooled data and draws each species with a single MultiMesh.

const Models := preload("res://scripts/models/enemy_models.gd")
const CAPACITY := 240
const CELL := 3.0

class Enemy:
	var alive := false
	var id := 0
	var data: EnemyData
	var pos := Vector3.ZERO
	var knock := Vector3.ZERO
	var dir := Vector3.FORWARD
	var hp := 1.0
	var max_hp := 1.0
	var damage := 1.0
	var speed := 1.0
	var radius := 0.4
	var size := 1.0
	var height := 0.0
	var flash := 0.0
	var slow := 0.0
	var slow_time := 0.0
	var freeze := 0.0
	var cooldown := 1.0
	var state := 0
	var state_time := 0.0
	var pattern := 0
	var elite := false
	var boss := false
	var phase := 0.0
	var charge_dir := Vector3.ZERO
	## Reserved for chat / viewer controlled enemies (future Twitch layer).
	var display_name := ""

var game
var list: Array[Enemy] = []
var _pool: Array[Enemy] = []
var _grid := {}
var _meshes := {}
var _next_id := 1
var boss: Enemy = null

func setup(game_ref) -> void:
	game = game_ref

func reset(planet: PlanetData, species: Dictionary) -> void:
	for c in get_children():
		c.queue_free()
	_meshes.clear()
	for e in list:
		_pool.append(e)
	list.clear()
	_grid.clear()
	boss = null
	var ids := Array(planet.roster)
	ids.append(planet.boss)
	for id in ids:
		var d: EnemyData = species[id]
		var body := planet.body_color
		var accent := planet.accent_color
		match d.model:
			"brute": body = body.darkened(0.2)
			"spitter": body = body.lerp(accent, 0.25)
			"bomber": body = body.lerp(Color(1.0, 0.3, 0.1), 0.55)
			"drifter": body = body.lerp(Color(0.3, 0.6, 1.0), 0.35)
			"carapace": body = body.lerp(Color(0.55, 0.6, 0.7), 0.55)
			"colossus": body = Color(0.34, 0.14, 0.1)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = Models.build(d.model, body.lightened(0.08), accent)
		mm.instance_count = 4 if d.behavior == "boss" else CAPACITY
		mm.visible_instance_count = 0
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.custom_aabb = AABB(Vector3(-60, -1, -60), Vector3(120, 10, 120))
		add_child(mi)
		_meshes[id] = mm

func count() -> int:
	return list.size()

func spawn(data: EnemyData, pos: Vector3, hp_mult := 1.0, damage_mult := 1.0, elite := false) -> Enemy:
	if list.size() >= CAPACITY or not _meshes.has(data.id):
		return null
	var e: Enemy = _pool.pop_back() if not _pool.is_empty() else Enemy.new()
	e.alive = true
	e.id = _next_id
	_next_id += 1
	e.data = data
	e.boss = data.behavior == "boss"
	e.elite = elite
	e.size = data.scale * (1.65 if elite else 1.0)
	e.pos = Vector3(pos.x, 0, pos.z)
	e.knock = Vector3.ZERO
	e.max_hp = data.health * hp_mult * (7.0 if elite else 1.0)
	e.hp = e.max_hp
	e.damage = data.damage * damage_mult * (1.4 if elite else 1.0)
	e.speed = data.speed * randf_range(0.9, 1.1)
	e.radius = data.radius * e.size
	e.height = 0.0
	e.flash = 0.0
	e.slow = 0.0
	e.slow_time = 0.0
	e.freeze = 0.0
	e.cooldown = randf_range(1.0, 2.5)
	e.state = 0
	e.state_time = 0.0
	e.pattern = 0
	e.phase = randf() * TAU
	e.display_name = ""
	list.append(e)
	if e.boss:
		boss = e
	return e

func _rebuild_grid() -> void:
	_grid.clear()
	for e in list:
		var key := Vector2i(floori(e.pos.x / CELL), floori(e.pos.z / CELL))
		var cell = _grid.get(key)
		if cell == null:
			_grid[key] = [e]
		else:
			cell.append(e)

## All living enemies whose body overlaps the circle.
func query(pos: Vector3, radius: float) -> Array[Enemy]:
	var out: Array[Enemy] = []
	var reach := radius + 2.2
	for x in range(floori((pos.x - reach) / CELL), floori((pos.x + reach) / CELL) + 1):
		for z in range(floori((pos.z - reach) / CELL), floori((pos.z + reach) / CELL) + 1):
			var cell = _grid.get(Vector2i(x, z))
			if cell == null:
				continue
			for e in cell:
				if not e.alive:
					continue
				var dx: float = e.pos.x - pos.x
				var dz: float = e.pos.z - pos.z
				var r: float = radius + e.radius
				if dx * dx + dz * dz <= r * r:
					out.append(e)
	return out

func nearest(pos: Vector3, max_range: float) -> Enemy:
	var best: Enemy = null
	var best_d := max_range
	for e in list:
		var dx := e.pos.x - pos.x
		var dz := e.pos.z - pos.z
		var d := sqrt(dx * dx + dz * dz) - e.radius
		if d < best_d:
			best_d = d
			best = e
	return best

func damage(e: Enemy, amount: float, source: String, crit := false, knock := Vector3.ZERO) -> void:
	if not e.alive:
		return
	var dealt := maxf(1.0, amount - e.data.armor)
	e.hp -= dealt
	e.flash = 1.0
	if not e.boss:
		e.knock += knock / e.data.mass
	game.on_enemy_damaged(e, minf(dealt, dealt + e.hp), dealt, source, crit)
	if e.hp <= 0.0:
		_die(e, false)

func damage_area(pos: Vector3, radius: float, amount: float, source: String, knockback := 0.0, slow := 0.0, skip: Enemy = null) -> void:
	for e in query(pos, radius):
		if e == skip:
			continue
		var away := Vector3(e.pos.x - pos.x, 0, e.pos.z - pos.z).normalized()
		if slow > 0.0:
			apply_slow(e, slow)
		damage(e, amount, source, false, away * knockback)

func apply_slow(e: Enemy, slow: float) -> void:
	if e.boss:
		e.slow = maxf(e.slow, slow * 0.35)
		e.slow_time = 2.0
		return
	e.slow = maxf(e.slow, minf(slow, 0.7))
	e.slow_time = 2.0
	if randf() < (0.5 if slow > 0.7 else 0.1):
		e.freeze = 1.4

## Marks the enemy dead; it is returned to the pool at the end of the tick.
func _die(e: Enemy, self_destruct: bool) -> void:
	e.alive = false
	game.on_enemy_killed(e, self_destruct)
	if e == boss:
		boss = null

func tick(delta: float) -> void:
	_rebuild_grid()
	var player = game.player
	var target: Vector3 = player.position
	var world = game.world
	var frame := Engine.get_process_frames()
	for i in list.size():
		var e := list[i]
		if not e.alive:
			continue
		e.flash = maxf(0.0, e.flash - delta * 7.0)
		if e.slow_time > 0.0:
			e.slow_time -= delta
			if e.slow_time <= 0.0:
				e.slow = 0.0
		if e.freeze > 0.0:
			e.freeze -= delta
		var to := Vector3(target.x - e.pos.x, 0, target.z - e.pos.z)
		var dist := to.length()
		var toward := to / maxf(dist, 0.001)
		var move := Vector3.ZERO
		var frozen := e.freeze > 0.0
		if not frozen:
			e.cooldown -= delta
			match e.data.behavior:
				"ranged":
					e.dir = toward
					if dist > 8.0:
						move = toward
					elif dist < 5.0:
						move = -toward * 0.7
					else:
						move = toward.cross(Vector3.UP) * (0.35 if e.id % 2 == 0 else -0.35)
					if e.cooldown <= 0.0 and dist < 12.0:
						e.cooldown = 1.6 if e.elite else 2.6
						var shots := 5 if e.elite else 1
						for s in shots:
							var d := toward.rotated(Vector3.UP, (s - (shots - 1) * 0.5) * 0.22)
							game.projectiles.spawn_hostile(e.pos + Vector3(0, 0.9, 0) + d * 0.7, d * 8.0, e.damage, game.planet.accent_color)
						Audio.play("spit")
				"explode":
					e.dir = toward
					if e.state == 0:
						move = toward
						if dist < 1.7:
							e.state = 1
							e.state_time = 0.75
							game.fx.telegraph(e.pos, 2.4 * e.size, 0.75, Color(1.0, 0.25, 0.1))
					else:
						e.state_time -= delta
						e.flash = 0.5 + 0.5 * sin(e.state_time * 40.0)
						if e.state_time <= 0.0:
							game.fx.explosion(e.pos + Vector3(0, 0.6, 0), 2.4 * e.size, Color(1.0, 0.35, 0.1))
							if dist < 2.4 * e.size + 0.3:
								player.take_damage(e.damage)
							e.hp = 0.0
							_die(e, true)
							damage_area(e.pos, 2.4 * e.size, 30.0, "bomber", 5.0)
							continue
				"charge":
					e.state_time -= delta
					if e.state == 0:
						move = toward
						e.dir = toward
						if dist < 7.0 and e.cooldown <= 0.0:
							e.state = 1
							e.state_time = 0.55
					elif e.state == 1:
						e.dir = toward
						e.flash = 0.35
						if e.state_time <= 0.0:
							e.state = 2
							e.state_time = 0.6
							e.charge_dir = toward
					else:
						move = e.charge_dir * 4.0
						if e.state_time <= 0.0:
							e.state = 0
							e.cooldown = 3.0
				"boss":
					e.dir = toward
					move = toward if dist > 3.0 else Vector3.ZERO
					_boss_attacks(e, delta, toward, dist)
				"fly":
					e.dir = toward
					move = (toward + toward.cross(Vector3.UP) * sin(frame * 0.04 + e.phase) * 0.7).normalized()
				_:
					e.dir = toward
					move = toward
		var velocity := move * e.speed * (1.0 - e.slow) + e.knock * 4.0
		e.knock = e.knock.lerp(Vector3.ZERO, minf(1.0, delta * 8.0))
		# separation, staggered so only a third of the crowd recomputes each frame
		if not e.boss and (e.id + frame) % 3 == 0:
			var push := Vector3.ZERO
			for o in query(e.pos, e.radius * 0.6):
				if o != e:
					var away := Vector3(e.pos.x - o.pos.x, 0, e.pos.z - o.pos.z)
					push += away.normalized() * (0.09 * minf(o.data.mass / e.data.mass, 2.0))
			e.pos += push.limit_length(0.18)
		e.pos += velocity * delta
		var flying := e.data.behavior == "fly"
		if not flying and not e.boss:
			e.pos = world.resolve(e.pos, e.radius * 0.7)
		# contact damage
		if not frozen and dist < e.radius + 0.45 and e.data.behavior != "explode":
			player.take_damage(e.damage)
	# recycle the dead
	var j := list.size() - 1
	while j >= 0:
		if not list[j].alive:
			_pool.append(list[j])
			list[j] = list[list.size() - 1]
			list.pop_back()
		j -= 1
	render()

func _boss_attacks(e: Enemy, delta: float, toward: Vector3, dist: float) -> void:
	var enraged := e.hp < e.max_hp * 0.5
	e.state_time -= delta
	if e.state == 1:
		# winding up a ground slam
		if e.state_time <= 0.0:
			e.state = 0
			game.fx.explosion(e.pos + Vector3(0, 0.5, 0), 5.0, game.planet.accent_color)
			if dist < 5.3:
				game.player.take_damage(e.damage * 1.3)
		return
	if e.state == 2:
		e.pos += e.charge_dir * 11.0 * delta
		if e.state_time <= 0.0:
			e.state = 0
		return
	if e.cooldown > 0.0:
		return
	e.cooldown = 2.2 if enraged else 3.2
	e.pattern = (e.pattern + 1) % 4
	match e.pattern:
		0:
			var n := 22 if enraged else 16
			for i in n:
				var d := Vector3(cos(TAU * i / n), 0, sin(TAU * i / n))
				game.projectiles.spawn_hostile(e.pos + Vector3(0, 1.0, 0) + d * e.radius, d * 6.5, e.damage * 0.5, game.planet.accent_color)
			Audio.play("spit", 0.6)
		1:
			e.state = 1
			e.state_time = 1.1
			game.fx.telegraph(e.pos, 5.0, 1.1, Color(1.0, 0.2, 0.1))
		2:
			var minion: EnemyData = game.species[game.planet.roster[0]]
			for i in (10 if enraged else 6):
				var a := TAU * i / (10.0 if enraged else 6.0)
				spawn(minion, e.pos + Vector3(cos(a), 0, sin(a)) * 3.0, game.planet.difficulty, game.planet.difficulty)
			Audio.play("boss", 1.4)
		3:
			e.state = 2
			e.state_time = clampf(dist / 11.0 + 0.2, 0.3, 1.0)
			e.charge_dir = toward
			game.fx.telegraph(game.player.position, 2.0, 0.5, Color(1.0, 0.5, 0.1))

func render() -> void:
	var counts := {}
	var time := Time.get_ticks_msec() * 0.001
	for e in list:
		if not e.alive:
			continue
		var mm: MultiMesh = _meshes[e.data.id]
		var i: int = counts.get(e.data.id, 0)
		if i >= mm.instance_count:
			continue
		counts[e.data.id] = i + 1
		var y := e.height
		if e.data.behavior == "fly":
			y += sin(time * 3.0 + e.phase) * 0.18
		var yaw := atan2(e.dir.x, e.dir.z)
		var basis := Basis(Vector3.UP, yaw).scaled(Vector3.ONE * e.size)
		if e.flash > 0.6 and not e.boss:
			# squash on impact
			basis = basis.scaled(Vector3(1.12, 0.86, 1.12))
		mm.set_instance_transform(i, Transform3D(basis, Vector3(e.pos.x, y, e.pos.z)))
		mm.set_instance_color(i, Color(1.5, 1.25, 0.55) if e.elite else Color.WHITE)
		var anim := 0.0 if e.freeze > 0.0 else e.speed * 3.2 * (1.0 - e.slow)
		var frozen := 1.0 if e.freeze > 0.0 else e.slow
		mm.set_instance_custom_data(i, Color(e.flash * 0.8, e.phase, anim, frozen))
	for id in _meshes:
		_meshes[id].visible_instance_count = counts.get(id, 0)
