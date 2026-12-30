extends RefCounted
## Auto-firing weapons. Behaviour is driven entirely by WeaponData + level + player stats.

const MAX_WEAPONS := 4

var game
## {data: WeaponData, level: int, timer: float, evolved: bool}
var owned: Array[Dictionary] = []

func reset(game_ref) -> void:
	game = game_ref
	owned.clear()

func get_entry(id: String) -> Dictionary:
	for w in owned:
		if w.data.id == id:
			return w
	return {}

func add(id: String) -> bool:
	var w := get_entry(id)
	if not w.is_empty():
		if w.level >= w.data.max_level():
			return false
		w.level += 1
		return true
	if owned.size() >= MAX_WEAPONS:
		return false
	owned.append({"data": game.weapon_data[id], "level": 1, "timer": 0.2, "evolved": false})
	return true

func can_evolve(w: Dictionary) -> bool:
	var d: WeaponData = w.data
	return not w.evolved and w.level >= d.max_level() and game.player.passive_level(d.evolution_passive) > 0

func evolvable() -> Array[Dictionary]:
	return owned.filter(can_evolve)

func evolve(id: String) -> bool:
	var w := get_entry(id)
	if w.is_empty() or not can_evolve(w):
		return false
	w.evolved = true
	return true

## Effective numbers after level, evolution and player modifiers.
func stats(w: Dictionary) -> Dictionary:
	var d: WeaponData = w.data
	var bonus := {"damage": 0.0, "rate": 0.0, "count": 0, "pierce": 0, "splash": 0.0, "spread": 0.0, "range": 0.0, "slow": 0.0}
	var sources: Array = d.level_bonuses.slice(0, w.level - 1)
	if w.evolved:
		sources.append(d.evolved_bonus)
	for b in sources:
		for key in b:
			bonus[key] += b[key]
	var p = game.player
	var count: int = d.count + int(bonus.count)
	# the Projectile passive counts double on spray weapons
	count += p.extra_projectiles * (2 if d.id == "shotgun" else 1)
	return {
		"damage": d.damage * (1.0 + bonus.damage) * p.damage_mult,
		"cooldown": d.cooldown / ((1.0 + bonus.rate) * p.attack_speed),
		"count": count,
		"pierce": d.pierce + int(bonus.pierce),
		"splash": d.splash + bonus.splash,
		"spread": d.spread_degrees + bonus.spread,
		"range": d.max_range + bonus.range,
		"slow": d.slow + bonus.slow,
		"color": d.evolved_color if w.evolved else d.color,
	}

func tick(delta: float) -> void:
	var p = game.player
	if p.dead:
		return
	for w in owned:
		w.timer -= delta
		if w.timer > 0.0:
			continue
		var s := stats(w)
		var target = game.enemies.nearest(p.position, s.range)
		if target == null:
			w.timer = 0.08
			continue
		w.timer = s.cooldown
		_fire(w, s, target)

func _fire(w: Dictionary, s: Dictionary, target) -> void:
	var d: WeaponData = w.data
	var p = game.player
	var aim := Vector3(target.pos.x - p.position.x, 0, target.pos.z - p.position.z).normalized()
	p.aim_at(aim)
	var origin: Vector3 = p.position + Vector3(0, 0.95, 0) + aim * 0.6
	var color: Color = s.color
	var count: int = s.count
	game.fx.particle(p.muzzle_position(), aim * 3.0, color.lightened(0.4), 0.24, 0.06, 0.0)
	Audio.play(d.sound)
	if d.kind == "rocket" or d.kind == "rail" or d.id == "shotgun":
		game.fx.light(origin, color, 1.8, 0.12)
		game.fx.add_shake(0.07)
	if d.kind == "rail":
		for i in count:
			var dir := aim.rotated(Vector3.UP, deg_to_rad(s.spread) * (i - (count - 1) * 0.5))
			_rail(d, s, origin, dir)
		return
	var fan := deg_to_rad(s.spread)
	for i in count:
		var offset := randf_range(-0.5, 0.5) * fan
		if count > 1:
			var t := float(i) / (count - 1) - 0.5
			if s.spread > 300.0:
				t = float(i) / count - 0.5
			offset = t * maxf(fan, deg_to_rad(5.0 * count)) + randf_range(-0.03, 0.03)
		var dir := aim.rotated(Vector3.UP, offset)
		var speed: float = d.projectile_speed * (randf_range(0.85, 1.1) if d.id == "shotgun" else 1.0)
		var shot = game.projectiles.acquire(d.kind, origin, dir * speed)
		if shot == null:
			break
		var crit: bool = randf() < p.crit_chance
		shot.damage = s.damage * (p.crit_damage if crit else 1.0)
		shot.crit = crit
		shot.pierce = s.pierce
		shot.splash = s.splash
		shot.knockback = d.knockback
		shot.slow = s.slow
		shot.color = color
		shot.source = d.id
		shot.life = s.range / d.projectile_speed * 1.15
		shot.size = 1.8 if w.evolved and d.kind == "plasma" else (1.35 if w.evolved else 1.0)

func _rail(d: WeaponData, s: Dictionary, origin: Vector3, dir: Vector3) -> void:
	var p = game.player
	var end: Vector3 = origin + dir * s.range
	game.fx.beam(origin, end, s.color, 0.32)
	game.fx.beam(origin, end, Color.WHITE, 0.11)
	var hit := {}
	var steps := int(s.range / 0.8)
	for k in steps:
		var point: Vector3 = origin + dir * (k * 0.8)
		for e in game.enemies.query(point, 0.45):
			if hit.has(e.id):
				continue
			hit[e.id] = true
			var crit: bool = randf() < p.crit_chance
			game.enemies.damage(e, s.damage * (p.crit_damage if crit else 1.0), d.id, crit, dir * d.knockback * 0.5)
		if s.splash > 0.0 and k % 5 == 4:
			game.fx.ring(point, s.splash, s.color)
			game.enemies.damage_area(point, s.splash, s.damage * 0.35, d.id, 1.0)
	if not hit.is_empty():
		game.fx.add_hitstop(0.04)
