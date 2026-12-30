class_name CabView
extends Control
## Driver's cab frame, desk and analogue speedometer drawn over the 3D view.

var speed_kmh: float = 0.0
var limit_kmh: int = 90
var notch: int = 0
var brake_level: int = 0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	var frame := Color("23282b")
	var desk_top: float = h * (0.56 if h < 500.0 else 0.66)
	draw_colored_polygon(PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, h * 0.06), Vector2(w * 0.5, h * 0.035), Vector2(0, h * 0.06)]), frame)
	for flip in [false, true]:
		var points := PackedVector2Array([Vector2(0, 0), Vector2(w * 0.075, h * 0.05), Vector2(w * 0.03, desk_top), Vector2(0, desk_top)])
		if flip:
			for i in range(points.size()):
				points[i].x = w - points[i].x
		draw_colored_polygon(points, frame)
	draw_colored_polygon(PackedVector2Array([Vector2(0, desk_top), Vector2(w * 0.3, desk_top - h * 0.035), Vector2(w * 0.7, desk_top - h * 0.035), Vector2(w, desk_top), Vector2(w, h), Vector2(0, h)]), Color("3a4448"))
	draw_line(Vector2(0, desk_top + 6), Vector2(w, desk_top + 6), Color("5d696e"), 3.0)
	var radius: float = minf(h * 0.1, w * 0.17)
	var centre := Vector2(w * 0.5, desk_top + radius * 1.05)
	draw_circle(centre, radius * 1.08, Color("15191b"))
	draw_circle(centre, radius, Color("e9e6da"))
	var font: Font = ThemeDB.fallback_font
	for value in range(0, 121, 10):
		var angle: float = PI * 0.75 + PI * 1.5 * value / 120.0
		var direction := Vector2.from_angle(angle)
		var color: Color = Color("c3251d") if value > limit_kmh else Color("1d2224")
		draw_line(centre + direction * radius * 0.82, centre + direction * radius * 0.96, color, 3.0 if value % 20 == 0 else 1.5)
		if value % 20 == 0:
			var text: String = str(value)
			var fs: int = maxi(9, int(radius * 0.14))
			var text_size: Vector2 = font.get_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1, fs)
			draw_string(font, centre + direction * radius * 0.65 - Vector2(text_size.x / 2.0, -fs * 0.35), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, color)
	var needle := Vector2.from_angle(PI * 0.75 + PI * 1.5 * clampf(speed_kmh, 0.0, 120.0) / 120.0)
	draw_line(centre - needle * radius * 0.15, centre + needle * radius * 0.82, Color("d8321f"), 4.0, true)
	draw_circle(centre, radius * 0.09, Color("15191b"))
	# Throttle and brake lamps either side of the dial.
	var lamp: float = radius * 0.13
	for i in range(5):
		var p := Vector2(centre.x - radius * 1.5, centre.y + radius * 0.5 - i * lamp * 2.2)
		draw_circle(p, lamp, Color("54e06a") if i < notch else Color("20352a"))
	for i in range(2):
		var p := Vector2(centre.x + radius * 1.5, centre.y + radius * 0.5 - i * lamp * 2.6)
		draw_circle(p, lamp * 1.2, Color("ff5340") if i < brake_level else Color("3c2320"))
