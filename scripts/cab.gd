class_name CabView
extends Control
## Driver's cab: windscreen frame, wipers, desk, gauges, levers and a signal repeater.

var speed_kmh: float = 0.0
var limit_kmh: int = 90
var dial_max: int = 120
var notch: int = 0
var brake_level: int = 0
var brake_effort: float = 0.0 # 0..1
var signal_aspect: int = -1 # -1 none in sight, 0 red, 1 yellow, 2 green
var signal_metres: float = 0.0
var next_name: String = ""
var next_metres: float = 0.0
var horn_on: bool = false
var night: bool = false
var bottom_inset: float = 90.0 # space taken by the on-screen buttons

const METAL := Color("2a3034")
const EDGE := Color("6d7a80")

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _poly(points: Array, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array(points), color)

func _text(centre: Vector2, text: String, size_px: int, color: Color) -> void:
	var font: Font = ThemeDB.fallback_font
	var width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
	draw_string(font, centre + Vector2(-width / 2.0, size_px * 0.35), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, color)

func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	var desk: float = h * (0.52 if h < 500.0 else 0.60)
	# Roof, sun visor and sloped side pillars.
	_poly([Vector2(0, 0), Vector2(w, 0), Vector2(w, h * 0.07), Vector2(w * 0.5, h * 0.045), Vector2(0, h * 0.07)], METAL)
	_poly([Vector2(w * 0.07, h * 0.06), Vector2(w * 0.46, h * 0.047), Vector2(w * 0.45, h * 0.085), Vector2(w * 0.08, h * 0.1)], Color(0.05, 0.07, 0.08, 0.6))
	for side in [0.0, 1.0]:
		var m: float = 1.0 - side * 2.0
		var x0: float = side * w
		_poly([Vector2(x0, 0), Vector2(x0 + m * w * 0.085, h * 0.06), Vector2(x0 + m * w * 0.04, desk), Vector2(x0, desk)], METAL)
		draw_line(Vector2(x0 + m * w * 0.085, h * 0.06), Vector2(x0 + m * w * 0.04, desk), EDGE, 3.0)
	# Centre pillar and resting wipers.
	_poly([Vector2(w * 0.494, h * 0.046), Vector2(w * 0.506, h * 0.046), Vector2(w * 0.503, h * 0.1), Vector2(w * 0.497, h * 0.1)], METAL)
	for x in [0.27, 0.73]:
		var pivot := Vector2(w * x, desk - h * 0.02)
		var tip := pivot + Vector2(-w * 0.09, -h * 0.085)
		draw_line(pivot, tip, Color("111416"), 4.0, true)
		draw_line(tip + Vector2(-w * 0.03, h * 0.02), tip + Vector2(w * 0.035, -h * 0.022), Color("111416"), 6.0, true)
	# Desk: a raised lip, a sloped top and a front panel.
	_poly([Vector2(0, desk), Vector2(w * 0.28, desk - h * 0.045), Vector2(w * 0.72, desk - h * 0.045), Vector2(w, desk), Vector2(w, h), Vector2(0, h)], Color("3d484d"))
	_poly([Vector2(0, desk + h * 0.03), Vector2(w, desk + h * 0.03), Vector2(w, h), Vector2(0, h)], Color("303a3f"))
	draw_line(Vector2(0, desk), Vector2(w * 0.28, desk - h * 0.045), EDGE, 3.0, true)
	draw_line(Vector2(w * 0.28, desk - h * 0.045), Vector2(w * 0.72, desk - h * 0.045), EDGE, 3.0)
	draw_line(Vector2(w * 0.72, desk - h * 0.045), Vector2(w, desk), EDGE, 3.0, true)
	draw_line(Vector2(0, desk + h * 0.03), Vector2(w, desk + h * 0.03), Color("1c2326"), 4.0)
	# Instruments sit between the desk lip and the buttons.
	var room: float = maxf(60.0, h - bottom_inset - desk)
	var radius: float = minf(room * 0.47, w * 0.11)
	var cy: float = desk - h * 0.02 + radius * 1.1
	var fs: int = maxi(9, int(radius * 0.17))
	var speed_at := Vector2(w * 0.5, cy)
	_gauge(speed_at, radius, speed_kmh, dial_max, limit_kmh, "km/h")
	_gauge(Vector2(w * 0.5 - radius * 2.25, cy + radius * 0.12), radius * 0.72, 5.0 - brake_effort * 1.6, 8, 99, "BP kg")
	_gauge(Vector2(w * 0.5 + radius * 2.25, cy + radius * 0.12), radius * 0.72, notch * 160.0, 1000, 99999, "AMP")
	# Throttle lever on the left, brake handle on the right.
	_lever(Vector2(w * 0.5 - radius * 3.6, cy), radius, notch / 5.0, "NOTCH %d" % notch, Color("2f9e55"), fs)
	_lever(Vector2(w * 0.5 + radius * 3.6, cy), radius, brake_level / 2.0, ["CHHODA", "BRAKE", "TEZ"][brake_level], Color("c8372b"), fs)
	# Side panels, only where the screen is wide enough.
	if w * 0.5 - radius * 4.5 > radius * 1.7:
		_signal_box(Rect2(w * 0.5 - radius * 6.3, cy - radius * 0.85, radius * 1.8, radius * 1.7), fs)
		_route_box(Rect2(w * 0.5 + radius * 4.5, cy - radius * 0.85, radius * 2.4, radius * 1.7), fs)
	if night:
		draw_rect(Rect2(0, desk, w, h - desk), Color(0.0, 0.02, 0.06, 0.3))
		draw_circle(speed_at, radius * 1.3, Color(1.0, 0.75, 0.35, 0.08))

func _gauge(centre: Vector2, radius: float, value: float, top: int, red_from: int, unit: String) -> void:
	draw_circle(centre, radius * 1.13, EDGE)
	draw_circle(centre, radius * 1.06, Color("15191b"))
	draw_circle(centre, radius * 0.98, Color("e9e6da"))
	var fs: int = maxi(8, int(radius * 0.16))
	var majors: int = 7 if top == 140 else (6 if top == 120 else (4 if top == 8 else 5))
	for i in range(majors * 2 + 1):
		var at: float = top * i / (majors * 2.0)
		var direction := Vector2.from_angle(PI * 0.75 + PI * 1.5 * i / (majors * 2.0))
		var color: Color = Color("c3251d") if at > red_from else Color("1d2224")
		draw_line(centre + direction * radius * 0.8, centre + direction * radius * 0.94, color, 2.5 if i % 2 == 0 else 1.2, true)
		if i % 2 == 0:
			_text(centre + direction * radius * 0.62, str(int(at)), fs, color)
	_text(centre + Vector2(0, radius * 0.6), unit, fs, Color("4a5256"))
	var needle := Vector2.from_angle(PI * 0.75 + PI * 1.5 * clampf(value / top, 0.0, 1.0))
	draw_line(centre - needle * radius * 0.15, centre + needle * radius * 0.8, Color("d8321f"), 3.5, true)
	draw_circle(centre, radius * 0.09, Color("15191b"))

func _lever(at: Vector2, radius: float, amount: float, caption: String, color: Color, fs: int) -> void:
	var base := at + Vector2(0, radius * 0.55)
	draw_rect(Rect2(base + Vector2(-radius * 0.35, -radius * 0.1), Vector2(radius * 0.7, radius * 0.25)), Color("171c1f"))
	var knob := base + Vector2.from_angle(-PI / 2.0 + lerpf(-0.75, 0.75, amount)) * radius * 1.15
	draw_line(base, knob, Color("b9c2c6"), radius * 0.13, true)
	draw_circle(knob, radius * 0.22, color)
	draw_circle(knob + Vector2(-radius * 0.06, -radius * 0.06), radius * 0.07, color.lightened(0.5))
	_text(base + Vector2(0, radius * 0.38), caption, fs, Color("e8eef0"))

func _signal_box(box: Rect2, fs: int) -> void:
	draw_rect(box, Color("14181a"))
	draw_rect(box, EDGE, false, 2.0)
	var colours: Array = [Color("ff2a1f"), Color("ffc21a"), Color("2dff62")]
	var r: float = box.size.x * 0.12
	for i in range(3):
		var p := Vector2(box.position.x + box.size.x * (0.22 + i * 0.28), box.position.y + box.size.y * 0.38)
		draw_circle(p, r, colours[i] if i == signal_aspect else Color("2b3134"))
	_text(Vector2(box.get_center().x, box.position.y + box.size.y * 0.75), "SIGNAL %d m" % int(signal_metres) if signal_aspect >= 0 else "SIGNAL --", fs, Color("e8eef0"))

func _route_box(box: Rect2, fs: int) -> void:
	draw_rect(box, Color("0d2418"))
	draw_rect(box, EDGE, false, 2.0)
	var cx: float = box.get_center().x
	_text(Vector2(cx, box.position.y + box.size.y * 0.22), next_name, fs, Color("8dffb0"))
	_text(Vector2(cx, box.position.y + box.size.y * 0.5), "%d m" % int(next_metres), int(fs * 1.7), Color("8dffb0"))
	var lamp := Vector2(cx, box.position.y + box.size.y * 0.8)
	draw_circle(lamp, box.size.y * 0.09, Color("ffd23f") if horn_on else Color("3a3a2a"))
	_text(lamp + Vector2(box.size.x * 0.28, 0), "HORN", fs, Color("c8d2c8"))
