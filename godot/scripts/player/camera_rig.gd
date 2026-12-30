extends Camera3D
## Smooth third person isometric style camera with orbit and zoom.

const MIN_DIST := 10.0
const MAX_DIST := 23.0
const ELEVATION := deg_to_rad(48.0)

var yaw := deg_to_rad(35.0)
var target_yaw := deg_to_rad(35.0)
var distance := 14.0
var target_distance := 14.0
var focus := Vector3.ZERO

func _ready() -> void:
	fov = 40.0
	near = 0.5
	far = 80.0
	current = true

func orbit(amount: float) -> void:
	target_yaw += amount

func zoom(amount: float) -> void:
	target_distance = clampf(target_distance + amount, MIN_DIST, MAX_DIST)

func snap(point: Vector3) -> void:
	focus = point
	yaw = target_yaw
	distance = target_distance
	follow(0.0, point, 0.0)

func follow(delta: float, point: Vector3, shake: float) -> void:
	focus = focus.lerp(point, minf(1.0, delta * 9.0))
	yaw = lerp_angle(yaw, target_yaw, minf(1.0, delta * 10.0))
	distance = lerpf(distance, target_distance, minf(1.0, delta * 7.0))
	var offset := Vector3(sin(yaw) * cos(ELEVATION), sin(ELEVATION), cos(yaw) * cos(ELEVATION)) * distance
	var look := focus + Vector3(0, 0.8, 0)
	position = look + offset
	look_at(look, Vector3.UP)
	if shake > 0.0 and Save.setting("shake"):
		h_offset = randf_range(-shake, shake) * 0.6
		v_offset = randf_range(-shake, shake) * 0.6
	else:
		h_offset = 0.0
		v_offset = 0.0
