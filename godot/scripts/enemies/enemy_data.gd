class_name EnemyData
extends Resource
## Stats and behaviour of one enemy species. Tuned per planet via PlanetData.

@export var id := ""
@export var display_name := ""
@export var model := "crawler"
## chase | ranged | explode | fly | charge | boss
@export var behavior := "chase"
@export var health := 20.0
@export var speed := 3.0
@export var damage := 8.0
@export var radius := 0.4
@export var xp := 1
@export var scale := 1.0
@export var armor := 0.0
@export var mass := 1.0
@export var coin_chance := 0.05
