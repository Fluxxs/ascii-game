extends Node3D
## Builds a planet: terrain, lighting, scenery (baked per chunk), reactive grass and hazards.

const MB := preload("res://scripts/models/mesh_builder.gd")
const ARENA_RADIUS := 46.0
const CHUNK := 16.0

var planet: PlanetData
## Solid scenery as (x, z, radius).
var obstacles: Array[Vector3] = []
var _obstacle_grid := {}
## Hazards: {pos, radius, type, timer, state, node}
var hazards: Array[Dictionary] = []
var sun: DirectionalLight3D
var environment: Environment
var _grass_mat: ShaderMaterial
var rng := RandomNumberGenerator.new()

func generate(data: PlanetData, quality: int, seed_value: int) -> void:
	planet = data
	rng.seed = seed_value
	for c in get_children():
		c.queue_free()
	obstacles.clear()
	_obstacle_grid.clear()
	hazards.clear()
	_build_lighting(quality)
	_build_ground()
	_build_hazards()
	_build_props()
	_build_grass(quality)

func _build_lighting(quality: int) -> void:
	var env := WorldEnvironment.new()
	environment = Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = planet.fog_color
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = planet.ambient_color
	environment.ambient_light_energy = planet.ambient_energy
	environment.fog_enabled = true
	environment.fog_mode = Environment.FOG_MODE_DEPTH
	environment.fog_light_color = planet.fog_color.lightened(0.12)
	environment.fog_depth_begin = 15.0
	environment.fog_depth_end = 46.0 - planet.fog_density * 400.0
	environment.fog_density = 0.9
	env.environment = environment
	add_child(env)
	sun = DirectionalLight3D.new()
	sun.light_color = planet.sun_color
	sun.light_energy = planet.sun_energy
	sun.rotation = Vector3(deg_to_rad(-48), deg_to_rad(38), 0)
	sun.shadow_enabled = quality > 0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 34.0
	add_child(sun)

func _build_ground() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(180, 180)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://scripts/render/ground.gdshader")
	mat.set_shader_parameter("color_a", planet.ground_a.darkened(0.35))
	mat.set_shader_parameter("color_b", planet.ground_b.darkened(0.4))
	mat.set_shader_parameter("vein_color", planet.vein_color)
	mat.set_shader_parameter("vein_strength", planet.vein_strength)
	mat.set_shader_parameter("arena_radius", ARENA_RADIUS)
	plane.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = plane
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

func _random_point(min_r: float, max_r: float) -> Vector3:
	var a := rng.randf() * TAU
	var r := sqrt(rng.randf_range(min_r * min_r, max_r * max_r))
	return Vector3(cos(a) * r, 0, sin(a) * r)

func _near_hazard(p: Vector3, margin: float) -> bool:
	for h in hazards:
		if p.distance_to(h.pos) < h.radius + margin:
			return true
	return false

func _build_hazards() -> void:
	for i in planet.hazard_count:
		var p := Vector3.ZERO
		for attempt in 20:
			p = _random_point(7.0, ARENA_RADIUS - 4.0)
			if not _near_hazard(p, 4.0):
				break
		var type := planet.hazard
		if type == "lava" and i % 3 == 2:
			type = "geyser"
		if type == "void" and i % 3 == 2:
			type = "spikes"
		var radius := 1.3
		match type:
			"lava": radius = rng.randf_range(1.6, 3.2)
			"void": radius = rng.randf_range(1.4, 2.4)
			"spores": radius = 1.8
			"geyser": radius = 1.6
			"spikes": radius = 1.5
		var node := Node3D.new()
		node.position = p
		add_child(node)
		var h := {"pos": p, "radius": radius, "type": type, "timer": rng.randf_range(1.0, 6.0), "state": 0, "node": node, "fx": null}
		match type:
			"lava":
				_add_pool(node, radius, Color(1.0, 0.72, 0.1), Color(0.75, 0.13, 0.02))
			"void":
				_add_pool(node, radius, Color(0.2, 1.0, 0.8), Color(0.16, 0.03, 0.35))
			"spores":
				var m = MB.new()
				m.ellipsoid(Vector3(0, 0.25, 0), Vector3(0.45, 0.35, 0.45), Color(0.55, 0.2, 0.6))
				for k in 6:
					var a := TAU * k / 6.0
					m.ellipsoid(Vector3(cos(a) * 0.35, 0.45, sin(a) * 0.35), Vector3(0.12, 0.12, 0.12), Color(0.9, 1.0, 0.3, 0.7), 6, 4)
				_add_mesh(node, m)
			"geyser":
				var m = MB.new()
				m.tube(Vector3.ZERO, Vector3(0, 0.45, 0), 1.0, 0.4, Color(0.25, 0.1, 0.07), 10, false)
				m.ellipsoid(Vector3(0, 0.25, 0), Vector3(0.38, 0.12, 0.38), Color(1.0, 0.45, 0.05, 0.98), 8, 4)
				_add_mesh(node, m)
			"spikes":
				var m = MB.new()
				for k in 9:
					var a := k * 2.4
					var r := 0.15 + k * 0.13
					m.tube(Vector3(cos(a) * r, 0, sin(a) * r), Vector3(cos(a) * r * 1.2, 1.5 - k * 0.07, sin(a) * r * 1.2), 0.17, 0.0, Color(0.85, 0.3, 0.65, 0.3), 6, false)
				var mi := _add_mesh(node, m)
				mi.scale.y = 0.08
				h.fx = mi
		hazards.append(h)

func _add_mesh(parent: Node3D, builder) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = builder.commit()
	parent.add_child(mi)
	return mi

func _add_pool(parent: Node3D, radius: float, hot: Color, cold: Color) -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(radius * 2, radius * 2)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://scripts/render/pool.gdshader")
	mat.set_shader_parameter("hot", hot)
	mat.set_shader_parameter("cold", cold)
	plane.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = plane
	mi.position.y = 0.03
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)

func _prop_template(kind: String, variant: int):
	var m = MB.new()
	var r := RandomNumberGenerator.new()
	r.seed = hash(kind) + variant * 977
	match kind:
		"tree":
			var h := r.randf_range(2.2, 3.4)
			var trunk := Color(0.36, 0.22, 0.14)
			m.tube(Vector3.ZERO, Vector3(0.25, h * 0.6, 0), 0.32, 0.2, trunk)
			m.tube(Vector3(0.25, h * 0.6, 0), Vector3(-0.1, h, 0.15), 0.2, 0.1, trunk)
			var leaf := Color(0.1, 0.55, 0.32) if variant % 2 == 0 else Color(0.25, 0.62, 0.12)
			m.ellipsoid(Vector3(-0.1, h + 0.25, 0.15), Vector3(1.1, 0.55, 1.1), leaf, 10, 6)
			m.ellipsoid(Vector3(0.7, h * 0.78, -0.1), Vector3(0.65, 0.35, 0.65), leaf.darkened(0.2), 8, 5)
			for k in 5:
				var a := k * 1.3
				m.ellipsoid(Vector3(cos(a) * 0.8, h + 0.05, sin(a) * 0.8), Vector3(0.11, 0.16, 0.11), Color(1.0, 0.8, 0.3, 0.8), 6, 4)
		"bulb":
			var stem := Color(0.2, 0.45, 0.2)
			m.tube(Vector3.ZERO, Vector3(0.1, 1.1, 0), 0.09, 0.05, stem, 6)
			m.ellipsoid(Vector3(0.1, 1.25, 0), Vector3(0.24, 0.3, 0.24), Color(1.0, 0.35, 0.65, 0.5))
			for k in 4:
				var a := TAU * k / 4.0
				m.tube(Vector3(0, 0.2, 0), Vector3(cos(a) * 0.7, 0.45, sin(a) * 0.7), 0.14, 0.0, stem.lightened(0.2), 5)
		"rock", "redrock", "darkrock":
			var col := Color(0.42, 0.45, 0.42)
			if kind == "redrock":
				col = Color(0.5, 0.22, 0.12)
			elif kind == "darkrock":
				col = Color(0.24, 0.2, 0.34)
			for k in 4:
				var off := Vector3(r.randf_range(-0.6, 0.6), 0.0, r.randf_range(-0.6, 0.6)) if k > 0 else Vector3.ZERO
				var s := r.randf_range(0.35, 0.7) if k > 0 else 0.9
				m.ellipsoid(off + Vector3(0, s * 0.4, 0), Vector3(s, s * r.randf_range(0.6, 1.0), s * 0.85), col.darkened(r.randf() * 0.25), 6, 4, Vector3(r.randf() * 0.5, r.randf() * TAU, r.randf() * 0.5))
		"volcano":
			var col := Color(0.24, 0.09, 0.07)
			m.tube(Vector3.ZERO, Vector3(0, 2.6, 0), 2.2, 0.65, col, 11, false)
			m.ellipsoid(Vector3(0, 2.4, 0), Vector3(0.62, 0.25, 0.62), Color(1.0, 0.5, 0.05, 0.98))
			for k in 4:
				var a := k * 1.7
				m.tube(Vector3(cos(a) * 0.68, 2.55, sin(a) * 0.68), Vector3(cos(a) * 1.75, 0.7, sin(a) * 1.75), 0.13, 0.05, Color(1.0, 0.3, 0.02, 0.98), 5)
		"spire":
			var col := Color(0.55, 0.2, 0.1)
			for k in 3:
				var off := Vector3(cos(k * 2.1), 0, sin(k * 2.1)) * 0.5 * signf(k)
				m.tube(off, off + Vector3(r.randf_range(-0.3, 0.3), r.randf_range(1.4, 3.2) / (1.0 + k * 0.4), r.randf_range(-0.3, 0.3)), 0.45, 0.04, col.darkened(k * 0.1), 6)
		"tentacle":
			var col := Color(0.42, 0.12, 0.5)
			var p := Vector3.ZERO
			var rad := 0.36
			var a := r.randf() * TAU
			for k in 6:
				var next := p + Vector3(cos(a + k * 0.6) * 0.38, 0.55, sin(a + k * 0.6) * 0.38)
				m.tube(p, next, rad, rad * 0.78, col.lightened(k * 0.05), 7)
				m.ellipsoid(next, Vector3.ONE * rad * 0.55, Color(0.15, 1.0, 0.85, 0.8), 6, 4)
				p = next
				rad *= 0.78
		"shroom":
			var h := r.randf_range(1.2, 2.6)
			m.tube(Vector3.ZERO, Vector3(0, h, 0), 0.26, 0.14, Color(0.7, 0.65, 0.85))
			m.ellipsoid(Vector3(0, h, 0), Vector3(1.0, 0.42, 1.0), Color(0.85, 0.15, 0.6, 0.25), 12, 6)
			for k in 7:
				var a := k * 2.4
				m.ellipsoid(Vector3(cos(a) * 0.6, h + 0.32, sin(a) * 0.6), Vector3(0.14, 0.08, 0.14), Color(0.3, 1.0, 0.9, 0.98), 6, 4)
		"pod":
			m.ellipsoid(Vector3(0, 0.7, 0), Vector3(0.6, 0.85, 0.6), Color(0.3, 0.1, 0.35))
			for k in 6:
				var a := TAU * k / 6.0
				m.tube(Vector3(cos(a) * 0.35, 1.25, sin(a) * 0.35), Vector3(cos(a) * 0.8, 1.9, sin(a) * 0.8), 0.12, 0.0, Color(0.6, 0.2, 0.6), 5)
			m.ellipsoid(Vector3(0, 1.45, 0), Vector3(0.3, 0.2, 0.3), Color(0.5, 1.0, 0.4, 0.98))
		"pebble":
			m.ellipsoid(Vector3(0, 0.05, 0), Vector3(0.22, 0.14, 0.18), planet.ground_b.lightened(0.18), 6, 3)
			m.ellipsoid(Vector3(0.3, 0.03, 0.15), Vector3(0.11, 0.08, 0.11), planet.ground_b.lightened(0.1), 5, 3)
	return m

func _build_props() -> void:
	# [kind, count, collision radius]
	var table := []
	match planet.prop_style:
		"forest": table = [["tree", 90, 0.45], ["rock", 55, 0.8], ["bulb", 110, 0.0], ["pebble", 220, 0.0]]
		"volcanic": table = [["volcano", 12, 2.0], ["spire", 70, 0.7], ["redrock", 90, 0.8], ["pebble", 320, 0.0]]
		_: table = [["tentacle", 55, 0.45], ["shroom", 65, 0.35], ["pod", 40, 0.6], ["darkrock", 40, 0.8], ["pebble", 200, 0.0]]
	var chunks := {}
	var templates := {}
	for entry in table:
		var kind: String = entry[0]
		for i in int(entry[1]):
			var p := _random_point(5.0, ARENA_RADIUS)
			var s := rng.randf_range(0.75, 1.2)
			var radius := float(entry[2]) * s
			if _near_hazard(p, radius + 0.6):
				continue
			if radius > 0.0:
				var blocked := false
				for o in obstacles:
					if Vector2(p.x - o.x, p.z - o.y).length() < radius + o.z + 1.4:
						blocked = true
						break
				if blocked:
					continue
				_add_obstacle(Vector3(p.x, p.z, radius))
			_bake(chunks, templates, kind, p, s)
	# boundary wall
	var wall: String = {"forest": "tree", "volcanic": "spire", "organic": "tentacle"}[planet.prop_style]
	var rock: String = {"forest": "rock", "volcanic": "redrock", "organic": "darkrock"}[planet.prop_style]
	for i in 150:
		var a := TAU * i / 150.0
		var p := Vector3(cos(a), 0, sin(a)) * (ARENA_RADIUS + 1.2 + rng.randf() * 1.5)
		_bake(chunks, templates, rock if i % 2 == 0 else wall, p, rng.randf_range(1.0, 1.5))
	for key in chunks:
		var mi := MeshInstance3D.new()
		mi.mesh = chunks[key].commit(false, true)
		add_child(mi)

func _bake(chunks: Dictionary, templates: Dictionary, kind: String, p: Vector3, s: float) -> void:
	var variant := rng.randi() % 3
	var tkey := kind + str(variant)
	if not templates.has(tkey):
		templates[tkey] = _prop_template(kind, variant)
	var key := Vector2i(floori(p.x / CHUNK), floori(p.z / CHUNK))
	if not chunks.has(key):
		chunks[key] = MB.new()
	var xf := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s), p)
	chunks[key].append(templates[tkey], xf)

func _build_grass(quality: int) -> void:
	_grass_mat = ShaderMaterial.new()
	_grass_mat.shader = preload("res://scripts/render/grass.gdshader")
	# one tuft of seven tapered blades
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for b in 7:
		var a := b * 2.4
		var base := Vector3(cos(a), 0, sin(a)) * (0.05 + 0.04 * b)
		var side := Vector3(-sin(a), 0, cos(a)) * 0.055
		var h := 0.4 + 0.07 * (b % 4)
		var tip := base * 1.8 + Vector3(0, h, 0)
		for v in [[base - side, 0.0], [base + side, 0.0], [tip, 1.0]]:
			st.set_uv(Vector2(0, v[1]))
			st.set_normal(Vector3.UP)
			st.set_color(Color.WHITE)
			st.add_vertex(v[0])
	var tuft := st.commit()
	tuft.surface_set_material(0, _grass_mat)
	var total := int([1600, 3600, 6000][quality] * planet.grass_density)
	var buckets := {}
	for i in total:
		var p := _random_point(0.0, ARENA_RADIUS)
		if _near_hazard(p, 0.2):
			continue
		var key := Vector2i(floori(p.x / CHUNK), floori(p.z / CHUNK))
		if not buckets.has(key):
			buckets[key] = []
		buckets[key].append(p)
	for key in buckets:
		var list: Array = buckets[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = tuft
		mm.instance_count = list.size()
		for i in list.size():
			var s := rng.randf_range(0.7, 1.35)
			mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s), list[i]))
			mm.set_instance_color(i, planet.grass_color * rng.randf_range(0.55, 0.95))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)

## Vector4(x, y, z, radius) entries for bodies that flatten the grass.
func set_pushers(list: PackedVector4Array) -> void:
	if _grass_mat:
		list.resize(8)
		_grass_mat.set_shader_parameter("pushers", list)

func _add_obstacle(o: Vector3) -> void:
	obstacles.append(o)
	var key := Vector2i(floori(o.x / 6.0), floori(o.y / 6.0))
	if not _obstacle_grid.has(key):
		_obstacle_grid[key] = []
	_obstacle_grid[key].append(o)

## Pushes a circle out of scenery and keeps it inside the arena.
func resolve(pos: Vector3, radius: float) -> Vector3:
	var cx := floori(pos.x / 6.0)
	var cz := floori(pos.z / 6.0)
	for x in range(cx - 1, cx + 2):
		for z in range(cz - 1, cz + 2):
			var list = _obstacle_grid.get(Vector2i(x, z))
			if list == null:
				continue
			for o in list:
				var dx: float = pos.x - o.x
				var dz: float = pos.z - o.y
				var need: float = radius + o.z
				var d2 := dx * dx + dz * dz
				if d2 < need * need and d2 > 0.0001:
					var k: float = need / sqrt(d2)
					pos.x = o.x + dx * k
					pos.z = o.y + dz * k
	var limit := ARENA_RADIUS - radius
	var flat := Vector2(pos.x, pos.z)
	if flat.length() > limit:
		flat = flat.normalized() * limit
		pos.x = flat.x
		pos.z = flat.y
	return pos

## Advances hazards. `game` provides damage/slow/fx hooks.
func tick(delta: float, game) -> void:
	var player_pos: Vector3 = game.player.position
	for h in hazards:
		var d := Vector2(player_pos.x - h.pos.x, player_pos.z - h.pos.z).length()
		h.timer -= delta
		match h.type:
			"lava":
				if d < h.radius * 0.9:
					game.player.environment_damage(10.0 * planet.difficulty, delta)
			"void":
				if d < h.radius * 0.9:
					game.player.environment_damage(8.0 * planet.difficulty, delta)
					game.player.slow_time = 0.2
			"spores":
				if h.state == 0 and h.timer <= 0.0 and d < 6.0:
					h.state = 1
					h.timer = 3.0
				elif h.state == 1:
					if int((h.timer + delta) * 6.0) != int(h.timer * 6.0):
						game.fx.burst(h.pos + Vector3(randf_range(-1.2, 1.2), 0.3, randf_range(-1.2, 1.2)), Color(0.7, 1.0, 0.2), 2, 1.0, 0.12, -0.5)
					if d < h.radius:
						game.player.environment_damage(5.0, delta)
						game.player.slow_time = 0.3
					if h.timer <= 0.0:
						h.state = 0
						h.timer = 5.0
			"geyser", "spikes":
				var geyser: bool = h.type == "geyser"
				if h.state == 0 and h.timer <= 0.0:
					h.state = 1
					h.timer = 1.0
					game.fx.telegraph(h.pos, h.radius, 1.0, Color(1.0, 0.5, 0.1) if geyser else Color(1.0, 0.2, 0.7))
				elif h.state == 1 and h.timer <= 0.0:
					h.state = 2
					h.timer = 0.7
					if geyser:
						if d < 14.0:
							game.fx.explosion(h.pos + Vector3(0, 0.5, 0), h.radius, Color(1.0, 0.45, 0.05))
					else:
						h.fx.scale.y = 1.0
					if d < h.radius + 0.3:
						game.player.take_damage(16.0 * planet.difficulty)
					game.enemies.damage_area(h.pos, h.radius, 25.0, "hazard", 2.0)
				elif h.state == 2 and h.timer <= 0.0:
					h.state = 0
					h.timer = randf_range(3.0, 6.0)
					if not geyser:
						h.fx.scale.y = 0.08
