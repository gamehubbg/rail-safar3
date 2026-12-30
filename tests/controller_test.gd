extends SceneTree
func _init() -> void:
	var train = load("res://scripts/train_controller.gd").new()
	train.config = load("res://resources/default_train.tres")
	root.add_child(train)
	train.active = true
	train.set_notch(12)
	assert(train.throttle == 5, "Throttle must clamp at five")
	train.set_notch(-2)
	assert(train.throttle == 0, "Throttle cannot be negative")
	train.set_notch(5)
	for i in range(3600):
		train.integrate(1.0 / 60.0)
	assert(train.speed > 20.0 and train.speed < 23.0, "Heavy train should reach roughly 78 km/h after 60s")
	var speed_before: float = train.speed
	var distance_before: float = train.distance
	train.set_brake(1)
	assert(train.throttle == 0)
	for i in range(600):
		train.integrate(1.0 / 60.0)
	assert(train.speed < speed_before and train.speed > 0)
	assert(train.distance > distance_before)
	var gentle_speed: float = train.speed
	train.set_brake(2)
	for i in range(600):
		train.integrate(1.0 / 60.0)
	assert(gentle_speed - train.speed > 6.4, "Firm brake must decelerate more strongly")
	train.toggle_emergency()
	assert(train.emergency)
	train.toggle_emergency()
	assert(train.emergency, "Cannot release emergency while moving")
	for i in range(3600):
		train.integrate(1.0 / 60.0)
	assert(train.speed == 0.0)
	train.toggle_emergency()
	assert(not train.emergency)
	var stopped_distance: float = train.distance
	train.active = false
	train.integrate(10.0)
	assert(train.distance == stopped_distance)
	train.reset()
	assert(train.distance == 0 and train.speed == 0 and train.throttle == 0)
	print("PASS: throttle bounds, heavy acceleration, gentle/firm brake, emergency latch, no reverse, pause and reset")
	quit(0)
