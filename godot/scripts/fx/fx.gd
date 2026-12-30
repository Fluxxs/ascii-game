extends Node3D
## Pooled visual effects: particles, gibs, ground pools, rings, beams, flashes, shake and hitstop.

const MAX_PARTICLES := [220, 450, 800]
const MAX_DECALS := [60, 140, 220]
const RINGS := 20
const BEAMS := 12
const LIGHTS := 3

var capacity := 450
var _p: Array = []
var _p_count := 0
var _pmm: MultiMesh
var _decals: MultiMesh
var _decal_next := 0
var _rings: Array = []
var _beams: Array = []
var _lights: Array = []
var _light_next := 0
var shake := 0.0
var hitstop := 0.0
## Set by the game: called with (amount) for screen flashes.
var on_flash := Callable()

func setup(quality: int) -> void:
	for c in get_children():
		c.queue_free()
	capacity = MAX_PARTICLES[quality]
	_p.clear()
	_p_count = 0
	for i in capacity:
		_p.append({"pos": Vector3.ZERO, "vel": Vector3.ZERO, "life": 0.0, "max": 1.0, "size": 0.1, "gravity": 9.0, "color": Color.WHITE})

	var cube := BoxMesh.new()
	cube.size = Vector3.ONE
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	cube.material = mat
	_pmm = _multimesh(cube, capacity)

	var disc := PlaneMesh.new()
	disc.size = Vector2(2, 2)
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	var r := RandomNumberGenerator.new()
	r.seed = 7
	for y in 32:
		for x in 32:
			var d := Vector2(x - 15.5, y - 15.5).length() / 15.5
			var on := d < 0.55 + r.randf() * 0.3 or (d < 1.0 and r.randf() < 0.08)
			img.set_pixel(x, y, Color(1, 1, 1, 1.0 if on else 0.0))
	var dmat := StandardMaterial3D.new()
	dmat.albedo_texture = ImageTexture.create_from_image(img)
	dmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	dmat.vertex_color_use_as_albedo = true
	disc.material = dmat
	_decals = _multimesh(disc, MAX_DECALS[quality])
	for i in _decals.instance_count:
		_decals.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ZERO), Vector3.ZERO))
	_decal_next = 0

	_rings.clear()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.86
	torus.outer_radius = 1.0
	torus.rings = 28
	torus.ring_segments = 4
	for i in RINGS:
		_rings.append(_pooled(torus, {"life": 0.0, "max": 1.0, "radius": 1.0, "grow": true}))
	_beams.clear()
	var beam := BoxMesh.new()
	beam.size = Vector3.ONE
	for i in BEAMS:
		_beams.append(_pooled(beam, {"life": 0.0, "width": 0.2}))
	_lights.clear()
	for i in LIGHTS:
		var l := OmniLight3D.new()
		l.omni_range = 7.0
		l.visible = false
		add_child(l)
		_lights.append({"node": l, "life": 0.0, "max": 1.0, "energy": 1.0})

func _multimesh(mesh: Mesh, count: int) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = count
	mm.visible_instance_count = 0 if mesh is BoxMesh else count
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# instances move every frame: give culling a fixed arena sized box
	mi.custom_aabb = AABB(Vector3(-70, -2, -70), Vector3(140, 20, 140))
	add_child(mi)
	return mm

func _pooled(mesh: Mesh, extra: Dictionary) -> Dictionary:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mi.material_override = mat
	mi.visible = false
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	extra["node"] = mi
	extra["mat"] = mat
	return extra

func clear() -> void:
	_p_count = 0
	shake = 0.0
	hitstop = 0.0

func particle(pos: Vector3, vel: Vector3, color: Color, size: float, life: float, gravity := 9.0) -> void:
	var i := _p_count
	if i >= capacity:
		i = randi() % capacity
	else:
		_p_count += 1
	var p: Dictionary = _p[i]
	p.pos = pos
	p.vel = vel
	p.color = color
	p.size = size
	p.life = life
	p.max = life
	p.gravity = gravity

func burst(pos: Vector3, color: Color, count: int, speed: float, size := 0.1, gravity := 9.0) -> void:
	for i in count:
		var v := Vector3(randf_range(-1, 1), randf_range(0.1, 1.2), randf_range(-1, 1)) * speed
		particle(pos, v, color.lightened(randf() * 0.3), size * randf_range(0.7, 1.4), randf_range(0.25, 0.65), gravity)

## Body parts that bounce and linger.
func gibs(pos: Vector3, color: Color, count: int, size: float) -> void:
	for i in count:
		var v := Vector3(randf_range(-4, 4), randf_range(3, 7), randf_range(-4, 4))
		particle(pos, v, color.darkened(randf() * 0.3), size * randf_range(0.7, 1.5), randf_range(0.9, 1.6), 18.0)

func pool(pos: Vector3, color: Color, radius: float) -> void:
	var b := Basis(Vector3.UP, randf() * TAU).scaled(Vector3(radius, 1, radius * randf_range(0.7, 1.1)))
	_decals.set_instance_transform(_decal_next, Transform3D(b, Vector3(pos.x, 0.015 + (_decal_next % 10) * 0.001, pos.z)))
	_decals.set_instance_color(_decal_next, color)
	_decal_next = (_decal_next + 1) % _decals.instance_count

func _ring(pos: Vector3, radius: float, life: float, color: Color, grow: bool) -> void:
	for r in _rings:
		if r.life <= 0.0:
			r.life = life
			r.max = life
			r.radius = radius
			r.grow = grow
			r.mat.albedo_color = color
			r.node.position = Vector3(pos.x, 0.12, pos.z)
			r.node.visible = true
			return

func ring(pos: Vector3, radius: float, color: Color) -> void:
	_ring(pos, radius, 0.3, color, true)

## Warning circle shown before an area attack lands.
func telegraph(pos: Vector3, radius: float, time: float, color: Color) -> void:
	_ring(pos, radius, time, color, false)

func beam(from: Vector3, to: Vector3, color: Color, width: float) -> void:
	for b in _beams:
		if b.life <= 0.0:
			b.life = 0.18
			b.width = width
			b.mat.albedo_color = color
			var node: MeshInstance3D = b.node
			var mid := (from + to) * 0.5
			var length := from.distance_to(to)
			var basis := Basis.looking_at((to - from).normalized(), Vector3.UP)
			node.transform = Transform3D(basis.scaled_local(Vector3(width, width, length)), mid)
			node.visible = true
			return

func light(pos: Vector3, color: Color, energy: float, life: float) -> void:
	var l: Dictionary = _lights[_light_next]
	_light_next = (_light_next + 1) % LIGHTS
	l.node.position = pos
	l.node.light_color = color
	l.life = life
	l.max = life
	l.energy = energy
	l.node.visible = true

func explosion(pos: Vector3, radius: float, color: Color) -> void:
	ring(pos, radius, color.lightened(0.4))
	burst(pos, color, int(8 + radius * 8), 3.0 + radius, 0.18)
	burst(pos, Color(1.0, 0.9, 0.5), 8, 2.0, 0.25, -2.0)
	for i in 6:
		particle(pos + Vector3(randf_range(-1, 1), 0.3, randf_range(-1, 1)) * radius * 0.5, Vector3(0, randf_range(0.5, 1.5), 0), Color(0.3, 0.27, 0.26), 0.35, randf_range(0.6, 1.0), -0.5)
	light(pos + Vector3(0, 1, 0), color, 3.0, 0.3)
	add_shake(0.12 + radius * 0.07)
	Audio.play("explosion")

func add_shake(amount: float) -> void:
	shake = minf(0.6, maxf(shake, amount))

func add_hitstop(seconds: float) -> void:
	hitstop = minf(0.09, maxf(hitstop, seconds))

func flash(amount: float) -> void:
	if on_flash.is_valid():
		on_flash.call(amount)

func tick(delta: float) -> void:
	shake = maxf(0.0, shake - delta * 1.6)
	var i := 0
	while i < _p_count:
		var p: Dictionary = _p[i]
		p.life -= delta
		if p.life <= 0.0:
			_p_count -= 1
			_p[i] = _p[_p_count]
			_p[_p_count] = p
			continue
		p.vel.y -= p.gravity * delta
		p.pos += p.vel * delta
		if p.pos.y < 0.05:
			p.pos.y = 0.05
			p.vel = Vector3(p.vel.x * 0.55, -p.vel.y * 0.35, p.vel.z * 0.55)
		var s: float = p.size * minf(1.0, p.life / p.max * 2.0)
		_pmm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3(s, s, s)), p.pos))
		_pmm.set_instance_color(i, p.color)
		i += 1
	_pmm.visible_instance_count = _p_count
	for r in _rings:
		if r.life > 0.0:
			r.life -= delta
			var k: float = 1.0 - maxf(r.life, 0.0) / r.max
			var s: float = r.radius * (0.2 + 0.8 * k) if r.grow else r.radius * (1.0 + 0.04 * sin(k * 30.0))
			r.node.scale = Vector3(s, 0.3, s)
			if r.life <= 0.0:
				r.node.visible = false
	for b in _beams:
		if b.life > 0.0:
			b.life -= delta
			var w: float = b.width * maxf(0.0, b.life / 0.18)
			var n: MeshInstance3D = b.node
			var s := n.transform.basis.get_scale()
			n.transform.basis = n.transform.basis.orthonormalized().scaled_local(Vector3(maxf(w, 0.001), maxf(w, 0.001), s.z))
			if b.life <= 0.0:
				n.visible = false
	for l in _lights:
		if l.life > 0.0:
			l.life -= delta
			l.node.light_energy = l.energy * maxf(0.0, l.life / l.max)
			if l.life <= 0.0:
				l.node.visible = false
