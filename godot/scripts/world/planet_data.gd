class_name PlanetData
extends Resource
## One planet: roster, palette, atmosphere and hazards.

@export var id := ""
@export var display_name := ""
@export_multiline var description := ""
@export var difficulty := 1.0
@export var boss_time := 300.0
@export var boss := ""
@export var roster: PackedStringArray = []
@export var unlock_times: PackedFloat32Array = []
@export var weights: PackedFloat32Array = []
@export var body_color := Color.GREEN
@export var accent_color := Color.YELLOW
@export var ground_a := Color.DARK_GREEN
@export var ground_b := Color.GREEN
@export var vein_color := Color.CYAN
@export var vein_strength := 0.0
@export var fog_color := Color.BLACK
@export var fog_density := 0.02
@export var sun_color := Color.WHITE
@export var sun_energy := 1.2
@export var ambient_color := Color.GRAY
@export var ambient_energy := 0.5
## forest | volcanic | organic
@export var prop_style := "forest"
@export var grass_color := Color.GREEN
@export var grass_density := 1.0
## spores | lava | void
@export var hazard := "spores"
@export var hazard_count := 12
@export var music_root := 110.0
