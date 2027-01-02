class_name RouteMap
extends Control
## The whole route at a glance: stations, both lines, signals, gates and the train.

var stations: Array = []
var branch: int = 0
var distance: float = 0.0
var signals: Array = [] # [distance, colour]
var obstacle_at: float = -1.0
var names: bool = true

func _x(d: float) -> float:
	return 8.0 + (size.x - 16.0) * clampf(d / Route.length(), 0.0, 1.0)

## Height of a route on the map: the hill line loops above the main line.
func _y(d: float, which: int) -> float:
	var base: float = size.y - (18.0 if names else 7.0)
	var lift: float = 11.0 if names else 8.0
	if which != 1:
		return base
	return base - lift * (smoothstep(Route.JUNCTION, Route.DIVERGED, d) - smoothstep(Route.CONVERGE, Route.MERGED, d))

func _draw() -> void:
	var dim := Color("5b6b72")
	var done := Color("ffd766")
	for which in [1 - branch, branch]: # the chosen line is drawn on top
		var from: float = 0.0 if which == 0 else Route.JUNCTION
		var to: float = Route.length() if which == 0 else Route.MERGED
		var points := PackedVector2Array()
		var d: float = from
		while d < to:
			points.append(Vector2(_x(d), _y(d, which)))
			d += 100.0
		points.append(Vector2(_x(to), _y(to, which)))
		draw_polyline(points, Color("c9d6da") if which == branch else dim, 2.5)
	# Tunnel on the hill line.
	draw_line(Vector2(_x(Route.TUNNEL_FROM), _y(Route.TUNNEL_FROM, 1)), Vector2(_x(Route.TUNNEL_TO), _y(Route.TUNNEL_TO, 1)), Color("8a6a4a"), 7.0)
	for d in Route.CROSSINGS:
		var p := Vector2(_x(d), _y(d, 0))
		draw_line(p + Vector2(-3, -3), p + Vector2(3, 3), Color.WHITE, 1.2)
		draw_line(p + Vector2(-3, 3), p + Vector2(3, -3), Color.WHITE, 1.2)
	for entry in signals:
		draw_circle(Vector2(_x(entry[0]), _y(entry[0], branch) - 6.0), 2.5, entry[1])
	var font: Font = ThemeDB.fallback_font
	for station in stations:
		var at: float = station["at"]
		var p := Vector2(_x(at), _y(at, branch))
		draw_circle(p, 4.0, done if at <= distance + Route.STOP_WINDOW else Color.WHITE)
		if names:
			var text: String = station["name"].substr(0, 6)
			var width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
			draw_string(font, Vector2(clampf(p.x - width / 2.0, 0.0, size.x - width), size.y - 2.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("e8eef0"))
	if obstacle_at >= 0.0:
		var p := Vector2(_x(obstacle_at), _y(obstacle_at, branch))
		draw_colored_polygon(PackedVector2Array([p + Vector2(0, -8), p + Vector2(6, 3), p + Vector2(-6, 3)]), Color("ff8a2a"))
	var me := Vector2(_x(distance), _y(distance, branch))
	draw_circle(me, 5.5, Color("ff3b2f"))
	draw_circle(me, 2.0, Color.WHITE)
