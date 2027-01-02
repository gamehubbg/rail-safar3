extends SceneTree
## Drives the real main scene through all stations.
var game: Node
var frames: int = 0

func _init() -> void:
	game = load("res://main.tscn").instantiate()
	root.add_child(game)

func _process(_delta: float) -> bool:
	frames += 1
	if frames < 3:
		return false
	assert(Route.stop_points(0) == 100 and Route.stop_points(-8) == 75 and Route.stop_points(20) == 50 and Route.stop_points(49) == 25 and Route.stop_points(51) == 0)
	assert(Route.speed_limit(100) == 90 and Route.speed_limit(2300) == 50 and Route.speed_limit(6500, 0, 1) == 60)
	assert(Route.stops(0, 0).size() == 7 and Route.stops(1, 1)[2]["name"] == "PAHADPUR")
	game.set_physics_process(false)
	SaveData.path = "user://test_save.cfg"
	DirAccess.remove_absolute(SaveData.path)
	var train = game.train
	var step: float = 1.0 / 60.0
	# Every level, on both routes, with a driver that obeys signals and crossings.
	for level in range(Route.LEVELS.size()):
		for route in [0, 1]:
			game.reset_game()
			game.set_level(level)
			game.start_journey()
			_drive(route, step)
			var best: int = Route.max_score(level, route)
			print("%s route %d: score %d/%d, %.0f s" % [Route.LEVELS[level]["name"], route, game.score, best, train.elapsed])
			assert(game.finished and game.branch == route and game.score >= best - 100, "Journey did not go as expected")
	assert(SaveData.read("checkpoint", null) == null)
	# Running a red signal and skipping the horn both cost points.
	game.reset_game()
	game.set_level(0)
	game.start_journey()
	game.score = 200
	train.distance = Route.SIGNALS[0]["at"] + 1.0
	game.update_lineside(step)
	assert(game.score == 200 - Route.RED_PENALTY)
	train.distance = Route.CROSSINGS[0] + 1.0
	game.update_lineside(step)
	assert(game.score == 200 - Route.RED_PENALTY - Route.HORN_PENALTY)
	# The hill line bends, but is straight at its station, and the tunnel is only on it.
	assert(Route.lateral(6400.0, 1) < Route.BRANCH_X - 10.0 and Route.lateral(7000.0, 1) == Route.BRANCH_X and Route.lateral(6400.0, 0) == 0.0)
	assert(Route.in_tunnel(6400.0, 1) and not Route.in_tunnel(6400.0, 0))
	# Announcements: on the way in, on arrival, then the tea seller.
	game.reset_game()
	game.start_journey()
	game.announcer.spoken.clear()
	train.distance = 1000.0
	game.update_announcements(step)
	game.update_announcements(step)
	assert(game.announcer.spoken.size() == 1 and "सीतापुर" in game.announcer.spoken[0])
	train.distance = 1400.0
	game.update_journey(step)
	for i in range(60):
		game.update_announcements(step)
	assert(game.announcer.spoken.size() == 3 and "चाय" in game.announcer.spoken[2])
	# An obstacle left on the line stops the train and costs points; the horn clears a cow.
	game.reset_game()
	game.start_journey()
	game.obstacles.items = [{"at": 500.0, "kind": Obstacles.TRACTOR, "state": 0, "left": -1.0}, {"at": 900.0, "kind": Obstacles.COW, "state": 0, "left": -1.0}]
	game.score = 200
	train.speed = 20.0
	game.update_obstacles(step)
	train.distance = 496.0
	game.update_obstacles(step)
	assert(game.score == 200 - Obstacles.HIT_PENALTY and train.speed == 0.0)
	game.update_obstacles(step)
	game.sound_horn()
	for i in range(300):
		game.update_obstacles(step)
	assert(game.score == 200 - Obstacles.HIT_PENALTY + Obstacles.CLEAR_POINTS and game.obstacles.current().is_empty())
	# The junction locks once the train is on it.
	train.distance = Route.JUNCTION
	game.choose_branch(1)
	assert(game.branch == 0)
	# Checkpoints resume, including one written by the previous version of the game.
	SaveData.write("checkpoint", {"next": 2, "score": 120, "distance": 1400.0, "elapsed": 90.0})
	game.reset_game()
	assert(game.continue_button.visible)
	game.continue_journey()
	assert(game.next_station == 2 and game.score == 120 and train.distance == 1400.0 and game.next_signal() == 1 and train.active)
	SaveData.write("checkpoint", {"level": 2, "branch": 1, "next": 5, "score": 300, "distance": 7000.0, "elapsed": 500.0})
	game.reset_game()
	game.continue_journey()
	assert(game.level == 2 and game.stations[game.next_station]["name"] == "SHIVNAGAR")
	game.place_train(6500.0)
	assert(is_equal_approx(game.cars[0][0].position.x, Route.lateral(6500.0, 1)) and game.cars[0][0].position.x < Route.BRANCH_X)
	game.reset_game()
	DirAccess.remove_absolute(SaveData.path)
	assert(game.score == 0 and game.next_station == 1 and train.distance == 0 and not game.finished)
	print("PASS: all levels and routes, penalties, junction lock, saves and reset")
	quit(0)
	return true

func _drive(route: int, step: float) -> void:
	var train = game.train
	var total: int = 0
	while not game.finished and total < 150000:
		total += 1
		if game.boarding > 0.0:
			train.set_brake(0)
			game.update_journey(step)
			continue
		game.choose_branch(route)
		var target: Dictionary = game.stations[game.next_station]
		var left: float = target["at"] - train.distance
		var kmh: float = train.speed * 3.6
		var length: float = TrainModel.length(game.cars)
		var limit: int = Route.speed_limit(train.distance, game.level, route, length)
		# Slow down ahead of restrictions.
		for ahead in [150.0, 300.0, 450.0, 600.0]:
			limit = mini(limit, Route.speed_limit(train.distance + ahead, game.level, route, length))
		if game.crossing_hint() != "": # one blast per crossing
			game.sound_horn()
		var i: int = game.next_signal()
		if i >= 0 and game.aspect(i) == Lineside.RED:
			var gap: float = Route.SIGNALS[i]["at"] - train.distance - 30.0
			if gap < left:
				left = maxf(gap, 0.0)
		var block: Dictionary = game.obstacles.current()
		if not block.is_empty():
			if block["left"] < 0.0:
				game.sound_horn()
			left = minf(left, maxf(block["at"] - train.distance - 30.0, 0.0))
		if train.speed > 0.5 and left <= train.stopping_distance(1) * 0.95 + 0.5:
			train.set_brake(2 if left < train.stopping_distance(1) * 0.8 else 1)
		elif kmh > limit - 3:
			train.set_brake(1)
		elif left > 2.0:
			train.set_brake(0)
			game.set_throttle(5 if left > 60 else 1)
		else:
			train.set_brake(2)
		train.integrate(step)
		game.update_journey(step)
