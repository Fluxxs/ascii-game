extends Node3D
## The hidden merchant: a cloaked trader that appears once per run, somewhere off screen.

const MB := preload("res://scripts/models/mesh_builder.gd")
const Upgrades := preload("res://scripts/upgrades/upgrade_db.gd")

var game
var active := false
var arrival := 90.0
var linger := 0.0
var progress := 0.0
var found := false
var offers: Array[Dictionary] = []
var _ring: MeshInstance3D

func _ready() -> void:
	var m = MB.new()
	var cloak := Color(0.35, 0.18, 0.5)
	m.tube(Vector3.ZERO, Vector3(0, 1.4, 0), 0.65, 0.25, cloak, 10)
	m.ellipsoid(Vector3(0, 1.62, 0), Vector3(0.32, 0.34, 0.32), cloak.darkened(0.3))
	for x in [-0.09, 0.09]:
		m.ellipsoid(Vector3(x, 1.63, 0.29), Vector3(0.05, 0.035, 0.03), Color(1.0, 0.85, 0.2, 0.98), 6, 4)
	m.box(Vector3(0, 1.0, -0.6), Vector3(0.9, 1.0, 0.5), Color(0.55, 0.38, 0.2))
	m.ellipsoid(Vector3(0.4, 1.75, -0.6), Vector3(0.22, 0.22, 0.22), Color(0.3, 1.0, 0.85, 0.9), 8, 5)
	m.tube(Vector3(0.75, 0, 0.3), Vector3(0.75, 2.3, 0.3), 0.04, 0.04, Color(0.7, 0.7, 0.75), 6)
	m.ellipsoid(Vector3(0.75, 2.45, 0.3), Vector3(0.18, 0.18, 0.18), Color(1.0, 0.8, 0.25, 0.98), 8, 5)
	var mi := MeshInstance3D.new()
	mi.mesh = m.commit()
	add_child(mi)
	var ring = MB.new()
	for i in 24:
		var a := TAU * i / 24.0
		ring.box(Vector3(cos(a) * 2.0, 0.06, sin(a) * 2.0), Vector3(0.22, 0.08, 0.22), Color(1.0, 0.8, 0.2, 0.9))
	_ring = MeshInstance3D.new()
	_ring.mesh = ring.commit()
	add_child(_ring)
	visible = false

func reset(game_ref) -> void:
	game = game_ref
	active = false
	visible = false
	found = false
	arrival = randf_range(75.0, 140.0)

func _appear() -> void:
	active = true
	visible = true
	found = false
	linger = 75.0
	progress = 0.0
	var p: Vector3 = game.player.position
	var a := randf() * TAU
	var spot := p + Vector3(cos(a), 0, sin(a)) * 20.0
	if Vector2(spot.x, spot.z).length() > 38.0:
		spot = -p.normalized() * 24.0 if p.length() > 4.0 else Vector3(24, 0, 0)
	position = game.world.resolve(spot, 2.0)
	position.y = 0.0
	_stock()
	game.announce("...a faint trade signal flickers nearby...", Color(0.85, 0.65, 1.0))

func _stock() -> void:
	offers.clear()
	offers.append({"name": "Stim Injector", "desc": "Restore 60 health", "cost": 15, "type": "heal", "sold": false})
	offers.append({"name": "Reroll Chip", "desc": "+2 upgrade rerolls", "cost": 20, "type": "reroll", "sold": false})
	offers.append({"name": "Sealed Cache", "desc": "Open a chest now (evolves ready weapons)", "cost": 40, "type": "chest", "sold": false})
	var ids: Array = Upgrades.PASSIVES.keys().filter(func(k): return game.player.passive_level(k) < Upgrades.PASSIVES[k].max and k != "projectiles")
	ids.shuffle()
	for id in ids.slice(0, 2):
		var card: Dictionary = Upgrades.passive_card(id, 2)
		offers.append({"name": "Black Market " + card.title, "desc": card.text + " (Epic)", "cost": 35, "type": "passive", "card": card, "sold": false})

func buy(index: int) -> bool:
	var o: Dictionary = offers[index]
	if o.sold or game.coins < o.cost:
		return false
	game.coins -= o.cost
	o.sold = true
	match o.type:
		"heal": game.player.heal(60.0)
		"reroll": game.rerolls += 2
		"chest":
			game.chest_queue += 1
		"passive": Upgrades.apply(game, o.card)
	Audio.play("coin", 0.8)
	return true

func tick(delta: float) -> void:
	if not active:
		arrival -= delta
		if arrival <= 0.0:
			_appear()
		return
	_ring.rotation.y += delta * 0.6
	var to: Vector3 = game.player.position - position
	to.y = 0.0
	var d := to.length()
	rotation.y = atan2(to.x, to.z)
	if not found:
		linger -= delta
		if linger <= 0.0 and d > 16.0:
			active = false
			visible = false
			arrival = 90.0
			return
	if d < 2.0:
		if progress >= 0.0:
			progress += delta
			if progress > 0.8:
				progress = -1.0
				found = true
				game.open_merchant()
	else:
		progress = 0.0
