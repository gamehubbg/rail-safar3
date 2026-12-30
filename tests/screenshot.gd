extends SceneTree
## Saves one PNG per viewpoint: godot -s tests/screenshot.gd -- /output/dir
var game: Node
var frames: int = 0
var shot: int = 0
# [name, distance, camera, speed, show intro]
var shots: Array = [["intro", 0.0, 1, 0.0, true], ["front", 0.0, 1, 0.0, false], ["cab", 1250.0, 0, 15.0, false], ["chase", 700.0, 2, 20.0, false], ["bridge", 2300.0, 1, 12.0, false], ["side", 3195.0, 3, 0.0, false]]

func _init() -> void:
	game = load("res://main.tscn").instantiate()
	root.add_child(game)

func _process(_delta: float) -> bool:
	frames += 1
	if frames % 8 == 1:
		game.set_physics_process(false)
		var s: Array = shots[shot]
		game.train.distance = s[1]
		game.train.speed = s[3]
		game.camera_mode = s[2]
		game.next_station = 1 if s[1] < 1400 else 2
		game.overlay.visible = s[4]
		game.model.position.z = -s[1]
		game.update_camera()
		game.update_hud()
	elif frames % 8 == 7:
		root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0] + "/" + shots[shot][0] + ".png")
		shot += 1
		if shot == shots.size():
			quit(0)
	return false
