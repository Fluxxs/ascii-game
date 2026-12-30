extends Node3D
## Jointed astronaut rig with procedural idle / walk / run / shoot / hit / death animation.

const MB := preload("res://scripts/models/mesh_builder.gd")

var hips: Node3D
var torso: Node3D
var head: Node3D
var arms: Array[Node3D] = []
var forearms: Array[Node3D] = []
var thighs: Array[Node3D] = []
var shins: Array[Node3D] = []
var gun: Node3D
var muzzle: Node3D

var phase := 0.0
var idle_t := 0.0
var recoil := 0.0
var hurt := 0.0
var death := -1.0
var gun_color := Color(1.0, 0.75, 0.2)
var _built_key := ""

func _joint(parent: Node3D, pos: Vector3, builder = null) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	parent.add_child(n)
	if builder != null:
		var mi := MeshInstance3D.new()
		mi.mesh = builder.commit()
		n.add_child(mi)
	return n

func build(suit: Color, trim: Color) -> void:
	var key := str(suit) + str(trim)
	if key == _built_key:
		return
	_built_key = key
	for c in get_children():
		c.queue_free()
	arms.clear()
	forearms.clear()
	thighs.clear()
	shins.clear()
	var dark := Color(0.22, 0.25, 0.3)
	var metal := Color(0.5, 0.55, 0.62)
	var visor := Color(1.0, 0.6, 0.12, 0.45)

	var m = MB.new()
	m.ellipsoid(Vector3(0, 0, 0), Vector3(0.2, 0.14, 0.15), suit.darkened(0.15))
	m.box(Vector3(0, 0.07, 0), Vector3(0.4, 0.08, 0.3), dark)
	m.box(Vector3(0, 0.07, 0.16), Vector3(0.1, 0.07, 0.04), trim)
	for x in [-0.2, 0.2]:
		m.box(Vector3(x, 0.02, 0.03), Vector3(0.08, 0.14, 0.14), dark)
	hips = _joint(self, Vector3(0, 0.92, 0), m)

	m = MB.new()
	m.ellipsoid(Vector3(0, 0.3, 0), Vector3(0.27, 0.34, 0.19), suit, 12, 8)
	m.box(Vector3(0, 0.34, 0.17), Vector3(0.24, 0.2, 0.08), metal)
	m.box(Vector3(-0.05, 0.37, 0.215), Vector3(0.07, 0.05, 0.02), Color(0.2, 1.0, 0.7, 0.98))
	m.box(Vector3(0.06, 0.37, 0.215), Vector3(0.05, 0.05, 0.02), trim)
	m.tube(Vector3(0, 0.56, 0), Vector3(0, 0.66, 0), 0.14, 0.13, dark, 10)
	for x in [-1.0, 1.0]:
		m.ellipsoid(Vector3(x * 0.27, 0.49, 0), Vector3(0.13, 0.1, 0.14), trim)
		m.tube(Vector3(x * 0.1, 0.5, -0.2), Vector3(x * 0.16, 0.58, 0.02), 0.025, 0.025, dark, 5)
	# life support backpack
	m.box(Vector3(0, 0.32, -0.27), Vector3(0.42, 0.55, 0.2), suit.darkened(0.2))
	m.box(Vector3(0, 0.55, -0.38), Vector3(0.3, 0.06, 0.04), trim)
	for x in [-0.12, 0.12]:
		m.tube(Vector3(x, 0.06, -0.38), Vector3(x, 0.5, -0.38), 0.075, 0.075, metal, 8)
		m.ellipsoid(Vector3(x, 0.05, -0.38), Vector3(0.05, 0.03, 0.05), Color(0.3, 0.8, 1.0, 0.98), 6, 4)
	m.tube(Vector3(0.18, 0.55, -0.3), Vector3(0.2, 0.95, -0.32), 0.015, 0.012, metal, 4)
	m.ellipsoid(Vector3(0.2, 0.96, -0.32), Vector3(0.03, 0.03, 0.03), Color(1, 0.2, 0.2, 0.98), 6, 4)
	torso = _joint(hips, Vector3(0, 0.06, 0), m)

	m = MB.new()
	m.ellipsoid(Vector3(0, 0.17, 0), Vector3(0.21, 0.21, 0.21), suit, 14, 10)
	m.ellipsoid(Vector3(0, 0.17, 0.085), Vector3(0.165, 0.13, 0.15), visor, 14, 8)
	m.box(Vector3(0, 0.33, 0.02), Vector3(0.07, 0.06, 0.26), trim)
	for x in [-0.22, 0.22]:
		m.tube(Vector3(x * 0.85, 0.16, 0), Vector3(x * 1.08, 0.16, 0), 0.07, 0.06, metal, 8)
	m.box(Vector3(0.19, 0.29, 0.05), Vector3(0.05, 0.05, 0.08), Color(0.9, 0.97, 1.0, 0.98))
	head = _joint(torso, Vector3(0, 0.62, 0), m)

	for i in 2:
		var x := -1.0 if i == 0 else 1.0
		m = MB.new()
		m.tube(Vector3.ZERO, Vector3(0, -0.29, 0), 0.095, 0.08, suit)
		m.tube(Vector3(0, -0.1, 0), Vector3(0, -0.16, 0), 0.102, 0.098, trim)
		m.ellipsoid(Vector3(0, -0.29, 0), Vector3(0.085, 0.085, 0.085), dark, 8, 5)
		var arm := _joint(torso, Vector3(x * 0.32, 0.45, 0), m)
		arms.append(arm)
		m = MB.new()
		m.tube(Vector3.ZERO, Vector3(0, -0.25, 0), 0.08, 0.072, suit)
		m.tube(Vector3(0, -0.2, 0), Vector3(0, -0.27, 0), 0.09, 0.09, metal)
		m.ellipsoid(Vector3(0, -0.32, 0.01), Vector3(0.075, 0.08, 0.085), dark, 8, 5)
		forearms.append(_joint(arm, Vector3(0, -0.29, 0), m))

		m = MB.new()
		m.tube(Vector3.ZERO, Vector3(0, -0.42, 0), 0.13, 0.095, suit)
		m.box(Vector3(x * 0.1, -0.2, 0), Vector3(0.06, 0.18, 0.12), dark)
		var thigh := _joint(hips, Vector3(x * 0.125, -0.04, 0), m)
		thighs.append(thigh)
		m = MB.new()
		m.ellipsoid(Vector3(0, 0, 0.05), Vector3(0.095, 0.095, 0.08), trim, 8, 5)
		m.tube(Vector3.ZERO, Vector3(0, -0.34, 0), 0.095, 0.085, suit)
		m.tube(Vector3(0, -0.3, 0), Vector3(0, -0.45, 0), 0.11, 0.115, metal)
		m.box(Vector3(0, -0.43, 0.05), Vector3(0.21, 0.13, 0.33), dark)
		m.box(Vector3(0, -0.485, 0.06), Vector3(0.23, 0.035, 0.35), trim.darkened(0.3))
		shins.append(_joint(thigh, Vector3(0, -0.42, 0), m))

	m = MB.new()
	m.box(Vector3(0, 0, 0.12), Vector3(0.1, 0.13, 0.46), dark)
	m.box(Vector3(0, 0.085, 0.08), Vector3(0.06, 0.04, 0.24), metal)
	m.tube(Vector3(0, 0.01, 0.34), Vector3(0, 0.01, 0.62), 0.035, 0.035, metal, 8)
	m.box(Vector3(0, -0.11, 0.1), Vector3(0.07, 0.14, 0.09), metal.darkened(0.3))
	m.box(Vector3(0.055, 0.02, 0.16), Vector3(0.015, 0.04, 0.2), Color(0.3, 1.0, 0.8, 0.98))
	gun = _joint(torso, Vector3(0.12, 0.2, 0.34), m)
	muzzle = _joint(gun, Vector3(0, 0.01, 0.68))

func shoot() -> void:
	recoil = 1.0

func hit() -> void:
	hurt = 1.0

func die() -> void:
	death = 0.0

func revive() -> void:
	death = -1.0
	hurt = 0.0
	rotation = Vector3.ZERO
	position.y = 0.0

func animate(delta: float, speed: float, armed := true) -> void:
	if hips == null:
		return
	idle_t += delta
	recoil = maxf(0.0, recoil - delta * 8.0)
	hurt = maxf(0.0, hurt - delta * 4.0)
	if death >= 0.0:
		death = minf(1.0, death + delta * 1.4)
		var k := death * death
		rotation.x = -k * PI * 0.5
		position.y = k * 0.3
		for i in 2:
			arms[i].rotation = arms[i].rotation.lerp(Vector3(-0.4, 0, (-1.0 if i == 0 else 1.0) * 1.4), delta * 8.0)
			thighs[i].rotation.x = lerpf(thighs[i].rotation.x, -0.3 * i, delta * 6.0)
			shins[i].rotation.x = lerpf(shins[i].rotation.x, 0.5 * i, delta * 6.0)
		return
	var run := clampf(speed / 6.0, 0.0, 1.0)
	phase += delta * (4.0 + speed * 1.35)
	var moving := clampf(speed / 1.0, 0.0, 1.0)
	var breathe := sin(idle_t * 2.0) * 0.012
	hips.position.y = 0.92 + breathe + absf(cos(phase)) * 0.07 * moving - 0.02 * run
	torso.rotation.x = 0.06 + run * 0.16 - hurt * 0.35 - recoil * 0.05
	torso.rotation.y = sin(phase) * 0.12 * moving * (0.3 if armed else 1.0)
	head.rotation.x = -torso.rotation.x * 0.5
	head.rotation.y = sin(idle_t * 0.7) * 0.25 * (1.0 - moving)
	for i in 2:
		var p := phase + (0.0 if i == 0 else PI)
		thighs[i].rotation.x = -sin(p) * (0.45 + run * 0.45) * moving
		shins[i].rotation.x = maxf(0.0, cos(p)) * (0.6 + run * 0.8) * moving + 0.04
		if armed:
			# two handed weapon pose
			var x := -1.0 if i == 0 else 1.0
			arms[i].rotation = Vector3(-0.55 - recoil * 0.12, 0, x * 0.08 - (0.0 if i == 1 else -0.5))
			forearms[i].rotation = Vector3(-1.1, x * -0.2, 0)
		else:
			arms[i].rotation = Vector3(sin(p) * 0.7 * moving, 0, (-1.0 if i == 0 else 1.0) * 0.12)
			forearms[i].rotation = Vector3(-0.3 - run * 0.6, 0, 0)
	gun.visible = armed
	gun.position.z = 0.34 - recoil * 0.09
