extends RefCounted
## Merges primitive shapes into one vertex coloured ArrayMesh (one draw call per model).

var _v := PackedVector3Array()
var _n := PackedVector3Array()
var _c := PackedColorArray()
var _uv2 := PackedVector2Array()
var limb := 0.0
var pivot := 0.0

static var _material: ShaderMaterial
static var _material_instanced: ShaderMaterial
static var _material_scenery: ShaderMaterial

static func material(instanced := false, scenery := false) -> ShaderMaterial:
	if _material == null:
		var shader: Shader = load("res://scripts/render/model.gdshader")
		_material = ShaderMaterial.new()
		_material.shader = shader
		_material_instanced = ShaderMaterial.new()
		_material_instanced.shader = shader
		_material_instanced.set_shader_parameter("instanced", true)
		_material_instanced.set_shader_parameter("lift", 0.22)
		_material.set_shader_parameter("lift", 0.22)
		_material_scenery = ShaderMaterial.new()
		_material_scenery.shader = shader
		_material_scenery.set_shader_parameter("rim_strength", 0.2)
	if scenery:
		return _material_scenery
	return _material_instanced if instanced else _material

func set_limb(id: float, pivot_y := 0.0) -> void:
	limb = id
	pivot = pivot_y

func _tri(a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3, col: Color) -> void:
	if col.a >= 0.999:
		col.a = 0.0
	# Godot front faces are clockwise: fix the order from the outward normal.
	if (b - a).cross(c - a).dot(na + nb + nc) > 0.0:
		var t := b
		b = c
		c = t
		var tn := nb
		nb = nc
		nc = tn
	for pair in [[a, na], [b, nb], [c, nc]]:
		_v.append(pair[0])
		_n.append(pair[1])
		_c.append(col)
		_uv2.append(Vector2(limb, pivot))

func box(center: Vector3, size: Vector3, col: Color, rot := Vector3.ZERO) -> void:
	var basis := Basis.from_euler(rot)
	var h := size * 0.5
	for axis in 3:
		for s in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[axis] = s
			var u := Vector3.ZERO
			u[(axis + 1) % 3] = 1.0
			var w := Vector3.ZERO
			w[(axis + 2) % 3] = 1.0
			var corners := []
			for k in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
				corners.append(center + basis * ((n + u * k[0] + w * k[1]) * h))
			var wn: Vector3 = basis * n
			_tri(corners[0], corners[1], corners[2], wn, wn, wn, col)
			_tri(corners[0], corners[2], corners[3], wn, wn, wn, col)

func ellipsoid(center: Vector3, radius: Vector3, col: Color, segs := 10, rings := 6, rot := Vector3.ZERO) -> void:
	var basis := Basis.from_euler(rot)
	var point := func(i: int, j: int) -> Array:
		var th := PI * float(j) / rings
		var ph := TAU * float(i) / segs
		var u := Vector3(sin(th) * cos(ph), cos(th), sin(th) * sin(ph))
		return [center + basis * (u * radius), (basis * (u / radius)).normalized()]
	for j in rings:
		for i in segs:
			var a: Array = point.call(i, j)
			var b: Array = point.call(i + 1, j)
			var c: Array = point.call(i + 1, j + 1)
			var d: Array = point.call(i, j + 1)
			if j > 0:
				_tri(a[0], b[0], c[0], a[1], b[1], c[1], col)
			if j < rings - 1:
				_tri(a[0], c[0], d[0], a[1], c[1], d[1], col)

## Tapered tube from a to b. r2 = 0 makes a cone.
func tube(a: Vector3, b: Vector3, r1: float, r2: float, col: Color, segs := 8, caps := true) -> void:
	var dir := (b - a).normalized()
	var side := dir.cross(Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT).normalized()
	var fwd := dir.cross(side)
	for i in segs:
		var a0 := TAU * float(i) / segs
		var a1 := TAU * float(i + 1) / segs
		var n0 := side * cos(a0) + fwd * sin(a0)
		var n1 := side * cos(a1) + fwd * sin(a1)
		_tri(a + n0 * r1, a + n1 * r1, b + n1 * r2, n0, n1, n1, col)
		if r2 > 0.001:
			_tri(a + n0 * r1, b + n1 * r2, b + n0 * r2, n0, n1, n0, col)
		if caps:
			_tri(a, a + n0 * r1, a + n1 * r1, -dir, -dir, -dir, col)
			if r2 > 0.001:
				_tri(b, b + n0 * r2, b + n1 * r2, dir, dir, dir, col)

## Appends another builder's geometry with a transform (used to bake scenery chunks).
func append(other: RefCounted, xform: Transform3D) -> void:
	var nb := xform.basis.orthonormalized()
	for i in other._v.size():
		_v.append(xform * other._v[i])
		_n.append(nb * other._n[i])
	_c.append_array(other._c)
	_uv2.append_array(other._uv2)

func is_empty() -> bool:
	return _v.is_empty()

func vertex_count() -> int:
	return _v.size()

func commit(instanced := false, scenery := false) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _v
	arrays[Mesh.ARRAY_NORMAL] = _n
	arrays[Mesh.ARRAY_COLOR] = _c
	arrays[Mesh.ARRAY_TEX_UV2] = _uv2
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, material(instanced, scenery))
	return mesh
