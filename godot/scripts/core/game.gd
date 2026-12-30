extends Node3D
## Run controller. Owns every system and ticks them in a fixed order.

signal hud_message(text: String, color: Color)
signal level_up(cards: Array)
signal chest_opened(cards: Array, title: String)
signal merchant_opened
signal run_ended(summary: Dictionary)
signal damage_number(pos: Vector3, amount: float, crit: bool, hurt: bool)

const PlayerScene := preload("res://scenes/player.tscn")
const MeshBuilder := preload("res://scripts/models/mesh_builder.gd")
const CameraRig := preload("res://scripts/player/camera_rig.gd")
const World := preload("res://scripts/world/world.gd")
const Fx := preload("res://scripts/fx/fx.gd")
const EnemyManager := preload("res://scripts/enemies/enemy_manager.gd")
const SpawnDirector := preload("res://scripts/enemies/spawn_director.gd")
const ProjectileManager := preload("res://scripts/combat/projectile_manager.gd")
const WeaponSystem := preload("res://scripts/combat/weapon_system.gd")
const PickupManager := preload("res://scripts/pickups/pickup_manager.gd")
const Upgrades := preload("res://scripts/upgrades/upgrade_db.gd")
const Merchant := preload("res://scripts/world/merchant.gd")

const CHARACTERS := {
	"vega": {"name": "CMDR. VEGA", "weapon": "rifle", "price": 0, "desc": "Balanced soldier.\nAssault Rifle, +5% crit.", "suit": Color(0.9, 0.93, 0.96), "trim": Color(1.0, 0.5, 0.1), "crit": 0.05},
	"rook": {"name": "ENG. ROOK", "weapon": "shotgun", "price": 150, "desc": "Heavy engineer.\nShotgun, +30 HP, +2 armor,\n-6% speed.", "suit": Color(0.95, 0.72, 0.2), "trim": Color(0.2, 0.35, 0.55), "hp": 30.0, "armor": 2.0, "speed": -0.06},
	"lyra": {"name": "SCOUT LYRA", "weapon": "plasma", "price": 300, "desc": "Fast explorer.\nPlasma Gun, +15% speed,\n-20 HP.", "suit": Color(0.55, 0.85, 1.0), "trim": Color(0.95, 0.2, 0.55), "hp": -20.0, "speed": 0.15},
}
const PLANET_ORDER := ["verdant", "mars", "xeno"]
const WEAPON_IDS := ["rifle", "shotgun", "minigun", "rpg", "plasma", "railgun", "ice"]

enum State { ATTRACT, PLAYING, CHOOSING, PAUSED, ENDING, OVER }

var state := State.ATTRACT
var screen
var quality := 1
var planet: PlanetData
var planets := {}
var species := {}
var weapon_data := {}

var player: Node3D
var camera: Camera3D
var world: Node3D
var fx: Node3D
var enemies: Node3D
var projectiles: Node3D
var pickups: Node3D
var weapons = WeaponSystem.new()
var director = SpawnDirector.new()
var merchant: Node3D

var time := 0.0
var level := 1
var xp := 0
var xp_needed := 6
var pending_levels := 0
var coins := 0
var kills := 0
var rerolls := 1
var damage_by_source := {}
var damage_taken := 0.0
var won := false
var end_timer := 0.0
var character_id := "vega"
var cards: Array = []
var chest_queue := 0
var _choice_is_level := true

func _init() -> void:
	for id in WEAPON_IDS:
		weapon_data[id] = load("res://data/weapons/%s.tres" % id)
	for id in PLANET_ORDER:
		planets[id] = load("res://data/planets/%s.tres" % id)
	for id in ["crawler", "brute", "spitter", "bomber", "drifter", "carapace", "stalker", "boss_thornmother", "boss_colossus", "boss_hivemind"]:
		species[id] = load("res://data/enemies/%s.tres" % id)

func _ready() -> void:
	world = World.new()
	add_child(world)
	fx = Fx.new()
	add_child(fx)
	enemies = EnemyManager.new()
	add_child(enemies)
	projectiles = ProjectileManager.new()
	add_child(projectiles)
	pickups = PickupManager.new()
	add_child(pickups)
	player = PlayerScene.instantiate()
	add_child(player)
	merchant = Merchant.new()
	add_child(merchant)
	camera = CameraRig.new()
	add_child(camera)
	enemies.setup(self)
	projectiles.setup(self)
	pickups.setup(self)
	fx.on_flash = func(a: float): if screen: screen.flash = maxf(screen.flash, a)

func _load_planet(planet_id: String, char_id: String) -> void:
	quality = clampi(int(Save.setting("quality")), 0, 2)
	planet = planets[planet_id]
	character_id = char_id
	time = 0.0
	fx.setup(quality)
	world.generate(planet, quality, randi())
	enemies.reset(planet, species)
	projectiles.clear()
	pickups.clear()
	player.reset(self, CHARACTERS[char_id])
	weapons.reset(self)
	director.reset(self)
	Audio.play_environment(planet.id, planet.music_root)

## Menu backdrop: the chosen astronaut on the chosen planet.
func show_attract(planet_id: String, char_id: String) -> void:
	state = State.ATTRACT
	if planet == null or planet.id != planet_id:
		_load_planet(planet_id, char_id)
		for i in 9:
			var a := TAU * i / 9.0 + 0.3
			var id: String = planet.roster[i % planet.roster.size()]
			enemies.spawn(species[id], Vector3(cos(a), 0, sin(a)) * randf_range(4.5, 8.0))
	else:
		player.reset(self, CHARACTERS[char_id])
		character_id = char_id
	camera.target_distance = 9.0
	camera.snap(Vector3.ZERO)

func start_run(planet_id: String, char_id: String) -> void:
	_load_planet(planet_id, char_id)
	state = State.PLAYING
	level = 1
	xp = 0
	xp_needed = _xp_for(1)
	pending_levels = 0
	chest_queue = 0
	coins = 0
	kills = 0
	rerolls = 1 + Save.perm_level("reroll")
	damage_by_source.clear()
	damage_taken = 0.0
	won = false
	weapons.add(CHARACTERS[char_id].weapon)
	merchant.reset(self)
	camera.target_yaw = deg_to_rad(35.0)
	camera.target_distance = 14.0
	camera.snap(Vector3.ZERO)
	announce("%s — SURVIVE UNTIL THE APEX CREATURE, THEN KILL IT" % planet.display_name, Color(0.5, 1.0, 0.8))

func _xp_for(lv: int) -> int:
	return int(4 + lv * 2.5 + pow(lv, 1.5))

func _process(delta: float) -> void:
	step(minf(delta, 0.05))

## One simulation step; also used by the automated tests.
func step(delta: float) -> void:
	if planet == null:
		return
	if state == State.ATTRACT:
		player.model.rotation.y = camera.yaw + 0.35
		player.model.animate(delta, 0.0)
		camera.orbit(delta * 0.12)
		camera.follow(delta, Vector3.ZERO, 0.0)
		enemies.render()
		_update_grass()
		_update_cutout()
		return
	if state == State.PAUSED or state == State.CHOOSING or state == State.OVER:
		return
	if fx.hitstop > 0.0:
		fx.hitstop -= delta
		camera.follow(delta, player.position, fx.shake)
		return
	if state == State.ENDING:
		end_timer -= delta
		var slow := delta * 0.45
		player.tick(slow)
		enemies.render()
		fx.tick(slow)
		camera.follow(delta, player.position, fx.shake)
		if end_timer <= 0.0:
			_finish()
		return
	time += delta
	player.tick(delta)
	director.tick(delta)
	enemies.tick(delta)
	if state == State.ENDING:
		return
	weapons.tick(delta)
	projectiles.tick(delta)
	pickups.tick(delta)
	world.tick(delta, self)
	merchant.tick(delta)
	fx.tick(delta)
	camera.follow(delta, player.position, fx.shake)
	_update_grass()
	_update_cutout()
	_check_rewards()

func _update_cutout() -> void:
	var p: Vector3 = player.position + Vector3(0, 1.0, 0)
	MeshBuilder.material(false, true).set_shader_parameter("cutout", Vector4(p.x, p.y, p.z, 1.0))

func _update_grass() -> void:
	var pushers := PackedVector4Array()
	var p: Vector3 = player.position
	pushers.append(Vector4(p.x, 0, p.z, 1.5))
	for e in enemies.list:
		if pushers.size() >= 8:
			break
		if e.data.behavior != "fly" and e.pos.distance_squared_to(p) < 100.0:
			pushers.append(Vector4(e.pos.x, 0, e.pos.z, e.radius * 2.2))
	world.set_pushers(pushers)

func _check_rewards() -> void:
	if state != State.PLAYING or player.dead:
		return
	if chest_queue > 0:
		chest_queue -= 1
		_open_chest()
	elif pending_levels > 0:
		state = State.CHOOSING
		_choice_is_level = true
		cards = Upgrades.generate(self)
		level_up.emit(cards)

func _open_chest() -> void:
	state = State.CHOOSING
	_choice_is_level = false
	Audio.play("chest")
	var ready: Array = weapons.evolvable()
	if not ready.is_empty():
		cards = []
		for w in ready.slice(0, 3):
			var d: WeaponData = w.data
			cards.append({"type": "evolve", "id": d.id, "rarity": 3, "title": d.evolved_name, "text": "EVOLUTION\n" + d.evolved_description})
		chest_opened.emit(cards, "WEAPON EVOLUTION")
	else:
		cards = Upgrades.generate(self)
		for c in cards:
			if c.type == "passive" and c.rarity < 2:
				c.merge(Upgrades.passive_card(c.id, 2), true)
		chest_opened.emit(cards, "SUPPLY CACHE")

func choose_card(index: int) -> void:
	if state != State.CHOOSING or index < 0 or index >= cards.size():
		return
	Upgrades.apply(self, cards[index])
	Audio.play("ui", 1.5)
	if _choice_is_level:
		pending_levels -= 1
	state = State.PLAYING
	_check_rewards()

func reroll() -> bool:
	if state != State.CHOOSING or rerolls <= 0:
		return false
	for c in cards:
		if c.type == "evolve":
			return false
	rerolls -= 1
	cards = Upgrades.generate(self)
	Audio.play("ui", 0.8)
	if _choice_is_level:
		level_up.emit(cards)
	else:
		chest_opened.emit(cards, "SUPPLY CACHE")
	return true

func collect(kind: String, value: int) -> void:
	match kind:
		"coin":
			coins += value
			Audio.play("coin")
		"health":
			player.heal(30.0)
			fx.ring(player.position, 1.5, Color(0.3, 1.0, 0.4))
			Audio.play("heal")
		"magnet":
			pickups.vacuum()
			fx.ring(player.position, 6.0, Color(0.4, 0.7, 1.0))
			announce("MAGNETIC PULSE", Color(0.4, 0.75, 1.0))
			Audio.play("chest", 1.5)
		"chest":
			chest_queue += 1
		_:
			add_xp(value)
			Audio.play("pickup", 1.0 + float(xp) / xp_needed * 0.6)

func add_xp(amount: int) -> void:
	xp += amount
	while xp >= xp_needed:
		xp -= xp_needed
		level += 1
		pending_levels += 1
		xp_needed = _xp_for(level)
		Audio.play("levelup")
		fx.ring(player.position, 3.0, Color(0.4, 1.0, 0.9))

func on_enemy_damaged(e, counted: float, shown: float, source: String, crit: bool) -> void:
	damage_by_source[source] = damage_by_source.get(source, 0.0) + maxf(0.0, counted)
	Audio.play("crit" if crit else "hit")
	damage_number.emit(e.pos + Vector3(0, 1.2 * e.size, 0), shown, crit, false)
	if crit:
		fx.add_hitstop(0.025)
	fx.particle(e.pos + Vector3(0, 0.6 * e.size, 0), Vector3(randf_range(-3, 3), randf_range(1, 4), randf_range(-3, 3)), planet.accent_color, 0.11, 0.3)

func on_enemy_killed(e, self_destruct: bool) -> void:
	kills += 1
	var blood: Color = planet.body_color.lerp(planet.accent_color, 0.2)
	var at: Vector3 = e.pos + Vector3(0, 0.6, 0)
	fx.burst(at, blood, 8, 3.0, 0.13)
	fx.gibs(at, planet.body_color, 12 if e.boss else (5 if e.data.radius > 0.6 else 3), 0.45 if e.boss else 0.18)
	fx.pool(e.pos, Color(blood.r * 0.55, blood.g * 0.55, blood.b * 0.55), e.radius * 1.5)
	Audio.play("enemy_die", 0.7 if e.data.radius > 0.6 else 1.1)
	if e.boss:
		for i in 5:
			fx.explosion(e.pos + Vector3(randf_range(-2, 2), randf_range(0.5, 3), randf_range(-2, 2)), 3.0, planet.accent_color)
		fx.flash(1.0)
		fx.add_shake(0.6)
		coins += int(100 * planet.difficulty)
		_end(true)
		return
	if self_destruct:
		return
	pickups.drop_xp(e.pos, e.data.xp * (6 if e.elite else 1))
	if e.elite:
		pickups.drop("chest", e.pos)
		pickups.drop("health", e.pos + Vector3(1.2, 0, 0))
		for i in 6:
			pickups.drop("coin", e.pos + Vector3(randf_range(-1.5, 1.5), 0, randf_range(-1.5, 1.5)), 2)
		fx.add_hitstop(0.08)
		fx.add_shake(0.3)
		return
	if randf() < e.data.coin_chance * player.luck:
		pickups.drop("coin", e.pos + Vector3(0.3, 0, 0.3))
	var rare := randf()
	if rare < 0.006 * player.luck:
		pickups.drop("health", e.pos)
	elif rare < 0.009 * player.luck:
		pickups.drop("magnet", e.pos)

func on_player_hurt(amount: float) -> void:
	damage_taken += amount
	fx.add_shake(0.22)
	if screen:
		screen.damage = 1.0
	damage_number.emit(player.position + Vector3(0, 2.2, 0), amount, false, true)
	fx.burst(player.position + Vector3(0, 1, 0), Color(1.0, 0.2, 0.2), 6, 2.5, 0.09)
	Audio.play("hurt")

func on_player_died() -> void:
	fx.add_shake(0.5)
	Audio.play("die")
	_end(false)

func _end(victory: bool) -> void:
	if state == State.ENDING or state == State.OVER:
		return
	won = victory
	state = State.ENDING
	end_timer = 1.6 if not victory else 1.3
	announce("PLANET SECURED" if victory else "SIGNAL LOST", Color(0.4, 1.0, 0.7) if victory else Color(1.0, 0.3, 0.3))

func abandon() -> void:
	won = false
	_finish()

func _finish() -> void:
	state = State.OVER
	var bonus := int(time / 10.0) + kills / 25
	var total := int((coins + bonus) * (1.0 + Save.perm_level("greed") * 0.1))
	if won:
		var i := PLANET_ORDER.find(planet.id)
		if i + 1 < PLANET_ORDER.size():
			Save.unlock_planet(PLANET_ORDER[i + 1])
	var summary := {
		"won": won, "planet": planet.display_name, "character": CHARACTERS[character_id].name,
		"time": time, "level": level, "kills": kills, "coins": total, "damage_taken": damage_taken,
		"damage": damage_by_source.duplicate(),
		"weapons": weapons.owned.map(func(w): return "%s %s" % [w.data.evolved_name if w.evolved else w.data.display_name, "★" if w.evolved else "Lv%d" % w.level]),
	}
	Save.record_run(summary)
	run_ended.emit(summary)

func announce(text: String, color: Color) -> void:
	hud_message.emit(text, color)

func set_paused(paused: bool) -> void:
	if paused and state == State.PLAYING:
		state = State.PAUSED
	elif not paused and state == State.PAUSED:
		state = State.PLAYING

func open_merchant() -> void:
	if state == State.PLAYING:
		state = State.CHOOSING
		cards = []
		merchant_opened.emit()

func close_merchant() -> void:
	state = State.PLAYING
