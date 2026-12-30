extends SceneTree
## Silhouette check: every creature beside the astronaut.
var frame := 0
var main: Node

func _process(_d: float) -> bool:
	frame += 1
	var out: String = OS.get_cmdline_user_args()[0]
	if frame == 1:
		root.get_node("Save").persistence_enabled = false
		main = load("res://scenes/main.tscn").instantiate()
		root.add_child(main)
	if frame == 5:
		main.menus.close()
		var g = main.game
		g.set_process(false)
		g.enemies.reset(g.planet, g.species)
		var yaw: float = g.camera.yaw
		var ids: Array = Array(g.planet.roster)
		for i in ids.size():
			g.enemies.spawn(g.species[ids[i]], Vector3((i - 2) * 2.4, 0, -3.0).rotated(Vector3.UP, yaw)).dir = Vector3(sin(yaw + 0.6), 0, cos(yaw + 0.6))
		g.enemies.spawn(g.species.boss_thornmother, Vector3(5.5, 0, 1.0).rotated(Vector3.UP, yaw)).dir = Vector3(sin(yaw - 0.5), 0, cos(yaw - 0.5))
		g.enemies.render()
		g.player.model.rotation.y = yaw + 0.5
		g.camera.target_distance = 12.0
		g.camera.snap(Vector3.ZERO)
		g._update_cutout()
	if frame == 20:
		root.get_texture().get_image().save_png(out)
		return true
	return false
