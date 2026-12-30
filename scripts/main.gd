extends Node3D
const CAMERAS: int = 4

var train: TrainController
var model: Node3D
var camera: Camera3D
var sound: RailSound
var camera_mode: int = 1
var canvas_layer: CanvasLayer
var cab: CabView
var hud: Label
var station_label: Label
var message: Label
var progress: ProgressBar
var pause_button: Button
var emergency_button: Button
var overlay: PanelContainer
var overlay_title: Label
var overlay_text: Label
var start_button: Button
var compact: bool = false
var short_screen: bool = false
var pending_resize: bool = false
var brake_touch: int = 0
var telemetry_timer: float = 0.0
# Journey state.
var next_station: int = 1
var score: int = 0
var boarding: float = 0.0
var finished: bool = false
var overspeed_time: float = 0.0
var emergency_counted: bool = false
var notice: String = ""
var notice_time: float = 0.0

func _ready() -> void:
	get_window().content_scale_size = Vector2i.ZERO
	get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	RailWorld.build(self)
	train = TrainController.new()
	train.config = load("res://resources/default_train.tres")
	add_child(train)
	model = Node3D.new()
	add_child(model)
	TrainModel.build(model)
	camera = Camera3D.new()
	camera.far = 800
	camera.current = true
	add_child(camera)
	sound = RailSound.new()
	add_child(sound)
	build_ui()
	update_camera()
	get_viewport().size_changed.connect(queue_ui_resize)

func queue_ui_resize() -> void:
	if pending_resize:
		return
	pending_resize = true
	call_deferred("resize_ui")

func resize_ui() -> void:
	pending_resize = false
	var was_open: bool = overlay.visible
	var title: String = overlay_title.text
	var text: String = overlay_text.text
	var action: String = start_button.text
	var paused: String = pause_button.text
	canvas_layer.queue_free()
	build_ui()
	overlay.visible = was_open
	overlay_title.text = title
	overlay_text.text = text
	start_button.text = action
	pause_button.text = paused

func button(text: String, callback: Callable, parent: Node) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 13 if compact else 16)
	b.custom_minimum_size = Vector2(0, 46 if short_screen else (56 if compact else 60))
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_stylebox_override("normal", panel_style(Color(0.05, 0.12, 0.15, 0.78), 8))
	b.add_theme_stylebox_override("hover", panel_style(Color(0.10, 0.23, 0.28, 0.9), 8))
	b.add_theme_stylebox_override("pressed", panel_style(Color(0.85, 0.55, 0.10, 0.95), 8))
	b.pressed.connect(callback)
	parent.add_child(b)
	return b

func panel_style(color: Color = Color(0.04, 0.10, 0.13, 0.82), pad: int = 14) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(12)
	style.content_margin_left = pad
	style.content_margin_right = pad
	style.content_margin_top = pad * 0.6
	style.content_margin_bottom = pad * 0.6
	return style

func label(parent: Node, size_px: int, color: Color = Color.WHITE) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)
	return l

func build_ui() -> void:
	var view: Vector2 = get_viewport().get_visible_rect().size
	compact = view.x < 750
	short_screen = view.y < 500
	canvas_layer = CanvasLayer.new()
	add_child(canvas_layer)
	cab = CabView.new()
	canvas_layer.add_child(cab)
	var ui_root := Control.new()
	ui_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas_layer.add_child(ui_root)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 8 if short_screen or compact else 16)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.add_child(margin)
	var layout := VBoxContainer.new()
	layout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout.add_theme_constant_override("separation", 8)
	margin.add_child(layout)
	var top: Container = VBoxContainer.new() if compact else HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout.add_child(top)
	var info := PanelContainer.new()
	info.add_theme_stylebox_override("panel", panel_style())
	top.add_child(info)
	hud = label(info, 14 if short_screen else (16 if compact else 20))
	var journey := PanelContainer.new()
	journey.add_theme_stylebox_override("panel", panel_style())
	journey.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(journey)
	var column := VBoxContainer.new()
	journey.add_child(column)
	station_label = label(column, 14 if short_screen or compact else 20, Color("ffd766"))
	station_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	progress = ProgressBar.new()
	progress.max_value = Route.length()
	progress.show_percentage = false
	progress.custom_minimum_size = Vector2(0, 8)
	column.add_child(progress)
	var toolbar := HBoxContainer.new()
	top.add_child(toolbar)
	button("CAMERA [C]", cycle_camera, toolbar)
	button("HORN [H]", func(): sound.horn.play(), toolbar)
	pause_button = button("PAUSE [P]", toggle_pause, toolbar)
	message = label(layout, 15 if compact or short_screen else 24, Color("fff2c2"))
	message.add_theme_color_override("font_outline_color", Color.BLACK)
	message.add_theme_constant_override("outline_size", 6)
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout.add_child(spacer)
	var controls := GridContainer.new()
	controls.columns = 3 if compact else 6
	controls.add_theme_constant_override("h_separation", 8)
	controls.add_theme_constant_override("v_separation", 8)
	layout.add_child(controls)
	button("THROTTLE -\n[S]", func(): set_throttle(train.throttle - 1), controls)
	button("THROTTLE +\n[W]", func(): set_throttle(train.throttle + 1), controls)
	var gentle := button("BRAKE (HOLD)\n[Space]", func(): pass, controls)
	gentle.button_down.connect(func(): brake_touch = 1; train.set_brake(1))
	gentle.button_up.connect(func(): brake_touch = 0; train.set_brake(0))
	var firm := button("TEZ BRAKE (HOLD)\n[Shift+Space]", func(): pass, controls)
	firm.button_down.connect(func(): brake_touch = 2; train.set_brake(2))
	firm.button_up.connect(func(): brake_touch = 0; train.set_brake(0))
	emergency_button = button("EMERGENCY\n[E]", toggle_emergency, controls)
	button("RESET", reset_game, controls)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.add_child(center)
	overlay = PanelContainer.new()
	overlay.add_theme_stylebox_override("panel", panel_style(Color(0.04, 0.10, 0.13, 0.95), 22))
	center.add_child(overlay)
	overlay.custom_minimum_size.x = minf(600, view.x - 24)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8 if short_screen else 18)
	overlay.add_child(box)
	overlay_title = label(box, 20 if short_screen else (25 if compact else 34), Color("ffd766"))
	overlay_text = label(box, 13 if short_screen else (15 if compact else 18))
	overlay_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	start_button = button("SAFAR SHURU KAREIN", start_journey, box)
	show_intro()

func show_intro() -> void:
	overlay_title.text = "RAIL SAFAR\nRampur se Chandan Nagar"
	overlay_text.text = "Har station par engine ko laal STOP board par rokiye. Jitna sateek, utne zyada points.\nBoard se pehle 500 m, 250 m, 100 m ke nishaan milenge.\nPul par speed 50 km/h se kam rakhiye.\n\nW/S: throttle  |  Space: brake  |  Shift+Space: tez brake\nH: horn  |  C: camera  |  P: pause  |  E: emergency"
	start_button.text = "SAFAR SHURU KAREIN"

func start_journey() -> void:
	if finished:
		reset_game()
	overlay.hide()
	train.active = true

func say(text: String, seconds: float = 4.0) -> void:
	notice = text
	notice_time = seconds

func set_throttle(value: int) -> void:
	if not train.active or train.emergency:
		return
	if boarding > 0.0 and value > 0:
		say("Yatri chadh rahe hain, %d second rukiye" % ceili(boarding), 2.0)
		return
	train.set_notch(value)

func toggle_emergency() -> void:
	if not train.active:
		return
	train.toggle_emergency()

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_W: set_throttle(train.throttle + 1)
			KEY_S: set_throttle(train.throttle - 1)
			KEY_E: toggle_emergency()
			KEY_C: cycle_camera()
			KEY_H: sound.horn.play()
			KEY_P: toggle_pause()

func _physics_process(delta: float) -> void:
	if train.active and Input.is_physical_key_pressed(KEY_SPACE):
		train.set_brake(2 if Input.is_physical_key_pressed(KEY_SHIFT) else 1)
	elif brake_touch == 0 and train.brake > 0:
		train.set_brake(0)
	train.integrate(delta)
	if train.active:
		update_journey(delta)
	sound.update(train, delta)
	model.position.z = -train.distance
	update_camera()
	update_hud()
	telemetry_timer += delta
	if OS.has_feature("web") and telemetry_timer > 0.25:
		telemetry_timer = 0.0
		var status: Dictionary = {"speed": train.speed, "distance": train.distance, "throttle": train.throttle, "brake": train.brake, "active": train.active, "camera": camera_mode, "score": score, "next": next_station, "fps": Engine.get_frames_per_second()}
		JavaScriptBridge.eval("window.railSafarState=" + JSON.stringify(status))

func update_journey(delta: float) -> void:
	notice_time = maxf(0.0, notice_time - delta)
	if boarding > 0.0:
		boarding = maxf(0.0, boarding - delta)
		if boarding == 0.0:
			sound.chime.play()
			say("Signal hara hai, chaliye!")
	# Overspeed costs 5 points for every 3 seconds.
	if train.speed * 3.6 > Route.speed_limit(train.distance) + 2:
		overspeed_time += delta
		if overspeed_time >= 3.0:
			overspeed_time = 0.0
			score = maxi(0, score - 5)
	else:
		overspeed_time = 0.0
	if train.emergency and not emergency_counted:
		emergency_counted = true
		score = maxi(0, score - 20)
		say("Emergency brake: -20 points")
	elif not train.emergency:
		emergency_counted = false
	if next_station >= Route.STATIONS.size():
		return
	var station: Dictionary = Route.STATIONS[next_station]
	var error: float = train.distance - station["at"]
	if train.speed == 0.0 and train.throttle == 0 and absf(error) <= Route.STOP_WINDOW:
		arrive(error)
	elif error > Route.STOP_WINDOW:
		say("%s chhoot gaya! 0 points" % station["name"])
		advance()

func arrive(error: float) -> void:
	var points: int = Route.stop_points(error)
	score += points
	var verdict: String = "Ekdum sateek!" if points == 100 else ("Bahut badhiya!" if points == 75 else "Theek hai")
	var side: String = "aage" if error > 0 else "peechhe"
	say("%s: %s  +%d  (%.1f m %s)" % [Route.STATIONS[next_station]["name"], verdict, points, absf(error), side], 6.0)
	sound.chime.play()
	boarding = Route.BOARDING_SECONDS
	advance()

func advance() -> void:
	next_station += 1
	if next_station >= Route.STATIONS.size():
		finish()

func finish() -> void:
	finished = true
	boarding = 0.0
	train.active = false
	train.speed = 0.0
	var best: int = (Route.STATIONS.size() - 1) * 100
	overlay_title.text = "SAFAR POORA!"
	overlay_text.text = "%s\n\nAapka score: %d / %d\nSamay: %02d:%02d" % [notice, score, best, int(train.elapsed) / 60, int(train.elapsed) % 60]
	start_button.text = "DOBARA KHELEIN"
	overlay.show()

func update_hud() -> void:
	var kmh: int = roundi(train.speed * 3.6)
	var limit: int = Route.speed_limit(train.distance)
	var brake_name: String = "EMERGENCY" if train.emergency else ["-", "Brake", "Tez"][train.brake]
	hud.text = "%d km/h   (limit %d)\nNotch %d/5  |  %s\nScore %d  |  %02d:%02d" % [kmh, limit, train.throttle, brake_name, score, int(train.elapsed) / 60, int(train.elapsed) % 60]
	hud.add_theme_color_override("font_color", Color("ff8370") if kmh > limit + 2 else Color.WHITE)
	progress.value = train.distance
	var hint: String = ""
	if next_station < Route.STATIONS.size():
		var station: Dictionary = Route.STATIONS[next_station]
		var left: float = station["at"] - train.distance
		station_label.text = "Agla station: %s  |  %s" % [station["name"], ("%.0f m" % left) if absf(left) > 20.0 else ("%.1f m" % left)]
		if kmh > limit + 2:
			hint = "Speed zyada hai! Brake lagaiye"
		elif train.speed > 1.0 and left < train.stopping_distance(1) + 40.0 and left > 0.0:
			hint = "Ab brake lagaiye!"
		elif train.speed < 1.0 and train.throttle == 0 and left < 200.0 and left > Route.STOP_WINDOW:
			hint = "Thoda aur aage: ek notch de kar dheere chaliye"
		elif train.distance < Route.BRIDGE_START and train.distance > Route.BRIDGE_START - 350.0:
			hint = "Aage pul hai: speed %d se kam karein" % Route.BRIDGE_LIMIT
	message.text = notice if notice_time > 0.0 else hint
	emergency_button.text = "RELEASE [E]\nrukne ke baad" if train.emergency else "EMERGENCY\n[E]"
	cab.visible = camera_mode == 0
	if cab.visible:
		cab.speed_kmh = train.speed * 3.6
		cab.limit_kmh = limit
		cab.notch = train.throttle
		cab.brake_level = 2 if train.emergency else train.brake
		cab.queue_redraw()

func update_camera() -> void:
	var z: float = -train.distance
	model.visible = camera_mode != 0
	camera.fov = 68.0
	match camera_mode:
		0: # Driver's cab
			camera.position = Vector3(0, 3.7, z - 6.2)
			camera.look_at(Vector3(0, 2.6, z - 50))
		1: # Front three-quarter
			camera.position = Vector3(8.5, 5.0, z - 20)
			camera.look_at(Vector3(-1.0, 2.2, z + 3))
		2: # High chase from behind
			camera.position = Vector3(7, 11, z + 34)
			camera.look_at(Vector3(0, 2, z - 6))
		3: # Side view
			camera.position = Vector3(14, 4.2, z + 10)
			camera.look_at(Vector3(0, 2.5, z + 10))

func cycle_camera() -> void:
	camera_mode = (camera_mode + 1) % CAMERAS

func toggle_pause() -> void:
	if overlay.visible:
		return
	train.active = not train.active
	pause_button.text = "PAUSE [P]" if train.active else "RESUME [P]"
	if not train.active:
		train.set_brake(0)
		brake_touch = 0

func reset_game() -> void:
	train.reset()
	next_station = 1
	score = 0
	boarding = 0.0
	finished = false
	overspeed_time = 0.0
	emergency_counted = false
	notice = ""
	notice_time = 0.0
	brake_touch = 0
	pause_button.text = "PAUSE [P]"
	show_intro()
	overlay.show()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_instance_valid(train):
		brake_touch = 0
		train.set_brake(0)
		if train.active:
			train.active = false
			if is_instance_valid(pause_button):
				pause_button.text = "RESUME [P]"
