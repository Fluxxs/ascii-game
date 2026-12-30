extends RefCounted
## Passive definitions, rarities and level-up card generation.

const RARITIES := [
	{"name": "COMMON", "mult": 1.0, "weight": 62.0, "color": Color(0.75, 0.82, 0.85)},
	{"name": "RARE", "mult": 1.5, "weight": 26.0, "color": Color(0.3, 0.7, 1.0)},
	{"name": "EPIC", "mult": 2.2, "weight": 10.0, "color": Color(0.8, 0.4, 1.0)},
	{"name": "LEGENDARY", "mult": 3.2, "weight": 2.5, "color": Color(1.0, 0.72, 0.15)},
]

## value is the common-rarity strength.
const PASSIVES := {
	"damage": {"name": "Overcharge", "text": "+%d%% damage", "value": 10.0, "max": 8},
	"attack_speed": {"name": "Rapid Cycler", "text": "+%d%% attack speed", "value": 8.0, "max": 8},
	"projectiles": {"name": "Split Chamber", "text": "+%d projectile", "value": 1.0, "max": 3},
	"crit_chance": {"name": "Targeting Lens", "text": "+%d%% critical chance", "value": 6.0, "max": 8},
	"crit_damage": {"name": "Hollow Points", "text": "+%d%% critical damage", "value": 20.0, "max": 8},
	"move_speed": {"name": "Jet Boots", "text": "+%d%% movement speed", "value": 7.0, "max": 6},
	"max_health": {"name": "Reinforced Suit", "text": "+%d max health", "value": 20.0, "max": 8},
	"armor": {"name": "Ablative Armor", "text": "+%d armor", "value": 1.0, "max": 6},
	"regen": {"name": "Nanite Repair", "text": "+%.1f health per second", "value": 0.6, "max": 6},
	"pickup_range": {"name": "Magnet Field", "text": "+%d%% pickup range", "value": 25.0, "max": 6},
	"luck": {"name": "Probability Core", "text": "+%d%% luck", "value": 12.0, "max": 6},
}

static func roll_rarity(luck: float) -> int:
	var weights := []
	var total := 0.0
	for i in RARITIES.size():
		var w: float = RARITIES[i].weight * (1.0 + (luck - 1.0) * i)
		weights.append(maxf(0.1, w))
		total += weights[i]
	var roll := randf() * total
	for i in weights.size():
		roll -= weights[i]
		if roll <= 0.0:
			return i
	return 0

static func passive_card(id: String, rarity: int) -> Dictionary:
	var d: Dictionary = PASSIVES[id]
	var value: float = d.value
	if id == "projectiles":
		rarity = 2
	else:
		value *= RARITIES[rarity].mult
	if id == "armor":
		value = roundf(value)
	var shown: float = value if id == "regen" else roundf(value)
	return {"type": "passive", "id": id, "rarity": rarity, "value": value, "title": d.name, "text": d.text % shown}

## Returns three distinct cards.
static func generate(game, amount := 3) -> Array:
	var player = game.player
	var weapons = game.weapons
	var candidates := []
	for id in game.weapon_data:
		var d: WeaponData = game.weapon_data[id]
		var w: Dictionary = weapons.get_entry(id)
		if w.is_empty():
			if weapons.owned.size() < weapons.MAX_WEAPONS:
				candidates.append([{"type": "weapon", "id": id, "rarity": 1, "title": d.display_name, "text": "NEW WEAPON\n" + d.description}, 0.7])
		elif w.level < d.max_level():
			var note: String = d.level_notes[w.level - 1]
			candidates.append([{"type": "weapon", "id": id, "rarity": 1 if w.level < 4 else 2, "title": "%s  Lv %d" % [d.display_name, w.level + 1], "text": note}, 1.5])
	for id in PASSIVES:
		if player.passive_level(id) < PASSIVES[id].max:
			var weight := 0.3 if id == "projectiles" else 1.0
			candidates.append([passive_card(id, roll_rarity(player.luck)), weight])
	var out := []
	while out.size() < amount and not candidates.is_empty():
		var total := 0.0
		for c in candidates:
			total += c[1]
		var roll := randf() * total
		for i in candidates.size():
			roll -= candidates[i][1]
			if roll <= 0.0:
				out.append(candidates[i][0])
				candidates.remove_at(i)
				break
	while out.size() < amount:
		out.append({"type": "heal", "id": "heal", "rarity": 0, "title": "Field Medkit", "text": "Restore 35 health and gain 15 coins"})
	return out

static func apply(game, card: Dictionary) -> void:
	match card.type:
		"weapon":
			game.weapons.add(card.id)
		"passive":
			game.player.apply_passive(card.id, card.value)
		"evolve":
			game.weapons.evolve(card.id)
		"heal":
			game.player.heal(35.0)
			game.coins += 15
