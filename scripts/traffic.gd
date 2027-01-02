class_name Traffic
extends Node3D
## Other trains: oncoming ones on the second line and a local on the third.

const ONCOMING_SPEED: float = 18.0
const LOCAL_SPEED: float = 12.0

var trains: Array = [] # {"node", "cars", "d"}
var local: Dictionary = {}

func _ready() -> void:
	for kind in [0, 2]:
		trains.append(_make(kind))
	local = _make(1)
	reset(0.0)

func _make(kind: int) -> Dictionary:
	var node := Node3D.new()
	add_child(node)
	return {"node": node, "cars": TrainModel.build(node, kind), "d": 0.0}

func reset(player: float) -> void:
	trains[0]["d"] = player + 700.0
	trains[1]["d"] = player + 2300.0
	local["d"] = Route.LOCAL_FROM + 150.0
	place(player)

func step(delta: float, player: float) -> void:
	for i in range(trains.size()):
		trains[i]["d"] -= ONCOMING_SPEED * delta
		# Once it is well behind, send it round again from far ahead.
		if trains[i]["d"] < player - 450.0:
			trains[i]["d"] = player + 2400.0 + i * 500.0
	if player > Route.LOCAL_FROM - 100.0:
		local["d"] = minf(local["d"] + LOCAL_SPEED * delta, Route.LOCAL_TO)
	place(player)

## 0 when no other train is close, 1 when one is alongside. length is the player's train.
func nearness(player: float, length: float) -> float:
	var best: float = 0.0
	for i in range(trains.size()):
		var other: float = trains[i]["d"]
		var gap: float = maxf(0.0, maxf(other - player, player - length - other - TrainModel.length(trains[i]["cars"])))
		best = maxf(best, 1.0 - gap / 120.0)
	var tail: float = local["d"] - TrainModel.length(local["cars"])
	if local["node"].visible:
		var gap: float = maxf(0.0, maxf(tail - player, player - length - local["d"]))
		best = maxf(best, 0.6 * (1.0 - gap / 80.0))
	return best

## True once for each oncoming train as it comes close, so that it can whistle.
func approaching(player: float) -> bool:
	var result: bool = false
	for train in trains:
		var ahead: float = train["d"] - player
		if ahead > 0.0 and ahead < 220.0 and not train.get("whistled", false):
			train["whistled"] = true
			result = true
		elif ahead > 500.0:
			train["whistled"] = false
	return result

func place(player: float) -> void:
	for train in trains:
		var near: bool = absf(train["d"] - player) < 900.0
		train["node"].visible = near
		if near:
			# Facing the other way, so the coaches trail at larger distances.
			for car in train["cars"]:
				car[0].position = Vector3(Route.UP_LINE_X, 0, -(train["d"] + car[1]) - RailWorld.FRONT)
				car[0].rotation.y = PI
	var shown: bool = player > Route.LOCAL_FROM - 600.0 and player < Route.LOCAL_TO + 300.0
	local["node"].visible = shown
	if shown:
		for car in local["cars"]:
			car[0].position = Vector3(Route.LOCAL_LINE_X, 0, -(local["d"] - car[1]))
