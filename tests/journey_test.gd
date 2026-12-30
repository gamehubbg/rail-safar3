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
	assert(Route.speed_limit(100) == 90 and Route.speed_limit(2300) == 50)
	game.set_physics_process(false)
	game.start_journey()
	var train = game.train
	var step: float = 1.0 / 60.0
	for station in range(1, Route.STATIONS.size()):
		var guard: int = 0
		while game.next_station == station and guard < 60000:
			guard += 1
			var left: float = Route.STATIONS[station]["at"] - train.distance
			var kmh: float = train.speed * 3.6
			var limit: int = Route.speed_limit(train.distance)
			if Route.BRIDGE_START - train.distance > 0 and Route.BRIDGE_START - train.distance < 450:
				limit = Route.BRIDGE_LIMIT
			# A simple driver: brake for the stop board, respect the limit, creep the last metres.
			if train.speed > 0.5 and left <= train.stopping_distance(1) * 0.95 + 0.5:
				train.set_brake(1)
			elif kmh > limit - 3:
				train.set_brake(1)
			elif left > 2.0:
				train.set_brake(0)
				game.set_throttle(5 if left > 60 else 1)
			else:
				train.set_brake(2)
			train.integrate(step)
			game.update_journey(step)
		print("station %d reached, score %d, stopped %.1f m from board, t=%.0fs" % [station, game.score, train.distance - Route.STATIONS[station]["at"], train.elapsed])
		assert(game.next_station == station + 1, "Station was never reached")
		while game.boarding > 0:
			train.set_brake(0)
			game.update_journey(step)
	assert(game.finished and game.overlay.visible and game.score >= 150)
	game.reset_game()
	assert(game.score == 0 and game.next_station == 1 and train.distance == 0 and not game.finished)
	print("PASS: full journey, scoring and reset. score check ok")
	quit(0)
	return true
