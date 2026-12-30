extends RefCounted
## Decides what spawns and when. External sources (e.g. a future chat integration)
## can push into `requests` without touching the rest of the game.

var game
var timer := 0.0
var elite_timer := 55.0
var swarm_timer := 45.0
var boss_spawned := false
## {id: String, elite: bool, name: String}
var requests: Array[Dictionary] = []

func reset(game_ref) -> void:
	game = game_ref
	timer = 1.0
	elite_timer = 60.0
	swarm_timer = 75.0
	boss_spawned = false
	requests.clear()

func request_spawn(enemy_id: String, display_name := "", elite := false) -> void:
	requests.append({"id": enemy_id, "name": display_name, "elite": elite})

func hp_multiplier() -> float:
	var minutes: float = game.time / 60.0
	return game.planet.difficulty * (1.0 + minutes * 0.28 + minutes * minutes * 0.045)

func damage_multiplier() -> float:
	return lerpf(1.0, game.planet.difficulty, 0.7) * (1.0 + game.time / 60.0 * 0.08)

func max_alive() -> int:
	var cap: int = [90, 150, 220][game.quality]
	return mini(cap, int(14 + game.time * 0.5 * game.planet.difficulty))

func _spawn_point() -> Vector3:
	var p: Vector3 = game.player.position
	for attempt in 12:
		var a := randf() * TAU
		var c: Vector3 = p + Vector3(cos(a), 0, sin(a)) * randf_range(14.0, 18.0)
		if Vector2(c.x, c.z).length() < 44.0:
			return c
	return -p.normalized() * 30.0

func _spawn(id: String, pos: Vector3, elite := false):
	return game.enemies.spawn(game.species[id], pos, hp_multiplier(), damage_multiplier(), elite)

func _pick() -> String:
	var planet: PlanetData = game.planet
	var total := 0.0
	for i in planet.roster.size():
		if game.time >= planet.unlock_times[i]:
			total += planet.weights[i]
	var roll := randf() * total
	for i in planet.roster.size():
		if game.time >= planet.unlock_times[i]:
			roll -= planet.weights[i]
			if roll <= 0.0:
				return planet.roster[i]
	return planet.roster[0]

func tick(delta: float) -> void:
	var planet: PlanetData = game.planet
	while not requests.is_empty():
		var r: Dictionary = requests.pop_front()
		var e = _spawn(r.id, _spawn_point(), r.elite)
		if e:
			e.display_name = r.name
	timer -= delta
	if timer <= 0.0:
		timer = maxf(0.35, 1.3 - game.time / 260.0) / lerpf(1.0, planet.difficulty, 0.5)
		if game.enemies.count() < max_alive():
			var group := 1 + int(game.time / 45.0)
			if boss_spawned:
				group = maxi(1, group / 3)
			var origin := _spawn_point()
			var id := _pick()
			for i in randi_range(1, group):
				if i % 3 == 2:
					id = _pick()
				_spawn(id, origin + Vector3(randf_range(-2.5, 2.5), 0, randf_range(-2.5, 2.5)))
	elite_timer -= delta
	if elite_timer <= 0.0:
		elite_timer = 65.0
		var id := _pick()
		_spawn(id, _spawn_point(), true)
		game.announce("ELITE %s APPROACHING" % game.species[id].display_name.to_upper(), Color(1.0, 0.75, 0.2))
	swarm_timer -= delta
	if swarm_timer <= 0.0 and not boss_spawned:
		swarm_timer = 80.0
		var n := mini(36, int(14 + game.time / 12.0))
		var p: Vector3 = game.player.position
		for i in n:
			var a := TAU * i / n
			_spawn(planet.roster[0], p + Vector3(cos(a), 0, sin(a)) * 14.0)
		game.announce("SWARM INCOMING", Color(1.0, 0.45, 0.3))
	if not boss_spawned and game.time >= planet.boss_time:
		boss_spawned = true
		var data: EnemyData = game.species[planet.boss]
		var e = game.enemies.spawn(data, _spawn_point(), 1.0, 1.0)
		if e:
			game.announce(data.display_name + " HAS AWOKEN", Color(1.0, 0.25, 0.25))
			Audio.play("boss")
			game.fx.add_shake(0.5)
		else:
			boss_spawned = false
