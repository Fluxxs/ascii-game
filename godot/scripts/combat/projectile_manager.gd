extends Node3D
## Pooled player and enemy projectiles, one MultiMesh per visual type.

const MB := preload("res://scripts/models/mesh_builder.gd")
const CAPACITY := 320

class Shot:
	var kind := "bullet"
	var pos := Vector3.ZERO
	var vel := Vector3.ZERO
	var life := 1.0
	var damage := 1.0
	var pierce := 0
	var splash := 0.0
	var knockback := 0.0
	var slow := 0.0
	var color := Color.WHITE
	var source := ""
	var crit := false
	var size := 1.0
	var hit_ids := {}

var game
var list: Array[Shot] = []
var _pool: Array[Shot] = []
var _meshes := {}

func setup(game_ref) -> void:
	game = game_ref
	for kind in ["bullet", "rocket", "plasma", "ice", "hostile"]:
		var m = MB.new()
		var white := Color(1, 1, 1, 0.9)
		match kind:
			"bullet":
				m.box(Vector3.ZERO, Vector3(0.11, 0.11, 0.55), white)
			"rocket":
				m.tube(Vector3(0, 0, -0.35), Vector3(0, 0, 0.25), 0.15, 0.15, Color(0.75, 0.8, 0.8, 0.3))
				m.tube(Vector3(0, 0, 0.25), Vector3(0, 0, 0.55), 0.15, 0.0, white)
				m.box(Vector3(0, 0, -0.3), Vector3(0.5, 0.05, 0.18), white)
			"plasma":
				m.ellipsoid(Vector3.ZERO, Vector3(0.28, 0.28, 0.28), white, 8, 5)
			"ice":
				m.tube(Vector3(0, 0, -0.25), Vector3.ZERO, 0.0, 0.17, white, 5)
				m.tube(Vector3.ZERO, Vector3(0, 0, 0.45), 0.17, 0.0, white, 5)
			"hostile":
				m.ellipsoid(Vector3.ZERO, Vector3(0.24, 0.24, 0.24), white, 7, 4)
				m.ellipsoid(Vector3(0, 0, -0.25), Vector3(0.12, 0.12, 0.2), Color(0.6, 0.6, 0.6, 0.8), 5, 3)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = m.commit()
		mm.instance_count = CAPACITY
		mm.visible_instance_count = 0
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.custom_aabb = AABB(Vector3(-70, -1, -70), Vector3(140, 10, 140))
		add_child(mi)
		_meshes[kind] = mm

func clear() -> void:
	_pool.append_array(list)
	list.clear()
	for k in _meshes:
		_meshes[k].visible_instance_count = 0

func acquire(kind: String, pos: Vector3, vel: Vector3) -> Shot:
	if list.size() >= CAPACITY:
		return null
	var s: Shot = _pool.pop_back() if not _pool.is_empty() else Shot.new()
	s.kind = kind
	s.pos = pos
	s.vel = vel
	s.pierce = 0
	s.splash = 0.0
	s.knockback = 0.0
	s.slow = 0.0
	s.size = 1.0
	s.crit = false
	s.hit_ids.clear()
	list.append(s)
	return s

func spawn_hostile(pos: Vector3, vel: Vector3, damage: float, color: Color) -> void:
	var s := acquire("hostile", pos, vel)
	if s:
		s.damage = damage
		s.color = color
		s.life = 3.0

func tick(delta: float) -> void:
	var player = game.player
	var i := 0
	while i < list.size():
		var s := list[i]
		s.life -= delta
		s.pos += s.vel * delta
		var done := s.life <= 0.0
		if s.kind == "hostile":
			var dx: float = s.pos.x - player.position.x
			var dz: float = s.pos.z - player.position.z
			if dx * dx + dz * dz < 0.3:
				player.take_damage(s.damage)
				done = true
		else:
			if s.kind == "rocket" and randf() < 0.7:
				game.fx.particle(s.pos - s.vel.normalized() * 0.4, Vector3(0, 0.6, 0), Color(1.0, 0.6, 0.2), 0.17, 0.3, -1.0)
			for e in game.enemies.query(s.pos, 0.25 * s.size):
				if s.hit_ids.has(e.id):
					continue
				s.hit_ids[e.id] = true
				if s.slow > 0.0:
					game.enemies.apply_slow(e, s.slow)
				if s.splash > 0.0:
					_detonate(s, e)
				game.enemies.damage(e, s.damage, s.source, s.crit, s.vel.normalized() * s.knockback * 0.6)
				if s.pierce <= 0:
					done = true
					break
				s.pierce -= 1
			if done and s.splash > 0.0 and s.kind == "rocket" and s.hit_ids.is_empty():
				_detonate(s, null)
		if done:
			_pool.append(s)
			list[i] = list[list.size() - 1]
			list.pop_back()
		else:
			i += 1
	_render()

func _detonate(s: Shot, direct) -> void:
	if s.kind == "ice":
		game.fx.ring(s.pos, s.splash, s.color)
		game.fx.burst(s.pos, s.color, 6, 2.5, 0.1)
	elif s.kind == "rocket":
		game.fx.explosion(s.pos, s.splash, s.color)
		game.fx.add_hitstop(0.045)
	else:
		game.fx.ring(s.pos, s.splash, s.color)
		game.fx.burst(s.pos, s.color, 5, 3.0, 0.12)
	game.enemies.damage_area(s.pos, s.splash, s.damage * 0.7, s.source, s.knockback * 0.5, s.slow, direct)

func _render() -> void:
	var counts := {}
	for s in list:
		var mm: MultiMesh = _meshes[s.kind]
		var i: int = counts.get(s.kind, 0)
		counts[s.kind] = i + 1
		var yaw := atan2(s.vel.x, s.vel.z)
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s.size), s.pos))
		mm.set_instance_color(i, s.color)
	for k in _meshes:
		_meshes[k].visible_instance_count = counts.get(k, 0)
