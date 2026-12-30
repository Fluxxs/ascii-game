extends Node3D
## Experience crystals, coins and rare pickups with magnet behaviour.

const MB := preload("res://scripts/models/mesh_builder.gd")
const CAPACITY := 320
const KINDS := ["xp1", "xp5", "xp25", "coin", "health", "magnet", "chest"]

class Item:
	var kind := "xp1"
	var value := 1
	var pos := Vector3.ZERO
	var pulled := false
	var speed := 0.0
	var phase := 0.0

var game
var list: Array[Item] = []
var _pool: Array[Item] = []
var _meshes := {}

func setup(game_ref) -> void:
	game = game_ref
	for kind in KINDS:
		var m = MB.new()
		match kind:
			"xp1": _crystal(m, 0.13, 0.26, Color(0.2, 0.75, 1.0, 0.8))
			"xp5": _crystal(m, 0.19, 0.36, Color(0.35, 1.0, 0.35, 0.8))
			"xp25":
				_crystal(m, 0.26, 0.5, Color(1.0, 0.3, 0.85, 0.9))
				for x in [-0.3, 0.3]:
					m.tube(Vector3(x, -0.2, 0), Vector3(x * 1.3, 0.25, 0), 0.1, 0.0, Color(1.0, 0.6, 0.95, 0.9), 4)
			"coin":
				m.tube(Vector3(0, 0, -0.05), Vector3(0, 0, 0.05), 0.22, 0.22, Color(1.0, 0.78, 0.15, 0.6), 10)
				m.box(Vector3.ZERO, Vector3(0.07, 0.22, 0.14), Color(1.0, 0.95, 0.5, 0.9))
			"health":
				m.box(Vector3.ZERO, Vector3(0.45, 0.32, 0.45), Color(0.9, 0.95, 0.95, 0.3))
				m.box(Vector3(0, 0.18, 0), Vector3(0.34, 0.05, 0.11), Color(1.0, 0.1, 0.15, 0.9))
				m.box(Vector3(0, 0.18, 0), Vector3(0.11, 0.05, 0.34), Color(1.0, 0.1, 0.15, 0.9))
			"magnet":
				for x in [-0.2, 0.2]:
					m.box(Vector3(x, 0.05, 0), Vector3(0.14, 0.36, 0.14), Color(1.0, 0.15, 0.2, 0.7))
					m.box(Vector3(x, 0.3, 0), Vector3(0.14, 0.14, 0.14), Color(0.95, 0.95, 1.0, 0.7))
				m.box(Vector3(0, -0.17, 0), Vector3(0.54, 0.14, 0.14), Color(1.0, 0.15, 0.2, 0.7))
			"chest":
				m.box(Vector3(0, -0.05, 0), Vector3(0.95, 0.45, 0.62), Color(0.5, 0.3, 0.12, 0.2))
				m.tube(Vector3(-0.47, 0.17, 0), Vector3(0.47, 0.17, 0), 0.31, 0.31, Color(0.65, 0.4, 0.15, 0.25), 8)
				for x in [-0.32, 0.32]:
					m.box(Vector3(x, 0.08, 0), Vector3(0.1, 0.75, 0.66), Color(1.0, 0.8, 0.2, 0.8))
				m.box(Vector3(0, 0.1, 0.33), Vector3(0.18, 0.2, 0.06), Color(0.4, 1.0, 0.9, 0.98))
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = m.commit()
		mm.instance_count = CAPACITY
		mm.visible_instance_count = 0
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.custom_aabb = AABB(Vector3(-70, -1, -70), Vector3(140, 10, 140))
		add_child(mi)
		_meshes[kind] = mm

func _crystal(m, r: float, h: float, col: Color) -> void:
	m.tube(Vector3(0, -h * 0.6, 0), Vector3.ZERO, 0.0, r, col, 5, false)
	m.tube(Vector3.ZERO, Vector3(0, h, 0), r, 0.0, col.lightened(0.25), 5, false)

func clear() -> void:
	_pool.append_array(list)
	list.clear()
	for k in _meshes:
		_meshes[k].visible_instance_count = 0

func drop(kind: String, pos: Vector3, value := 1) -> void:
	if list.size() >= CAPACITY - 1:
		# merge into an existing crystal so no experience is lost
		for it in list:
			if it.kind == kind:
				it.value += value
				return
		return
	var it: Item = _pool.pop_back() if not _pool.is_empty() else Item.new()
	it.kind = kind
	it.value = value
	it.pos = Vector3(pos.x, 0.4, pos.z)
	it.pulled = false
	it.speed = 0.0
	it.phase = randf() * TAU
	list.append(it)

func drop_xp(pos: Vector3, amount: int) -> void:
	while amount > 0:
		var v := 25 if amount >= 25 else (5 if amount >= 5 else 1)
		amount -= v
		var jitter := Vector3(randf_range(-0.5, 0.5), 0, randf_range(-0.5, 0.5))
		drop("xp%d" % v, pos + jitter, v)

func vacuum() -> void:
	for it in list:
		if it.kind.begins_with("xp") or it.kind == "coin":
			it.pulled = true

func tick(delta: float) -> void:
	var p = game.player
	var target: Vector3 = p.position + Vector3(0, 0.8, 0)
	var reach: float = p.pickup_range
	var counts := {}
	var time := Time.get_ticks_msec() * 0.001
	var i := 0
	while i < list.size():
		var it := list[i]
		var dx: float = target.x - it.pos.x
		var dz: float = target.z - it.pos.z
		var d2 := dx * dx + dz * dz
		if not it.pulled and it.kind != "chest" and d2 < reach * reach:
			it.pulled = true
			it.speed = -4.0
		if it.pulled and not p.dead:
			it.speed = minf(it.speed + delta * 34.0, 24.0)
			var to := target - it.pos
			it.pos += to.normalized() * minf(it.speed * delta, to.length())
		if d2 < 0.55 * 0.55 or (it.kind == "chest" and d2 < 1.1 * 1.1):
			if not p.dead:
				var kind := it.kind
				var value := it.value
				_pool.append(it)
				list[i] = list[list.size() - 1]
				list.pop_back()
				game.collect(kind, value)
				continue
		var idx: int = counts.get(it.kind, 0)
		counts[it.kind] = idx + 1
		var y := 0.0 if it.pulled else sin(time * 3.0 + it.phase) * 0.08
		var basis := Basis(Vector3.UP, time * 2.0 + it.phase)
		_meshes[it.kind].set_instance_transform(idx, Transform3D(basis, it.pos + Vector3(0, y, 0)))
		i += 1
	for k in _meshes:
		_meshes[k].visible_instance_count = counts.get(k, 0)
