extends SceneTree
## Headless gameplay test:  godot --headless --path godot -s res://tests/test_runner.gd

var failures := 0
var main: Node
var game
var frame := 0

func _init() -> void:
	pass

func check(cond: bool, what: String) -> void:
	print(("  ok    " if cond else "  FAIL  ") + what)
	if not cond:
		failures += 1

func _process(_delta: float) -> bool:
	frame += 1
	if frame == 1:
		root.get_node("Save").persistence_enabled = false
		root.get_node("Save").data = root.get_node("Save")._defaults()
		main = load("res://scenes/main.tscn").instantiate()
		root.add_child(main)
		return false
	if frame == 5:
		_run()
		print("FAILURES: %d" % failures)
		quit(1 if failures > 0 else 0)
	return false

## Kites in circles, picks the first card, collects crystals.
func _bot(seconds: float, stop_when: Callable = Callable()) -> void:
	var t := 0.0
	var dt := 1.0 / 30.0
	while t < seconds:
		t += dt
		if game.state == game.State.CHOOSING:
			if main.menus.current == "merchant":
				main.menus._leave_merchant()
			else:
				game.choose_card(0)
			continue
		if game.state == game.State.OVER:
			return
		var a: float = game.time * 0.55
		game.player.move_input = Vector2(cos(a), sin(a))
		game.step(dt)
		if stop_when.is_valid() and stop_when.call():
			return

func _run() -> void:
	game = main.game
	game.set_process(false)
	var menus = main.menus
	check(menus.current == "main", "boots into main menu")
	for screen in ["show_characters", "show_planets", "show_upgrades", "show_stats"]:
		menus.call(screen)
	menus.show_settings("main")

	print("-- verdant: organic play")
	seed(1234)
	menus.start("verdant")
	check(game.state == game.State.PLAYING, "run starts")
	_bot(100.0)
	print("   time %.0f level %d kills %d hp %.0f weapons %d alive %d" % [game.time, game.level, game.kills, game.player.hp, game.weapons.owned.size(), game.enemies.count()])
	check(game.kills > 20, "enemies die to auto weapons")
	check(game.level > 3, "experience is collected and levels are gained")

	print("-- cards, reroll, pause")
	if game.state != game.State.PLAYING:
		menus.start("verdant")
	game.player.godmode = true
	game.add_xp(game.xp_needed)
	game.step(0.02)
	check(game.state == game.State.CHOOSING and game.cards.size() == 3, "level up offers three cards")
	var before: int = game.rerolls
	check(game.reroll() and game.rerolls == before - 1, "reroll consumes a charge")
	while game.state == game.State.CHOOSING:
		game.choose_card(0)
	menus.show_pause()
	var t0: float = game.time
	game.step(0.5)
	check(game.time == t0, "pause freezes the simulation")
	menus.toggle_pause()

	print("-- every weapon fires and damages; every weapon evolves")
	game.player.godmode = true
	for id in game.WEAPON_IDS:
		game.weapons.owned.clear()
		game.player.passives.clear()
		game.weapons.add(id)
		game.damage_by_source.clear()
		game.enemies.damage_area(game.player.position, 60.0, 100000.0, "test")
		game.enemies.tick(0.01)
		for i in 6:
			var a := TAU * i / 6.0
			game.enemies.spawn(game.species.brute, game.player.position + Vector3(cos(a), 0, sin(a)) * 4.0, 50.0)
		for i in 120:
			if game.state == game.State.CHOOSING:
				game.choose_card(0)
			game.player.move_input = Vector2.ZERO
			game.enemies.tick(1.0 / 30.0)
			game.weapons.tick(1.0 / 30.0)
			game.projectiles.tick(1.0 / 30.0)
		check(game.damage_by_source.get(id, 0.0) > 0.0, "%s deals damage (%d)" % [id, int(game.damage_by_source.get(id, 0.0))])
		var w: Dictionary = game.weapons.get_entry(id)
		while game.weapons.add(id):
			pass
		check(not game.weapons.can_evolve(w), "%s cannot evolve without passive" % id)
		game.player.apply_passive(w.data.evolution_passive, 1.0)
		var base: Dictionary = game.weapons.stats(w)
		check(game.weapons.evolve(id), "%s evolves -> %s" % [id, w.data.evolved_name])
		var evo: Dictionary = game.weapons.stats(w)
		check(evo.damage > base.damage, "%s evolved form is stronger" % id)
		for i in 40:
			game.enemies.tick(1.0 / 30.0)
			game.weapons.tick(1.0 / 30.0)
			game.projectiles.tick(1.0 / 30.0)

	print("-- elite, chest, merchant")
	var elite = game.enemies.spawn(game.species.brute, game.player.position + Vector3(3, 0, 0), 1.0, 1.0, true)
	game.enemies.damage(elite, 1000000.0, "test")
	check(game.pickups.list.any(func(i): return i.kind == "chest"), "elite drops a chest")
	game.collect("chest", 1)
	game.step(0.02)
	while game.fx.hitstop > 0.0 or game.state == game.State.PLAYING and game.chest_queue > 0:
		game.step(0.02)
	check(game.state == game.State.CHOOSING, "chest opens a reward choice")
	while game.state == game.State.CHOOSING:
		game.choose_card(0)
	game.merchant.arrival = 0.0
	game.merchant.tick(0.1)
	check(game.merchant.active, "merchant arrives")
	game.player.position = game.merchant.position
	for i in 40:
		game.merchant.tick(1.0 / 30.0)
	check(menus.current == "merchant", "merchant opens on approach")
	game.coins = 500
	for i in game.merchant.offers.size():
		check(game.merchant.buy(i), "buy " + game.merchant.offers[i].name)
	menus._leave_merchant()

	print("-- all bosses and planets")
	var order := ["verdant", "mars", "xeno"]
	for index in order.size():
		var id: String = order[index]
		menus.start(id)
		game.player.godmode = true
		_bot(25.0)
		game.time = game.planet.boss_time - 0.1
		_bot(10.0, func(): return game.enemies.boss != null)
		check(game.enemies.boss != null, id + " boss spawns")
		_bot(14.0)
		check(game.state != game.State.OVER, id + " boss fight runs")
		if game.enemies.boss:
			game.enemies.damage(game.enemies.boss, 10000000.0, "test")
		_bot(6.0)
		check(game.state == game.State.OVER and game.won, id + " victory reached")
		check(menus.current == "over", id + " game over screen shown")
		if index < 2:
			check(root.get_node("Save").data.planets.has(order[index + 1]), "next planet unlocked")

	print("-- hazards, death, save")
	menus.start("mars")
	var lava: Dictionary = game.world.hazards.filter(func(h): return h.type == "lava")[0]
	game.player.position = lava.pos
	game.player.invulnerable = 0.0
	var hp: float = game.player.hp
	for i in 40:
		game.world.tick(1.0 / 30.0, game)
	check(game.player.hp < hp, "lava burns")
	game.player.take_damage(100000.0)
	_bot(4.0)
	check(game.state == game.State.OVER and not game.won, "death ends the run")
	var save = root.get_node("Save")
	save.data.coins = 1000
	check(save.buy_permanent("vitality"), "permanent upgrade purchase")
	menus.start("verdant")
	check(game.player.max_hp == 110.0, "permanent upgrade applies to the next run")
	check(int(save.data.stats.runs) >= 4, "run statistics recorded")

	print("-- stress: 220 enemies, full arsenal")
	game.player.godmode = true
	game.quality = 2
	for id in ["shotgun", "minigun", "rpg"]:
		game.weapons.add(id)
	for i in 220:
		game.enemies.spawn(game.species[["crawler", "brute", "drifter"][i % 3]], Vector3(randf_range(-20, 20), 0, randf_range(-20, 20)), 100.0)
	var start := Time.get_ticks_usec()
	for i in 300:
		if game.state == game.State.CHOOSING:
			game.choose_card(0)
		game.step(1.0 / 60.0)
	print("   average CPU step with %d enemies: %.2f ms (this sandbox, no rendering)" % [game.enemies.count(), (Time.get_ticks_usec() - start) / 300000.0])
