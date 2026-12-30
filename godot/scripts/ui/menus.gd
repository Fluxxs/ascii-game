extends Control
## All menu screens. Each screen is rebuilt on demand from current data.

const UI := preload("res://scripts/ui/ui_kit.gd")
const Upgrades := preload("res://scripts/upgrades/upgrade_db.gd")
const Title := preload("res://scripts/ui/title_art.gd")

var game
var screen
var controls
var hud
var current := ""
var _content: Control
var _shade: ColorRect

func setup(game_ref, screen_ref, controls_ref, hud_ref) -> void:
	game = game_ref
	screen = screen_ref
	controls = controls_ref
	hud = hud_ref
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shade = ColorRect.new()
	_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_shade)
	game.level_up.connect(func(cards): _cards("LEVEL %d — CHOOSE AN UPGRADE" % (game.level - game.pending_levels + 1), cards))
	game.chest_opened.connect(func(cards, title): _cards(title, cards))
	game.merchant_opened.connect(show_merchant)
	game.run_ended.connect(show_game_over)
	get_viewport().size_changed.connect(_fit)

func _clear(name: String, shade: float) -> void:
	current = name
	if _content:
		_content.queue_free()
		_content = null
	_shade.color = Color(0, 0.012, 0.025, shade)
	_shade.mouse_filter = Control.MOUSE_FILTER_STOP if name != "" else Control.MOUSE_FILTER_IGNORE
	controls.release_all()

## Centers content inside the safe area and shrinks it when a screen is small.
func _present(content: Control) -> void:
	_content = content
	add_child(content)
	content.modulate.a = 0.0
	create_tween().tween_property(content, "modulate:a", 1.0, 0.18)
	content.resized.connect(_fit)
	_fit.call_deferred()

func _fit() -> void:
	if _content == null:
		return
	var area: Rect2 = controls.safe_rect()
	_content.size = _content.get_combined_minimum_size()
	var k := minf(1.0, minf((area.size.x - 20) / maxf(1.0, _content.size.x), (area.size.y - 16) / maxf(1.0, _content.size.y)))
	_content.scale = Vector2(k, k)
	_content.position = area.position + (area.size - _content.size * k) * 0.5

func close() -> void:
	_clear("", 0.0)

# ------------------------------------------------------------------ main flow

func show_main() -> void:
	hud.visible = false
	game.show_attract(Save.data.planet, Save.data.character)
	_clear("main", 0.0)
	var v := UI.column(10)
	v.add_child(Title.new())
	v.add_child(UI.label("S U R V I V O R", 44, Color.WHITE, true))
	v.add_child(UI.label("stranded · outnumbered · rendered in text", 17, UI.DIM, true))
	var buttons := UI.column(10)
	buttons.add_child(UI.button("▶  DEPLOY", show_characters))
	buttons.add_child(UI.button("PERMANENT UPGRADES", show_upgrades))
	buttons.add_child(UI.button("RUN STATISTICS", show_stats))
	buttons.add_child(UI.button("SETTINGS", show_settings.bind("main")))
	for b in buttons.get_children():
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(buttons)
	v.add_child(UI.label("◆ %d" % int(Save.data.coins), 22, Color(1.0, 0.82, 0.3), true))
	_present(v)
	# keep the astronaut visible: menu sits on the left third
	_place_left.call_deferred()

func _place_left() -> void:
	if current == "main" and _content:
		_fit()
		_content.position.x = controls.safe_rect().position.x + 50

func show_characters() -> void:
	_clear("characters", 0.25)
	var v := UI.column(18)
	v.add_child(UI.label("SELECT ASTRONAUT", 32, UI.ACCENT, true))
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 250)
	v.add_child(spacer)
	var h := UI.row()
	for id in game.CHARACTERS:
		var c: Dictionary = game.CHARACTERS[id]
		var owned: bool = Save.data.characters.has(id)
		var text := "%s\n\n%s\n\n%s" % [c.name, c.desc, ("SELECTED" if Save.data.character == id else "SELECT") if owned else "UNLOCK ◆ %d" % c.price]
		var b := UI.button(text, _select_character.bind(id), Vector2(300, 190), 18)
		b.disabled = not owned and int(Save.data.coins) < c.price
		if Save.data.character == id:
			b.add_theme_stylebox_override("normal", UI.box(Color(0.05, 0.22, 0.18, 0.95), UI.ACCENT, 3))
		h.add_child(b)
	v.add_child(h)
	var nav := UI.row()
	nav.add_child(UI.button("◀ BACK", show_main, Vector2(200, 56)))
	nav.add_child(UI.button("PLANET SELECT ▶", show_planets, Vector2(300, 56)))
	v.add_child(nav)
	v.add_child(UI.label("◆ %d" % int(Save.data.coins), 20, Color(1.0, 0.82, 0.3), true))
	_shade.color.a = 0.0
	_present(v)

func _select_character(id: String) -> void:
	if Save.unlock_character(id, game.CHARACTERS[id].price):
		Save.data.character = id
		Save.save()
		game.show_attract(Save.data.planet, id)
		show_characters()

func show_planets() -> void:
	_clear("planets", 0.35)
	var v := UI.column(18)
	v.add_child(UI.label("SELECT DESTINATION", 32, UI.ACCENT, true))
	var h := UI.row()
	for id in game.PLANET_ORDER:
		var p: PlanetData = game.planets[id]
		var unlocked: bool = Save.data.planets.has(id)
		var card := UI.column(8)
		var panel := PanelContainer.new()
		panel.custom_minimum_size = Vector2(340, 290)
		panel.add_child(card)
		card.add_child(UI.label(p.display_name, 24, p.ground_b.lightened(0.55), true))
		card.add_child(UI.label("THREAT " + "▲".repeat(game.PLANET_ORDER.find(id) + 1), 18, p.accent_color, true))
		var d := UI.label(p.description, 17, UI.DIM, true)
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d.custom_minimum_size = Vector2(300, 90)
		card.add_child(d)
		card.add_child(UI.label("Apex at " + UI.time_text(p.boss_time), 17, Color.WHITE, true))
		var b := UI.button("LAUNCH" if unlocked else "LOCKED", start.bind(id), Vector2(280, 60))
		b.disabled = not unlocked
		card.add_child(b)
		h.add_child(panel)
	v.add_child(h)
	v.add_child(UI.label("Defeat a planet's apex creature to unlock the next.", 16, UI.DIM, true))
	var back := UI.button("◀ BACK", show_characters, Vector2(200, 54))
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(back)
	_present(v)

func start(planet_id: String) -> void:
	Save.data.planet = planet_id
	Save.save()
	close()
	hud.reset()
	hud.visible = true
	game.start_run(planet_id, Save.data.character)

# ------------------------------------------------------------------ in run

func _cards(title: String, cards: Array) -> void:
	_clear("cards", 0.6)
	var v := UI.column(20)
	v.add_child(UI.label(title, 32, UI.ACCENT, true))
	var h := UI.row(18)
	for i in cards.size():
		var c: Dictionary = cards[i]
		var rarity: Dictionary = Upgrades.RARITIES[c.rarity]
		var b := UI.button("", pick_card.bind(i), Vector2(330, 300))
		b.add_theme_stylebox_override("normal", UI.box(Color(0.02, 0.06, 0.09, 0.97), rarity.color, 3))
		b.add_theme_stylebox_override("hover", UI.box(Color(rarity.color * 0.25, 0.97), rarity.color.lightened(0.3), 4))
		var inner := UI.column(14)
		inner.set_anchors_preset(Control.PRESET_FULL_RECT)
		inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.add_child(UI.label("[%d]  %s" % [i + 1, rarity.name], 17, rarity.color, true))
		inner.add_child(UI.label(_icon(c), 40, rarity.color, true))
		for pair in [[c.title, 23, Color.WHITE], [c.text, 18, UI.DIM]]:
			var l := UI.label(pair[0], pair[1], pair[2], true)
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.custom_minimum_size = Vector2(290, 0)
			l.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			inner.add_child(l)
		b.add_child(inner)
		h.add_child(b)
	v.add_child(h)
	var r := UI.button("⟳ REROLL (%d)  [R]" % game.rerolls, try_reroll, Vector2(280, 58))
	r.disabled = game.rerolls <= 0 or (not cards.is_empty() and cards[0].type == "evolve")
	r.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(r)
	_present(v)

func _icon(card: Dictionary) -> String:
	match card.type:
		"weapon": return "╔╦══─"
		"evolve": return "★ ★ ★"
		"heal": return "[ + ]"
	var icons := {"damage": "»»»", "attack_speed": "≡≡≡", "projectiles": "⋮⋮⋮", "crit_chance": "(◎)", "crit_damage": "‼", "move_speed": "→→", "max_health": "♥", "armor": "[▓]", "regen": "+++", "pickup_range": "∩", "luck": "♣"}
	return icons.get(card.id, "◆")

## Cards ignore input briefly so a held joystick thumb cannot pick by accident.
var _cards_opened := 0

func pick_card(index: int) -> void:
	if current != "cards" or Time.get_ticks_msec() - _cards_opened < 350:
		return
	close()
	game.choose_card(index)

func try_reroll() -> void:
	if current == "cards":
		game.reroll()

func toggle_pause() -> void:
	if current == "pause" or current == "settings_pause":
		close()
		game.set_paused(false)
	elif current == "" and game.state == game.State.PLAYING:
		show_pause()

func show_pause() -> void:
	game.set_paused(true)
	_clear("pause", 0.6)
	var panel := PanelContainer.new()
	var v := UI.column(12)
	panel.add_child(v)
	v.add_child(UI.label("— PAUSED —", 34, UI.ACCENT, true))
	var lines := []
	var p = game.player
	lines.append("Damage x%.2f    Attack speed x%.2f    Armor %d" % [p.damage_mult, p.attack_speed, int(p.armor)])
	lines.append("Crit %d%% x%.2f    Speed x%.2f    Luck x%.2f" % [int(p.crit_chance * 100), p.crit_damage, p.speed_mult, p.luck])
	for w in game.weapons.owned:
		var d: WeaponData = w.data
		if not w.evolved:
			lines.append("%s %d/%d — evolves with %s" % [d.display_name, w.level, d.max_level(), Upgrades.PASSIVES[d.evolution_passive].name])
	v.add_child(UI.label("\n".join(lines), 17, UI.DIM, true))
	for b in [UI.button("RESUME", toggle_pause), UI.button("SETTINGS", show_settings.bind("pause")), UI.button("ABANDON RUN", _abandon)]:
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(b)
	_present(panel)

func _abandon() -> void:
	close()
	game.abandon()

func show_merchant() -> void:
	_clear("merchant", 0.55)
	var panel := PanelContainer.new()
	var v := UI.column(10)
	panel.add_child(v)
	v.add_child(UI.label("THE DRIFTING MERCHANT", 30, Color(0.85, 0.65, 1.0), true))
	v.add_child(UI.label("\"You found me. Few do. Coins, traveller?\"", 17, UI.DIM, true))
	v.add_child(UI.label("◆ %d" % game.coins, 24, Color(1.0, 0.82, 0.3), true))
	for i in game.merchant.offers.size():
		var o: Dictionary = game.merchant.offers[i]
		var b := UI.button("%s — %s     %s" % [o.name, o.desc, "SOLD" if o.sold else "◆ %d" % o.cost], _buy.bind(i), Vector2(720, 52), 18)
		b.disabled = o.sold or game.coins < o.cost
		v.add_child(b)
	v.add_child(UI.button("LEAVE", _leave_merchant))
	_present(panel)

func _buy(i: int) -> void:
	if game.merchant.buy(i):
		show_merchant()

func _leave_merchant() -> void:
	close()
	game.close_merchant()

func show_game_over(s: Dictionary) -> void:
	_clear("over", 0.7)
	hud.visible = false
	var panel := PanelContainer.new()
	var v := UI.column(10)
	panel.add_child(v)
	v.add_child(UI.label("MISSION COMPLETE" if s.won else "GAME OVER", 40, UI.ACCENT if s.won else Color(1.0, 0.35, 0.35), true))
	v.add_child(UI.label("%s  ·  %s" % [s.character, s.planet], 18, UI.DIM, true))
	v.add_child(UI.label("Time %s    Level %d    Kills %d    Damage taken %d" % [UI.time_text(s.time), s.level, s.kills, int(s.damage_taken)], 21, Color.WHITE, true))
	v.add_child(UI.label(", ".join(PackedStringArray(s.weapons)), 17, UI.DIM, true))
	var total := 0.0
	for k in s.damage:
		total += s.damage[k]
	for k in s.damage:
		var name: String = game.weapon_data[k].display_name if game.weapon_data.has(k) else k.capitalize()
		var share: float = s.damage[k] / maxf(1.0, total)
		v.add_child(UI.label("%-14s %-20s %7d" % [name, "#".repeat(int(share * 20)), int(s.damage[k])], 17, UI.ACCENT, true))
	v.add_child(UI.label("+ ◆ %d    (bank ◆ %d)" % [s.coins, int(Save.data.coins)], 26, Color(1.0, 0.82, 0.3), true))
	var h := UI.row()
	h.add_child(UI.button("RETRY", start.bind(Save.data.planet), Vector2(190, 58)))
	h.add_child(UI.button("UPGRADES", show_upgrades_from_run, Vector2(210, 58)))
	h.add_child(UI.button("MAIN MENU", show_main, Vector2(210, 58)))
	v.add_child(h)
	_present(panel)

func show_upgrades_from_run() -> void:
	game.show_attract(Save.data.planet, Save.data.character)
	show_upgrades()

# ------------------------------------------------------------------ meta screens

func show_upgrades() -> void:
	_clear("upgrades", 0.6)
	var v := UI.column(12)
	v.add_child(UI.label("PERMANENT UPGRADES", 32, UI.ACCENT, true))
	v.add_child(UI.label("◆ %d" % int(Save.data.coins), 24, Color(1.0, 0.82, 0.3), true))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 10)
	for id in Save.PERMANENT:
		var u: Dictionary = Save.PERMANENT[id]
		var lv := Save.perm_level(id)
		var maxed := lv >= int(u.max)
		var text := "%s  [%s%s]\n%s   %s" % [u.name, "■".repeat(lv), "·".repeat(int(u.max) - lv), u.desc, "MAX" if maxed else "◆ %d" % Save.perm_cost(id)]
		var b := UI.button(text, func():
			if Save.buy_permanent(id):
				show_upgrades(), Vector2(470, 70), 18)
		b.disabled = maxed or int(Save.data.coins) < Save.perm_cost(id)
		grid.add_child(b)
	v.add_child(grid)
	var back := UI.button("◀ BACK", show_main, Vector2(220, 54))
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(back)
	_present(v)

func show_stats() -> void:
	_clear("stats", 0.65)
	var panel := PanelContainer.new()
	var v := UI.column(10)
	panel.add_child(v)
	var s: Dictionary = Save.data.stats
	v.add_child(UI.label("RUN STATISTICS", 32, UI.ACCENT, true))
	v.add_child(UI.label("Runs %d    Victories %d    Total kills %d\nBest time %s    Best level %d    Coins earned %d" % [int(s.runs), int(s.wins), int(s.kills), UI.time_text(s.best_time), int(s.best_level), int(s.coins_earned)], 20, Color.WHITE, true))
	v.add_child(UI.label("RECENT RUNS", 18, UI.DIM, true))
	if Save.data.history.is_empty():
		v.add_child(UI.label("No runs recorded yet.", 17, UI.DIM, true))
	for r in Save.data.history:
		v.add_child(UI.label("%-4s %-16s %s  Lv%-3d %4d kills" % ["WIN" if r.won else "KIA", r.planet, UI.time_text(r.time), int(r.level), int(r.kills)], 17, Color(0.8, 0.95, 0.9), true))
	v.add_child(UI.button("◀ BACK", show_main))
	_present(panel)

func show_settings(from: String) -> void:
	_clear("settings_" + from, 0.65)
	var panel := PanelContainer.new()
	var v := UI.column(10)
	panel.add_child(v)
	v.add_child(UI.label("SETTINGS", 32, UI.ACCENT, true))
	var names := ["LOW", "MEDIUM", "HIGH"]
	v.add_child(UI.button("ASCII quality: " + names[int(Save.setting("quality"))], func():
		Save.set_setting("quality", (int(Save.setting("quality")) + 1) % 3)
		screen.rebuild()
		show_settings(from), Vector2(440, 54)))
	for pair in [["master", "Master volume"], ["music", "Music"], ["sfx", "Effects"]]:
		var key: String = pair[0]
		v.add_child(UI.button("%s: %d%%" % [pair[1], int(round(float(Save.setting(key)) * 100))], func():
			Save.set_setting(key, fmod(snappedf(float(Save.setting(key)), 0.2) + 0.2, 1.2))
			Audio.update_volumes()
			show_settings(from), Vector2(440, 54)))
	for pair in [["shake", "Screen shake"], ["numbers", "Damage numbers"]]:
		var key: String = pair[0]
		v.add_child(UI.button("%s: %s" % [pair[1], "ON" if Save.setting(key) else "OFF"], func():
			Save.set_setting(key, not Save.setting(key))
			show_settings(from), Vector2(440, 54)))
	v.add_child(UI.label("Shadows and crowd limits apply on the next run.", 15, UI.DIM, true))
	v.add_child(UI.button("◀ BACK", show_main if from == "main" else show_pause, Vector2(440, 54)))
	_present(panel)

func _notification(what: int) -> void:
	if what == NOTIFICATION_CHILD_ORDER_CHANGED and current == "cards":
		_cards_opened = Time.get_ticks_msec()
