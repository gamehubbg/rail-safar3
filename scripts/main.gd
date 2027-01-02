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
# Smooth motion: physics runs at 60 Hz, drawing at the screen's own rate.
var previous_distance: float = 0.0
var view_offset: Vector3
var view_target: Vector3
var view_mode: int = -1
# Signals, crossings, lighting and saving.
var lineside: Lineside
var headlight: SpotLight3D
var signal_wait: Array = []
var signal_done: Array = []
var horn_done: Array = []
var crossing_done: Array = []
var time_of_day: int = 0
var low_graphics: bool = false
var time_button: Button
var quality_button: Button
var continue_button: Button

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
	headlight = SpotLight3D.new()
	headlight.position = Vector3(0, 4.0, -8.0)
	headlight.rotation_degrees.x = -4.0
	headlight.spot_range = 180.0
	headlight.spot_angle = 24.0
	headlight.light_energy = 16.0
	headlight.spot_attenuation = 0.35
	headlight.light_color = Color("fff1cc")
	add_child(headlight)
	lineside = Lineside.new()
	add_child(lineside)
	reset_lineside()
	var phone: bool = OS.has_feature("web_android") or OS.has_feature("web_ios")
	low_graphics = SaveData.read("low_graphics", phone)
	time_of_day = clampi(SaveData.read("time_of_day", 0), 0, 2)
	camera_mode = clampi(SaveData.read("camera", 1), 0, CAMERAS - 1)
	if OS.has_feature("web"): # keep buttons finger-sized on high density screens
		get_window().content_scale_factor = clampf(DisplayServer.screen_get_scale(), 1.0, 3.0)
	camera = Camera3D.new()
	camera.far = 800
	camera.current = true
	add_child(camera)
	sound = RailSound.new()
	add_child(sound)
	build_ui()
	apply_settings()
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
	var can_continue: bool = continue_button.visible
	canvas_layer.queue_free()
	build_ui()
	overlay.visible = was_open
	overlay_title.text = title
	overlay_text.text = text
	start_button.text = action
	pause_button.text = paused
	continue_button.visible = can_continue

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
	var toolbar := GridContainer.new()
	toolbar.columns = 3 if compact else 5
	top.add_child(toolbar)
	button("CAMERA [C]", cycle_camera, toolbar)
	button("HORN [H]", sound_horn, toolbar)
	pause_button = button("PAUSE [P]", toggle_pause, toolbar)
	time_button = button("", cycle_time, toolbar)
	quality_button = button("", toggle_quality, toolbar)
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
	continue_button = button("", continue_journey, box)
	start_button = button("SAFAR SHURU KAREIN", start_journey, box)
	refresh_buttons()
	show_intro()

func show_intro() -> void:
	overlay_title.text = "RAIL SAFAR\nRampur se Chandan Nagar"
	overlay_text.text = "Har station par engine ko laal STOP board par rokiye. Jitna sateek, utne zyada points.\nBoard se pehle 500 m, 250 m, 100 m ke nishaan milenge.\nPul par speed 50 km/h se kam rakhiye.\nLaal signal par rukiye. Phatak se pehle horn bajaiye.\n\nW/S: throttle  |  Space: brake  |  Shift+Space: tez brake\nH: horn  |  C: camera  |  P: pause  |  E: emergency\nN: din/raat  |  G: graphics"
	var best: int = SaveData.read("best_score", 0)
	if best > 0:
		overlay_text.text += "\nAapka best score: %d / %d" % [best, Route.max_score()]
	var saved: Variant = SaveData.read("checkpoint", null)
	continue_button.visible = saved != null
	if saved != null:
		continue_button.text = "%s SE JAARI RAKHEIN" % Route.STATIONS[saved["next"] - 1]["name"]
	start_button.text = "SAFAR SHURU KAREIN"

func start_journey() -> void:
	if finished:
		reset_game()
	SaveData.write("checkpoint", null)
	overlay.hide()
	train.active = true

func continue_journey() -> void:
	var saved: Variant = SaveData.read("checkpoint", null)
	if saved == null:
		return
	train.reset()
	train.distance = saved["distance"]
	train.elapsed = saved["elapsed"]
	previous_distance = train.distance
	next_station = saved["next"]
	score = saved["score"]
	finished = false
	boarding = 0.0
	view_mode = -1
	reset_lineside()
	for i in range(Route.SIGNALS.size()):
		signal_done[i] = Route.SIGNALS[i]["at"] <= train.distance
	for i in range(Route.CROSSINGS.size()):
		crossing_done[i] = Route.CROSSINGS[i] <= train.distance
	overlay.hide()
	train.active = true

func reset_lineside() -> void:
	signal_wait.clear()
	signal_done.clear()
	horn_done.clear()
	crossing_done.clear()
	for i in range(Route.SIGNALS.size()):
		signal_wait.append(Route.SIGNALS[i]["wait"])
		signal_done.append(false)
		lineside.set_aspect(i, Lineside.GREEN if Route.SIGNALS[i]["wait"] == 0.0 else Lineside.RED)
	for i in range(Route.CROSSINGS.size()):
		horn_done.append(false)
		crossing_done.append(false)
		lineside.lowered[i] = false

func aspect(index: int) -> int:
	if signal_wait[index] <= 0.0:
		return Lineside.GREEN
	return Lineside.YELLOW if signal_wait[index] <= Route.YELLOW_SECONDS else Lineside.RED

func next_signal() -> int:
	for i in range(Route.SIGNALS.size()):
		if not signal_done[i]:
			return i
	return -1

func sound_horn() -> void:
	sound.horn.play()
	if not train.active:
		return
	for i in range(Route.CROSSINGS.size()):
		var left: float = Route.CROSSINGS[i] - train.distance
		if left > 0.0 and left <= Route.HORN_ZONE:
			horn_done[i] = true

func update_lineside(delta: float) -> void:
	var i: int = next_signal()
	if i >= 0:
		var left: float = Route.SIGNALS[i]["at"] - train.distance
		if left <= Route.SIGNAL_SIGHT:
			signal_wait[i] = maxf(0.0, signal_wait[i] - delta)
			lineside.set_aspect(i, aspect(i))
		if left < 0.0:
			signal_done[i] = true
			if aspect(i) == Lineside.RED:
				score = maxi(0, score - Route.RED_PENALTY)
				say("Laal signal paar kiya: -%d points" % Route.RED_PENALTY)
	var bell: bool = false
	for k in range(Route.CROSSINGS.size()):
		var left: float = Route.CROSSINGS[k] - train.distance
		# Gates stay down until the whole train (about 100 m) has passed.
		lineside.lowered[k] = left < 600.0 and left > -110.0
		bell = bell or (left < 250.0 and left > -110.0)
		if left < 0.0 and not crossing_done[k]:
			crossing_done[k] = true
			if horn_done[k]:
				score += Route.HORN_POINTS
				say("Phatak paar, seeti sahi: +%d" % Route.HORN_POINTS)
			else:
				score = maxi(0, score - Route.HORN_PENALTY)
				say("Phatak par horn nahi bajaya: -%d" % Route.HORN_PENALTY)
	sound.ring(bell and train.active)

func apply_settings() -> void:
	DayNight.apply(time_of_day, headlight)
	get_viewport().scaling_3d_scale = 0.7 if low_graphics else 1.0
	get_viewport().msaa_3d = Viewport.MSAA_DISABLED if low_graphics else Viewport.MSAA_2X
	RailWorld.sun_ref.shadow_enabled = not low_graphics
	camera.far = 600.0 if low_graphics else 800.0
	refresh_buttons()

func refresh_buttons() -> void:
	if time_button == null:
		return
	time_button.text = "%s [N]" % DayNight.NAMES[time_of_day]
	quality_button.text = "HALKA [G]" if low_graphics else "HD [G]"

func cycle_time() -> void:
	time_of_day = (time_of_day + 1) % 3
	SaveData.write("time_of_day", time_of_day)
	apply_settings()

func toggle_quality() -> void:
	low_graphics = not low_graphics
	SaveData.write("low_graphics", low_graphics)
	apply_settings()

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
			KEY_H: sound_horn()
			KEY_N: cycle_time()
			KEY_G: toggle_quality()
			KEY_P: toggle_pause()

func _physics_process(delta: float) -> void:
	if train.active and Input.is_physical_key_pressed(KEY_SPACE):
		train.set_brake(2 if Input.is_physical_key_pressed(KEY_SHIFT) else 1)
	elif brake_touch == 0 and train.brake > 0:
		train.set_brake(0)
	previous_distance = train.distance
	train.integrate(delta)
	if not train.active:
		sound.ring(false)
	if train.active:
		update_journey(delta)
	sound.update(train, delta)
	update_hud()
	telemetry_timer += delta
	if OS.has_feature("web") and telemetry_timer > 0.25:
		telemetry_timer = 0.0
		var status: Dictionary = {"speed": train.speed, "distance": train.distance, "throttle": train.throttle, "brake": train.brake, "active": train.active, "camera": camera_mode, "score": score, "next": next_station, "fps": Engine.get_frames_per_second()}
		JavaScriptBridge.eval("window.railSafarState=" + JSON.stringify(status))

func _process(delta: float) -> void:
	# Draw the train between the last two physics steps so motion has no stutter.
	var shown: float = lerpf(previous_distance, train.distance, Engine.get_physics_interpolation_fraction())
	model.position.z = -shown
	headlight.position.z = -shown - 8.0
	update_camera(shown, delta)
	lineside.animate(delta)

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
	update_lineside(delta)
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
	if not finished:
		SaveData.write("checkpoint", {"next": next_station, "score": score, "distance": train.distance, "elapsed": train.elapsed})

func advance() -> void:
	next_station += 1
	if next_station >= Route.STATIONS.size():
		finish()

func finish() -> void:
	finished = true
	boarding = 0.0
	train.active = false
	train.speed = 0.0
	var best: int = Route.max_score()
	SaveData.write("checkpoint", null)
	if score > SaveData.read("best_score", 0):
		SaveData.write("best_score", score)
		notice += "\nNaya best score!"
	sound.ring(false)
	continue_button.visible = false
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
		var i: int = next_signal()
		if i >= 0 and Route.SIGNALS[i]["at"] - train.distance <= Route.SIGNAL_SIGHT:
			station_label.text += "\nSignal: %s  %.0f m" % [["LAAL", "PEELA", "HARA"][aspect(i)], Route.SIGNALS[i]["at"] - train.distance]
		if kmh > limit + 2:
			hint = "Speed zyada hai! Brake lagaiye"
		elif signal_hint() != "":
			hint = signal_hint()
		elif train.speed > 1.0 and left < train.stopping_distance(1) + 40.0 and left > 0.0:
			hint = "Ab brake lagaiye!"
		elif crossing_hint() != "":
			hint = crossing_hint()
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

func signal_hint() -> String:
	var i: int = next_signal()
	if i < 0 or aspect(i) != Lineside.RED:
		return ""
	var left: float = Route.SIGNALS[i]["at"] - train.distance
	if left > Route.SIGNAL_SIGHT:
		return ""
	if train.speed < 0.5 and left < 150.0:
		return "Laal signal: hara hone tak rukiye"
	if left < train.stopping_distance(1) + 80.0:
		return "Aage laal signal hai, brake lagaiye!"
	return ""

func crossing_hint() -> String:
	for i in range(Route.CROSSINGS.size()):
		var left: float = Route.CROSSINGS[i] - train.distance
		if left > 0.0 and left <= Route.HORN_ZONE and not horn_done[i]:
			return "Aage phatak hai: horn bajaiye [H]"
	return ""

func update_camera(distance: float = -1.0, delta: float = -1.0) -> void:
	var z: float = -(train.distance if distance < 0.0 else distance)
	var position_goal: Vector3
	var look_goal: Vector3
	model.visible = camera_mode != 0
	camera.fov = 68.0
	match camera_mode:
		0: # Driver's cab
			position_goal = Vector3(0, 3.7, -6.2)
			look_goal = Vector3(0, 2.6, -50)
		1: # Front three-quarter
			position_goal = Vector3(8.5, 5.0, -20)
			look_goal = Vector3(-1.0, 2.2, 3)
		2: # High chase from behind
			position_goal = Vector3(7, 11, 34)
			look_goal = Vector3(0, 2, -6)
		3: # Side view
			position_goal = Vector3(14, 4.2, 10)
			look_goal = Vector3(0, 2.5, 10)
	# Glide between outside views; cut straight to and from the cab.
	if delta < 0.0 or view_mode < 0 or camera_mode == 0 or view_mode == 0:
		view_offset = position_goal
		view_target = look_goal
	else:
		var blend: float = 1.0 - exp(-delta * 5.0)
		view_offset = view_offset.lerp(position_goal, blend)
		view_target = view_target.lerp(look_goal, blend)
	view_mode = camera_mode
	camera.position = view_offset + Vector3(0, 0, z)
	camera.look_at(view_target + Vector3(0, 0, z))

func cycle_camera() -> void:
	camera_mode = (camera_mode + 1) % CAMERAS
	SaveData.write("camera", camera_mode)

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
	previous_distance = 0.0
	view_mode = -1
	reset_lineside()
	sound.ring(false)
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
