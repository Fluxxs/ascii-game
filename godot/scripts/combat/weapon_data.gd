class_name WeaponData
extends Resource
## Data describing one weapon. Add a new .tres in res://data/weapons/ to add a weapon.

@export var id := ""
@export var display_name := ""
@export_multiline var description := ""
## bullet | rocket | plasma | rail | ice
@export var kind := "bullet"
@export var damage := 10.0
@export var cooldown := 0.5
@export var max_range := 14.0
@export var projectile_speed := 30.0
@export var count := 1
@export var spread_degrees := 3.0
@export var pierce := 0
@export var splash := 0.0
@export var knockback := 1.0
@export var slow := 0.0
@export var color := Color(1, 0.85, 0.4)
@export var sound := "rifle"
## Weapon specific upgrades for levels 2..N. Keys: damage, rate (multipliers added), count, pierce, splash, spread, range.
@export var level_bonuses: Array[Dictionary] = []
@export var level_notes: PackedStringArray = []
## Passive id needed (at least level 1) to evolve at max level.
@export var evolution_passive := ""
@export var evolved_name := ""
@export_multiline var evolved_description := ""
@export var evolved_bonus := {}
@export var evolved_color := Color(1, 1, 1)

func max_level() -> int:
	return level_bonuses.size() + 1
