class_name Route
extends RefCounted
## Stations, speed limits and scoring. No scene code, so it can be unit tested.

const STATIONS: Array = [
	{"name": "RAMPUR", "at": 0.0},
	{"name": "SITAPUR", "at": 1400.0},
	{"name": "DEVGARH", "at": 3200.0},
	{"name": "CHANDAN NAGAR", "at": 4800.0},
]
const BRIDGE_START: float = 2250.0
const BRIDGE_END: float = 2400.0
const LINE_LIMIT: int = 90
const BRIDGE_LIMIT: int = 50
const STOP_WINDOW: float = 50.0
const BOARDING_SECONDS: float = 6.0

static func length() -> float:
	return STATIONS[-1]["at"]

static func speed_limit(distance: float) -> int:
	# The limit applies while any part of the train (about 100 m) is on the bridge.
	if distance > BRIDGE_START and distance < BRIDGE_END + 100.0:
		return BRIDGE_LIMIT
	return LINE_LIMIT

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
