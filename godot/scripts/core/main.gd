extends Node
## Composition root: ASCII screen -> 3D game -> HUD / menus / input.

const AsciiScreen := preload("res://scripts/render/ascii_screen.gd")
const GameScene := preload("res://scenes/game.tscn")
const Hud := preload("res://scripts/ui/hud.gd")
const Menus := preload("res://scripts/ui/menus.gd")
const InputController := preload("res://scripts/ui/input_controller.gd")
const UI := preload("res://scripts/ui/ui_kit.gd")

var screen: Node
var game: Node3D
var hud: Control
var menus: Control
var controls: Node

func _ready() -> void:
	get_tree().set_auto_accept_quit(true)
	get_tree().set_quit_on_go_back(false)
	screen = AsciiScreen.new()
	add_child(screen)
	game = GameScene.instantiate()
	game.screen = screen
	screen.scene_viewport.add_child(game)

	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UI.theme()
	layer.add_child(root)
	controls = InputController.new()
	hud = Hud.new()
	menus = Menus.new()
	root.add_child(hud)
	root.add_child(menus)
	add_child(controls)
	controls.setup(game, menus)
	hud.setup(game, screen, controls)
	menus.setup(game, screen, controls, hud)
	menus.show_main()

func _notification(what: int) -> void:
	# Android back button, and auto pause when the app loses focus
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if menus.current == "main":
			get_tree().quit()
		elif menus.current == "" or menus.current == "pause":
			menus.toggle_pause()
		elif menus.current in ["characters", "upgrades", "stats", "settings_main"]:
			menus.show_main()
		elif menus.current == "planets":
			menus.show_characters()
	elif what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if menus and menus.current == "" and game.state == game.State.PLAYING:
			menus.show_pause()
