extends SceneTree
## Renders key scenes to PNG:  godot --path godot -s res://tests/screenshot.gd -- <out_dir>
var frame := 0
var main: Node
var out := "/tmp/shots"

func _shot(name: String) -> void:
	root.get_texture().get_image().save_png("%s/%s.png" % [out, name])

func _sim(seconds: float) -> void:
	var g = main.game
	for i in int(seconds * 30):
		if g.state == g.State.CHOOSING:
			main.menus.close()
			g.choose_card(0)
		var a: float = g.time * 0.55
		g.player.move_input = Vector2(cos(a), sin(a))
		g.step(1.0 / 30.0)

func _process(_d: float) -> bool:
	frame += 1
	if OS.get_cmdline_user_args().size() > 0:
		out = OS.get_cmdline_user_args()[0]
	if frame == 1:
		DirAccess.make_dir_recursive_absolute(out)
		root.get_node("Save").persistence_enabled = false
		root.get_node("Save").data = root.get_node("Save")._defaults()
		main = load("res://scenes/main.tscn").instantiate()
		root.add_child(main)
	var scenes := {
		30: func(): _shot("menu"); main.menus.start("verdant"); main.game.player.godmode = true; _sim(45.0),
		45: func(): _shot("verdant"); main.game.add_xp(main.game.xp_needed),
		70: func(): _shot("levelup"); main.menus.close(); main.game.choose_card(0); main.menus.start("mars"); main.game.player.godmode = true; _sim(50.0),
		85: func(): _shot("mars"); main.menus.start("xeno"); main.game.player.godmode = true; _sim(20.0); main.game.time = 419.9; _sim(7.0),
		100: func(): _shot("xeno_boss"); main.menus.show_pause(),
		120: func(): _shot("pause"); main.menus.close(); main.menus.show_main(); main.menus.show_characters(),
		140: func(): _shot("characters"),
	}
	if scenes.has(frame):
		scenes[frame].call()
	return frame > 141
