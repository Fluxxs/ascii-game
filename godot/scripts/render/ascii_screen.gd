extends Node
## Owns the 3D SubViewport and the two ASCII passes that turn it into glyphs.

const GlyphAtlas := preload("res://scripts/render/glyph_atlas.gd")

## Character height in physical pixels per quality level (low, medium, high).
const CELL_HEIGHT := [12.0, 10.0, 8.5]
const MAX_ROWS := [72, 92, 116]

var scene_viewport: SubViewport
var cell_viewport: SubViewport
var _cell_rect: ColorRect
var _screen: ColorRect
var _cell_mat: ShaderMaterial
var _screen_mat: ShaderMaterial
var damage := 0.0
var flash := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	scene_viewport = SubViewport.new()
	scene_viewport.own_world_3d = true
	scene_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	scene_viewport.positional_shadow_atlas_size = 0
	add_child(scene_viewport)

	cell_viewport = SubViewport.new()
	cell_viewport.disable_3d = true
	cell_viewport.transparent_bg = true
	cell_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(cell_viewport)
	_cell_mat = ShaderMaterial.new()
	_cell_mat.shader = preload("res://scripts/render/ascii_cells.gdshader")
	_cell_rect = ColorRect.new()
	_cell_rect.material = _cell_mat
	cell_viewport.add_child(_cell_rect)

	var layer := CanvasLayer.new()
	layer.layer = 0
	add_child(layer)
	_screen_mat = ShaderMaterial.new()
	_screen_mat.shader = preload("res://scripts/render/ascii_glyphs.gdshader")
	_screen_mat.set_shader_parameter("atlas", GlyphAtlas.build())
	_screen = ColorRect.new()
	_screen.material = _screen_mat
	_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_screen)

	_cell_mat.set_shader_parameter("scene_tex", scene_viewport.get_texture())
	_screen_mat.set_shader_parameter("cells_tex", cell_viewport.get_texture())
	get_window().size_changed.connect(rebuild)
	rebuild()

func rebuild() -> void:
	var q := clampi(int(Save.setting("quality")), 0, 2)
	var win := Vector2(get_window().size)
	if win.x < 16 or win.y < 16:
		win = Vector2(1280, 720)
	var rows := clampi(int(win.y / CELL_HEIGHT[q]), 40, MAX_ROWS[q])
	var cell_h := win.y / rows
	var cols := int(win.x / (cell_h * 0.72))
	var grid := Vector2i(cols, rows)
	cell_viewport.size = grid
	_cell_rect.size = Vector2(grid)
	scene_viewport.size = grid * 2
	_cell_mat.set_shader_parameter("grid", Vector2(grid))
	_screen_mat.set_shader_parameter("grid", Vector2(grid))

## Converts a 3D world position to UI (canvas) coordinates.
func project(cam: Camera3D, pos: Vector3) -> Vector2:
	var p := cam.unproject_position(pos)
	return p / Vector2(scene_viewport.size) * get_viewport().get_visible_rect().size

func _process(delta: float) -> void:
	damage = maxf(0.0, damage - delta * 2.2)
	flash = maxf(0.0, flash - delta * 2.5)
	_screen_mat.set_shader_parameter("damage", damage)
	_screen_mat.set_shader_parameter("flash", flash * 0.35)
