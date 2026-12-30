extends RefCounted
## Procedural alien creatures. All face +Z and stand on y = 0.

const MB := preload("res://scripts/models/mesh_builder.gd")

static func build(model: String, body: Color, accent: Color) -> ArrayMesh:
	var m = MB.new()
	var dark := body.darkened(0.45)
	var eye := Color(accent.r, accent.g, accent.b, 0.98)
	match model:
		"crawler":
			m.ellipsoid(Vector3(0, 0.38, -0.05), Vector3(0.3, 0.22, 0.4), body)
			m.ellipsoid(Vector3(0, 0.42, 0.36), Vector3(0.2, 0.17, 0.2), body.lightened(0.15))
			_eyes(m, Vector3(0, 0.48, 0.52), 0.1, 0.06, eye)
			_legs(m, 3, 0.26, 0.38, 0.46, 0.055, dark)
			for x in [-0.09, 0.09]:
				m.tube(Vector3(x, 0.36, 0.5), Vector3(x * 0.4, 0.3, 0.72), 0.04, 0.0, eye, 5)
			for i in 3:
				m.tube(Vector3(0, 0.55, -0.3 + i * 0.2), Vector3(0, 0.8, -0.4 + i * 0.2), 0.06, 0.0, accent, 5)
		"brute":
			m.ellipsoid(Vector3(0, 1.05, -0.05), Vector3(0.62, 0.62, 0.5), body, 12, 8)
			m.ellipsoid(Vector3(0, 1.5, 0.35), Vector3(0.28, 0.25, 0.28), dark)
			_eyes(m, Vector3(0, 1.55, 0.6), 0.12, 0.07, eye)
			for x in [-1.0, 1.0]:
				m.set_limb(1.0 if x < 0 else 2.0, 0.75)
				m.tube(Vector3(x * 0.32, 0.75, 0), Vector3(x * 0.36, 0.0, 0.08), 0.22, 0.17, dark)
				m.set_limb(2.0 if x < 0 else 1.0, 1.35)
				m.tube(Vector3(x * 0.6, 1.3, 0), Vector3(x * 0.85, 0.7, 0.2), 0.2, 0.17, body)
				m.ellipsoid(Vector3(x * 0.88, 0.52, 0.28), Vector3(0.24, 0.24, 0.24), dark)
				m.set_limb(0)
				m.tube(Vector3(x * 0.4, 1.45, -0.15), Vector3(x * 0.7, 2.0, -0.35), 0.13, 0.0, accent, 6)
		"spitter":
			_legs(m, 2, 0.3, 0.5, 0.55, 0.075, dark)
			m.ellipsoid(Vector3(0, 0.6, -0.15), Vector3(0.36, 0.3, 0.42), body)
			m.tube(Vector3(0, 0.65, 0.1), Vector3(0, 1.3, 0.35), 0.18, 0.13, body)
			m.ellipsoid(Vector3(0, 1.42, 0.42), Vector3(0.22, 0.2, 0.25), dark)
			m.tube(Vector3(0, 1.38, 0.55), Vector3(0, 1.34, 0.85), 0.1, 0.14, eye, 8)
			_eyes(m, Vector3(0, 1.54, 0.6), 0.12, 0.05, eye)
			m.set_limb(5)
			m.ellipsoid(Vector3(0, 0.9, -0.35), Vector3(0.24, 0.24, 0.24), eye)
		"bomber":
			_legs(m, 2, 0.22, 0.3, 0.42, 0.06, dark)
			m.ellipsoid(Vector3(0, 0.7, 0), Vector3(0.45, 0.45, 0.45), body, 12, 8)
			for i in 9:
				var a := i * 2.4
				var y := 0.75 + 0.3 * sin(i * 1.7)
				m.ellipsoid(Vector3(cos(a) * 0.4, y, sin(a) * 0.4), Vector3(0.13, 0.13, 0.13), eye, 6, 4)
			m.tube(Vector3(0, 1.1, 0), Vector3(0.1, 1.42, 0), 0.07, 0.03, dark)
			m.ellipsoid(Vector3(0.1, 1.46, 0), Vector3(0.09, 0.09, 0.09), Color(1, 0.9, 0.3, 0.98), 6, 4)
		"drifter":
			m.ellipsoid(Vector3(0, 1.35, 0), Vector3(0.28, 0.22, 0.4), body)
			m.ellipsoid(Vector3(0, 1.42, 0.38), Vector3(0.16, 0.14, 0.16), dark)
			_eyes(m, Vector3(0, 1.46, 0.52), 0.07, 0.055, eye)
			m.set_limb(3)
			for x in [-1.0, 1.0]:
				m.box(Vector3(x * 0.55, 1.42, -0.02), Vector3(0.7, 0.05, 0.42), accent.darkened(0.2))
				m.box(Vector3(x * 1.02, 1.42, -0.1), Vector3(0.32, 0.04, 0.24), accent)
			m.set_limb(0)
			m.tube(Vector3(0, 1.3, -0.3), Vector3(0, 0.85, -0.75), 0.1, 0.0, dark)
		"carapace":
			_legs(m, 3, 0.42, 0.45, 0.68, 0.085, dark)
			m.ellipsoid(Vector3(0, 0.55, 0), Vector3(0.52, 0.3, 0.66), dark)
			for i in 3:
				m.ellipsoid(Vector3(0, 0.75 - i * 0.03, -0.36 + i * 0.34), Vector3(0.6 - i * 0.06, 0.34, 0.24), body if i % 2 == 0 else body.lightened(0.2), 12, 6)
			m.ellipsoid(Vector3(0, 0.55, 0.72), Vector3(0.28, 0.22, 0.22), body)
			_eyes(m, Vector3(0, 0.62, 0.92), 0.13, 0.055, eye)
			m.tube(Vector3(0, 0.7, 0.82), Vector3(0, 1.15, 1.15), 0.09, 0.0, accent, 6)
		"stalker":
			_legs(m, 2, 0.24, 0.8, 0.6, 0.06, dark)
			m.tube(Vector3(0, 0.75, -0.3), Vector3(0, 1.2, 0.2), 0.14, 0.24, body)
			m.ellipsoid(Vector3(0, 1.38, 0.38), Vector3(0.17, 0.2, 0.34), body.lightened(0.1))
			_eyes(m, Vector3(0, 1.42, 0.68), 0.08, 0.05, eye)
			for x in [-1.0, 1.0]:
				m.tube(Vector3(x * 0.25, 1.15, 0.15), Vector3(x * 0.55, 1.35, 0.35), 0.07, 0.05, dark)
				m.tube(Vector3(x * 0.55, 1.35, 0.35), Vector3(x * 0.42, 0.6, 0.95), 0.06, 0.0, eye)
			m.set_limb(4, 0.7)
			m.tube(Vector3(0, 0.75, -0.3), Vector3(0, 1.4, -1.0), 0.1, 0.0, dark)
		"thornmother":
			_legs(m, 4, 0.8, 0.9, 1.5, 0.2, dark)
			m.ellipsoid(Vector3(0, 1.35, -0.3), Vector3(1.1, 0.85, 1.3), body, 16, 10)
			m.ellipsoid(Vector3(0, 1.6, 1.0), Vector3(0.6, 0.55, 0.55), dark, 12, 8)
			_eyes(m, Vector3(0, 1.8, 1.5), 0.25, 0.14, eye)
			_eyes(m, Vector3(0, 1.55, 1.55), 0.42, 0.08, eye)
			for i in 14:
				var a := i * 2.39996
				var r := 0.25 + 0.06 * i
				var p := Vector3(cos(a) * r, 2.05 - r * r * 0.3, -0.3 + sin(a) * r)
				m.tube(p, p + Vector3(cos(a) * 0.35, 0.8, sin(a) * 0.35), 0.14, 0.0, accent, 6)
			for x in [-0.3, 0.3]:
				m.tube(Vector3(x, 1.35, 1.4), Vector3(x * 0.3, 1.0, 2.0), 0.13, 0.0, Color(0.95, 0.95, 0.75), 6)
		"colossus":
			for x in [-1.0, 1.0]:
				m.set_limb(1.0 if x < 0 else 2.0, 1.4)
				m.tube(Vector3(x * 0.55, 1.4, 0), Vector3(x * 0.65, 0.0, 0.1), 0.45, 0.35, dark)
				m.set_limb(2.0 if x < 0 else 1.0, 2.7)
				m.tube(Vector3(x * 1.15, 2.6, 0), Vector3(x * 1.65, 1.5, 0.3), 0.34, 0.3, body)
				m.box(Vector3(x * 1.72, 1.05, 0.45), Vector3(0.75, 0.75, 0.75), dark, Vector3(0.4, x * 0.5, 0.2))
				m.box(Vector3(x * 1.72, 1.05, 0.85), Vector3(0.4, 0.12, 0.1), eye)
			m.set_limb(0)
			m.box(Vector3(0, 2.2, 0), Vector3(1.9, 1.5, 1.2), body, Vector3(0.12, 0, 0))
			m.box(Vector3(0, 2.15, 0.62), Vector3(0.45, 0.8, 0.12), Color(1, 0.55, 0.05, 0.98), Vector3(0.12, 0, 0.5))
			m.box(Vector3(0.45, 2.45, 0.66), Vector3(0.5, 0.1, 0.1), eye, Vector3(0, 0, 0.6))
			m.box(Vector3(-0.45, 1.95, 0.6), Vector3(0.55, 0.1, 0.1), eye, Vector3(0, 0, 0.3))
			m.box(Vector3(0, 3.2, 0.35), Vector3(0.7, 0.6, 0.65), dark)
			_eyes(m, Vector3(0, 3.25, 0.7), 0.17, 0.1, Color(1, 0.9, 0.2, 0.98))
			for x in [-0.75, 0.75]:
				m.tube(Vector3(x, 2.9, -0.3), Vector3(x * 1.5, 4.0, -0.6), 0.34, 0.08, dark, 7)
				m.ellipsoid(Vector3(x * 1.5, 4.0, -0.6), Vector3(0.16, 0.16, 0.16), eye, 6, 4)
		"hivemind":
			m.set_limb(5)
			m.ellipsoid(Vector3(0, 2.6, 0), Vector3(1.35, 1.1, 1.25), body, 18, 12)
			for i in 11:
				var a := i * 2.39996
				var y := 2.6 + 0.85 * sin(i * 1.3)
				var k := cos(asin(clampf((y - 2.6) / 1.1, -0.95, 0.95)))
				m.ellipsoid(Vector3(cos(a) * 1.25 * k, y, sin(a) * 1.18 * k), Vector3(0.32, 0.22, 0.32), accent.darkened(0.3), 8, 5)
			m.set_limb(0)
			m.ellipsoid(Vector3(0, 2.65, 1.18), Vector3(0.55, 0.55, 0.25), Color(0.95, 0.95, 1.0, 0.4), 14, 8)
			m.ellipsoid(Vector3(0, 2.65, 1.41), Vector3(0.24, 0.3, 0.08), eye, 10, 6)
			m.set_limb(4, 0.0)
			for i in 8:
				var a := TAU * i / 8.0
				var base := Vector3(cos(a) * 0.8, 1.8, sin(a) * 0.8)
				var mid := Vector3(cos(a) * 1.7, 0.9, sin(a) * 1.7)
				m.tube(base, mid, 0.26, 0.17, dark, 7)
				m.tube(mid, Vector3(cos(a) * 2.2, 0.05, sin(a) * 2.2), 0.17, 0.0, accent, 7)
		_:
			m.ellipsoid(Vector3(0, 0.5, 0), Vector3(0.4, 0.4, 0.4), body)
	return m.commit(true)

static func _eyes(m, at: Vector3, gap: float, r: float, col: Color) -> void:
	for x in [-gap, gap]:
		m.ellipsoid(at + Vector3(x, 0, 0), Vector3(r, r, r), col, 6, 4)

static func _legs(m, pairs: int, hip_x: float, hip_y: float, reach: float, r: float, col: Color) -> void:
	for i in pairs:
		var z := (float(i) - (pairs - 1) * 0.5) * reach * 0.75
		for x in [-1.0, 1.0]:
			m.set_limb(1.0 + float((i + (1 if x > 0 else 0)) % 2), hip_y)
			var hip := Vector3(x * hip_x * 0.7, hip_y, z * 0.7)
			var knee := Vector3(x * (hip_x + reach * 0.55), hip_y + reach * 0.25, z)
			m.tube(hip, knee, r * 1.3, r, col, 5)
			m.tube(knee, Vector3(x * (hip_x + reach * 0.85), 0.0, z * 1.2), r, r * 0.35, col, 5)
	m.set_limb(0)
