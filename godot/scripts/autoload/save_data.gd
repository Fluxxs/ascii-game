extends Node
## Persistent profile: currency, unlocks, permanent upgrades, settings, lifetime stats.

const PATH := "user://save.json"
const VERSION := 1

## Permanent upgrade table. value = per level bonus, cost grows linearly.
const PERMANENT := {
	"vitality": {"name": "Suit Plating", "desc": "+10 max health", "max": 8, "cost": 40},
	"power": {"name": "Capacitors", "desc": "+5% damage", "max": 8, "cost": 60},
	"boots": {"name": "Servo Boots", "desc": "+3% move speed", "max": 5, "cost": 50},
	"armor": {"name": "Hull Weave", "desc": "+1 armor", "max": 5, "cost": 80},
	"magnet": {"name": "Grav Coil", "desc": "+12% pickup range", "max": 5, "cost": 40},
	"luck": {"name": "Lucky Charm", "desc": "+8% luck", "max": 5, "cost": 70},
	"reroll": {"name": "Data Scrambler", "desc": "+1 reroll per run", "max": 4, "cost": 120},
	"greed": {"name": "Salvage Rights", "desc": "+10% coins", "max": 5, "cost": 90},
}

var data := {}
var persistence_enabled := true

func _ready() -> void:
	load_data()

func _defaults() -> Dictionary:
	return {
		"version": VERSION, "coins": 0, "characters": ["vega"], "planets": ["verdant"],
		"permanent": {}, "character": "vega", "planet": "verdant",
		"settings": {"quality": 1, "master": 0.8, "music": 0.5, "sfx": 0.8, "shake": true, "numbers": true, "cam_sens": 1.0},
		"stats": {"runs": 0, "wins": 0, "kills": 0, "best_time": 0.0, "best_level": 1, "coins_earned": 0},
		"history": [],
	}

func load_data() -> void:
	data = _defaults()
	if not FileAccess.file_exists(PATH):
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if typeof(parsed) != TYPE_DICTIONARY:
		push_warning("Save file unreadable, starting a new profile.")
		return
	for key in parsed:
		if key == "settings" or key == "stats":
			data[key].merge(parsed[key], true)
		else:
			data[key] = parsed[key]

func save() -> void:
	if not persistence_enabled:
		return
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data))

func reset() -> void:
	data = _defaults()
	save()

func setting(key: String):
	return data.settings[key]

func set_setting(key: String, value) -> void:
	data.settings[key] = value
	save()

func perm_level(id: String) -> int:
	return int(data.permanent.get(id, 0))

func perm_cost(id: String) -> int:
	return int(PERMANENT[id].cost) * (perm_level(id) + 1)

func buy_permanent(id: String) -> bool:
	if perm_level(id) >= int(PERMANENT[id].max) or int(data.coins) < perm_cost(id):
		return false
	data.coins = int(data.coins) - perm_cost(id)
	data.permanent[id] = perm_level(id) + 1
	save()
	return true

func unlock_character(id: String, price: int) -> bool:
	if data.characters.has(id):
		return true
	if int(data.coins) < price:
		return false
	data.coins = int(data.coins) - price
	data.characters.append(id)
	save()
	return true

func unlock_planet(id: String) -> void:
	if not data.planets.has(id):
		data.planets.append(id)
		save()

func record_run(summary: Dictionary) -> void:
	var s: Dictionary = data.stats
	s.runs = int(s.runs) + 1
	s.wins = int(s.wins) + (1 if summary.won else 0)
	s.kills = int(s.kills) + int(summary.kills)
	s.best_time = maxf(float(s.best_time), float(summary.time))
	s.best_level = maxi(int(s.best_level), int(summary.level))
	s.coins_earned = int(s.coins_earned) + int(summary.coins)
	data.coins = int(data.coins) + int(summary.coins)
	data.history.push_front(summary.duplicate())
	if data.history.size() > 8:
		data.history.resize(8)
	save()
