extends SceneTree
## Balance probe: a bot that kites, grabs crystals and prefers weapon cards.
## godot --headless --path godot -s res://tests/balance.gd
var frame := 0
var main: Node

func _process(_d: float) -> bool:
	frame += 1
	if frame == 1:
		root.get_node("Save").persistence_enabled = false
		root.get_node("Save").data = root.get_node("Save")._defaults()
		main = load("res://scenes/main.tscn").instantiate()
		root.add_child(main)
	if frame < 4:
		return false
	var game = main.game
	game.set_process(false)
	for planet in ["verdant", "mars", "xeno"]:
		for s in 3:
			seed(100 + s)
			main.menus.start(planet)
			while game.state != game.State.OVER and game.time < game.planet.boss_time + 150.0:
				_drive(game)
			print("%-8s seed %d: %s at %3.0fs  level %d  kills %d  boss_seen %s" % [planet, s, "WON" if game.won else ("DIED" if game.player.dead else "alive"), game.time, game.level, game.kills, game.director.boss_spawned])
	return true

func _drive(game) -> void:
	if game.state == game.State.CHOOSING:
		if main.menus.current == "merchant":
			main.menus._leave_merchant()
			return
		var pick := 0
		for i in game.cards.size():
			if game.cards[i].type == "evolve" or game.cards[i].type == "weapon":
				pick = i
		game.choose_card(pick)
		return
	var p: Vector3 = game.player.position
	var away := Vector3.ZERO
	for e in game.enemies.list:
		var d: Vector3 = p - e.pos
		var l := maxf(0.5, d.length() - e.radius)
		if l < 6.0:
			away += d.normalized() * (6.0 - l) / l
	for o in game.projectiles.list:
		if o.kind == "hostile" and p.distance_to(o.pos) < 3.0:
			away += (p - o.pos).normalized() * 2.0
	for h in game.world.hazards:
		var hd: Vector3 = p - h.pos
		if hd.length() < h.radius + 1.5:
			away += hd.normalized() * 3.0
	var want := away
	if away.length() < 1.5:
		var best := 1e9
		for it in game.pickups.list:
			var d: float = p.distance_to(it.pos)
			if d < best:
				best = d
				want = (it.pos - p).normalized() * 2.0 + away
	want += Vector3(-p.z, 0, p.x).normalized() * 0.6 - p * (0.08 if p.length() > 30.0 else 0.0)
	var local := want.normalized().rotated(Vector3.UP, -game.camera.yaw)
	game.player.move_input = Vector2(local.x, local.z)
	game.step(1.0 / 30.0)
