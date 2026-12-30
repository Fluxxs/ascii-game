extends Node3D
## Player state: movement, health and all run stats.

const Astronaut := preload("res://scripts/player/astronaut.gd")
const MB := preload("res://scripts/models/mesh_builder.gd")
const BASE_SPEED := 5.2

var game
var model: Node3D
var move_input := Vector2.ZERO
var velocity := Vector3.ZERO
var facing := Vector3(0, 0, 1)
var _aim := Vector3(0, 0, 1)
var _aim_time := 0.0

var hp := 100.0
var max_hp := 100.0
var armor := 0.0
var regen := 0.0
var damage_mult := 1.0
var attack_speed := 1.0
var extra_projectiles := 0
var crit_chance := 0.05
var crit_damage := 1.75
var speed_mult := 1.0
var pickup_range := 2.4
var luck := 1.0
var passives := {}
var dead := false
var invulnerable := 0.0
var slow_time := 0.0
var _env_accum := 0.0
var godmode := false

func _ready() -> void:
	model = Astronaut.new()
	add_child(model)
	model.scale = Vector3.ONE * 1.28
	var m = MB.new()
	for i in 20:
		var a := TAU * i / 20.0
		m.box(Vector3(cos(a) * 0.75, 0.04, sin(a) * 0.75), Vector3(0.13, 0.04, 0.13), Color(0.3, 1.0, 0.8, 0.8))
	var ring := MeshInstance3D.new()
	ring.mesh = m.commit()
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0, 2.6, 0.4)
	lamp.omni_range = 5.0
	lamp.light_energy = 0.7
	lamp.light_color = Color(0.85, 0.95, 1.0)
	add_child(lamp)

func reset(game_ref, character: Dictionary) -> void:
	game = game_ref
	model.build(character.suit, character.trim)
	model.revive()
	position = Vector3.ZERO
	velocity = Vector3.ZERO
	move_input = Vector2.ZERO
	max_hp = 100.0 + character.get("hp", 0.0) + Save.perm_level("vitality") * 10.0
	hp = max_hp
	armor = character.get("armor", 0.0) + Save.perm_level("armor")
	regen = 0.0
	damage_mult = 1.0 + Save.perm_level("power") * 0.05
	attack_speed = 1.0
	extra_projectiles = 0
	crit_chance = 0.05 + character.get("crit", 0.0)
	crit_damage = 1.75
	speed_mult = 1.0 + character.get("speed", 0.0) + Save.perm_level("boots") * 0.03
	pickup_range = 2.4 * (1.0 + Save.perm_level("magnet") * 0.12)
	luck = 1.0 + Save.perm_level("luck") * 0.08
	passives.clear()
	godmode = false
	_env_accum = 0.0
	dead = false
	invulnerable = 1.0
	slow_time = 0.0

func passive_level(id: String) -> int:
	return passives.get(id, 0)

func apply_passive(id: String, value: float) -> void:
	passives[id] = passive_level(id) + 1
	match id:
		"damage": damage_mult += value / 100.0
		"attack_speed": attack_speed += value / 100.0
		"projectiles": extra_projectiles += 1
		"crit_chance": crit_chance += value / 100.0
		"crit_damage": crit_damage += value / 100.0
		"move_speed": speed_mult += value / 100.0
		"max_health":
			max_hp += value
			heal(value)
		"armor": armor += value
		"regen": regen += value
		"pickup_range": pickup_range *= 1.0 + value / 100.0
		"luck": luck += value / 100.0

func heal(amount: float) -> void:
	if not dead:
		hp = minf(max_hp, hp + amount)

func take_damage(amount: float) -> void:
	if dead or invulnerable > 0.0 or godmode:
		return
	# armor reduces flat damage but never below 25%
	var dealt := maxf(amount * 0.25, amount - armor)
	hp -= dealt
	invulnerable = 0.55
	model.hit()
	game.on_player_hurt(dealt)
	if hp <= 0.0:
		_die()

## Continuous damage from pools and clouds.
func environment_damage(per_second: float, delta: float) -> void:
	if dead or godmode:
		return
	_env_accum += per_second * delta
	if _env_accum >= 4.0:
		var dealt := maxf(1.0, _env_accum - armor * 0.5)
		_env_accum = 0.0
		hp -= dealt
		model.hit()
		game.on_player_hurt(dealt)
		if hp <= 0.0:
			_die()

func _die() -> void:
	hp = 0.0
	dead = true
	model.die()
	game.on_player_died()

func aim_at(dir: Vector3) -> void:
	_aim = dir
	_aim_time = 0.5
	model.shoot()

func muzzle_position() -> Vector3:
	return model.muzzle.global_position if model.muzzle else position + Vector3(0, 1, 0)

func tick(delta: float) -> void:
	invulnerable = maxf(0.0, invulnerable - delta)
	slow_time = maxf(0.0, slow_time - delta)
	_aim_time = maxf(0.0, _aim_time - delta)
	if dead:
		model.animate(delta, 0.0)
		return
	heal(regen * delta)
	var yaw: float = game.camera.yaw
	var dir := Vector3(move_input.x, 0, move_input.y).rotated(Vector3.UP, yaw)
	var speed := BASE_SPEED * speed_mult * (0.6 if slow_time > 0.0 else 1.0)
	velocity = velocity.lerp(dir * speed, minf(1.0, delta * 14.0))
	position = game.world.resolve(position + velocity * delta, 0.4)
	var flat_speed := velocity.length()
	if flat_speed > 0.4:
		facing = velocity.normalized()
	var look := _aim if _aim_time > 0.0 else facing
	model.rotation.y = lerp_angle(model.rotation.y, atan2(look.x, look.z), minf(1.0, delta * 16.0))
	model.animate(delta, flat_speed)
	# blink while invulnerable after a hit
	model.visible = invulnerable <= 0.0 or int(invulnerable * 16.0) % 2 == 0 or game.time < 1.0
	if flat_speed > 3.0 and randf() < delta * 14.0:
		game.fx.particle(position + Vector3(randf_range(-0.2, 0.2), 0.05, 0), Vector3(0, 0.8, 0), game.planet.ground_b.lightened(0.25), 0.1, 0.35, 1.0)
