class_name TrainController
extends Node3D
signal changed
@export var config: TrainConfig
var throttle: int = 0
var brake: int = 0 # 0 released, 1 gentle, 2 firm
var brake_effort: float = 0.0 # builds up gradually, like air pressure
var emergency: bool = false
var speed: float = 0.0
var distance: float = 0.0
var elapsed: float = 0.0
var active: bool = false

func _ready() -> void:
	if config == null:
		config = TrainConfig.new()

func set_notch(value: int) -> void:
	throttle = clampi(value, 0, 5)
	changed.emit()

func set_brake(value: int) -> void:
	brake = clampi(value, 0, 2)
	if brake > 0:
		throttle = 0
	changed.emit()

func toggle_emergency() -> void:
	if emergency and speed > 0.1:
		return
	emergency = not emergency
	if emergency:
		throttle = 0
	changed.emit()

func integrate(delta: float) -> void:
	if not active:
		return
	var force: float = config.traction_acceleration * throttle / 5.0
	var wanted: float = 0.0
	if emergency:
		wanted = config.emergency_braking
	elif brake > 0:
		wanted = config.gentle_braking if brake == 1 else config.firm_braking
	brake_effort = move_toward(brake_effort, wanted, (1.4 if wanted > brake_effort else 2.5) * delta)
	if wanted > 0.0:
		force = 0.0
	force -= brake_effort
	if speed > 0.0:
		force -= config.rolling_resistance + config.speed_drag * speed
	speed = clampf(speed + force * delta, 0.0, config.maximum_speed)
	distance += speed * delta
	elapsed += delta

func stopping_distance(brake_level: int = 2) -> float:
	var deceleration: float = config.firm_braking if brake_level == 2 else config.gentle_braking
	return speed * speed / (2.0 * deceleration)

func reset() -> void:
	throttle = 0
	brake = 0
	emergency = false
	brake_effort = 0.0
	speed = 0.0
	distance = 0.0
	elapsed = 0.0
	active = false
	changed.emit()
