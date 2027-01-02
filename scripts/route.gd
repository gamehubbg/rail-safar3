class_name Route
extends RefCounted
## Route, levels, stations, signals and scoring. No scene code, so it can be unit tested.

# branch: -1 served by both routes, 0 main line, 1 hill line. express: the express stops here.
const ALL_STATIONS: Array = [
	{"name": "RAMPUR", "at": 0.0, "branch": -1, "express": true},
	{"name": "SITAPUR", "at": 1400.0, "branch": -1, "express": false},
	{"name": "DEVGARH", "at": 3200.0, "branch": -1, "express": true},
	{"name": "CHANDAN NAGAR", "at": 4800.0, "branch": -1, "express": false},
	{"name": "NADIPUR", "at": 7000.0, "branch": 0, "express": true},
	{"name": "PAHADPUR", "at": 7000.0, "branch": 1, "express": true},
	{"name": "SHIVNAGAR", "at": 8800.0, "branch": -1, "express": false},
	{"name": "MAHANAGAR", "at": 10400.0, "branch": -1, "express": true},
]
const LEVELS: Array = [
	{"name": "PASSENGER", "config": "res://resources/default_train.tres", "limit": 90, "bridge": 50, "hill": 60},
	{"name": "EXPRESS", "config": "res://resources/express_train.tres", "limit": 120, "bridge": 60, "hill": 70},
	{"name": "MAALGAADI", "config": "res://resources/goods_train.tres", "limit": 70, "bridge": 40, "hill": 45},
]
# Junction: the hill line leaves the main line, runs beside it and joins again.
const JUNCTION: float = 5500.0
const DIVERGED: float = 5900.0
const CONVERGE: float = 7900.0
const MERGED: float = 8300.0
const BRANCH_X: float = -32.0
const HILL_BONUS: int = 50
# The second line runs beside ours for the whole route; a third line has a local train.
const UP_LINE_X: float = 6.5
const LOCAL_LINE_X: float = 12.5
const LOCAL_FROM: float = 1700.0
const LOCAL_TO: float = 4500.0

# Block signals. A "stop" signal turns red when the train comes within sight of it.
const SIGNALS: Array = [
	{"at": 750.0, "stop": true},
	{"at": 2050.0, "stop": false},
	{"at": 2900.0, "stop": true},
	{"at": 4100.0, "stop": true},
	{"at": 8500.0, "stop": false},
	{"at": 9600.0, "stop": true},
]
const YELLOW_SECONDS: float = 8.0
const RED_PENALTY: int = 50
const CROSSINGS: Array = [1000.0, 3750.0, 9300.0]
const HORN_ZONE: float = 500.0
const HORN_POINTS: int = 25
const HORN_PENALTY: int = 15
const BRIDGE_START: float = 2250.0
const BRIDGE_END: float = 2400.0
const STOP_WINDOW: float = 50.0
const BOARDING_SECONDS: float = 6.0

static func length() -> float:
	return ALL_STATIONS[-1]["at"]

## The stations a given train calls at on a given route, in order.
static func stops(level: int, branch: int) -> Array:
	var result: Array = []
	for station in ALL_STATIONS:
		if station["branch"] != -1 and station["branch"] != branch:
			continue
		if level == 1 and not station["express"]:
			continue
		result.append(station)
	return result

## Sideways position of a route at distance d.
static func lateral(d: float, branch: int) -> float:
	if branch != 1:
		return 0.0
	return BRANCH_X * (smoothstep(JUNCTION, DIVERGED, d) - smoothstep(CONVERGE, MERGED, d))

static func speed_limit(distance: float, level: int = 0, branch: int = 0, train_length: float = 100.0) -> int:
	var info: Dictionary = LEVELS[level]
	# A restriction applies until the whole train has cleared it.
	if distance > BRIDGE_START and distance < BRIDGE_END + train_length:
		return info["bridge"]
	if branch == 1 and distance > JUNCTION and distance < MERGED + train_length:
		return info["hill"]
	return info["limit"]

static func max_score(level: int = 0, branch: int = 0) -> int:
	var bonus: int = HILL_BONUS if branch == 1 else 0
	return (stops(level, branch).size() - 1) * 100 + CROSSINGS.size() * HORN_POINTS + Obstacles.PER_JOURNEY * Obstacles.CLEAR_POINTS + bonus

static func stop_points(error_metres: float) -> int:
	var e: float = absf(error_metres)
	if e <= 3.0:
		return 100
	if e <= 10.0:
		return 75
	if e <= 25.0:
		return 50
	if e <= STOP_WINDOW:
		return 25
	return 0
