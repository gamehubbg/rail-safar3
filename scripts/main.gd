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
# Level, route and the other trains.
var level: int = 0
var branch: int = 0
var stations: Array = []
var cars: Array = []
var traffic: Traffic
var obstacles: Obstacles
var life: StationLife
var announcer: Announcer
var route_map: RouteMap
var announced: int = -1
var chai_wait: float = 0.0
var tunnel_dark: float = 0.0
var hill_paid: bool = false
var horn_timer: float = 0.0
var level_buttons: Array = []
var junction_row: HBoxContainer
var junction_buttons: Array = []
var controls_grid: GridContainer

func _ready() -> void:
	get_window().content_scale_size = Vector2i.ZERO
	get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	RailWorld.build(self)
	train = TrainController.new()
	level = clampi(SaveData.read("level", 0), 0, Route.LEVELS.size() - 1)
	train.config = load(Route.LEVELS[level]["config"])
	stations = Route.stops(level, branch)
	add_child(train)
	model = Node3D.new()
	add_child(model)
	cars = TrainModel.build(model, level)
	traffic = Traffic.new()
	add_child(traffic)
	obstacles = Obstacles.new()
	add_child(obstacles)
	obstacles.reset()
	life = StationLife.new()
	add_child(life)
	announcer = Announcer.new()
	add_child(announcer)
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
	var can_pick: bool = level_buttons[0].get_parent().visible
	canvas_layer.queue_free()
	build_ui()
	overlay.visible = was_open
	overlay_title.text = title
	overlay_text.text = text
	start_button.text = action
	pause_button.text = paused
	continue_button.visible = can_continue
	level_buttons[0].get_parent().visible = can_pick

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
	route_map = RouteMap.new()
	route_map.names = not (compact or short_screen)
	route_map.custom_minimum_size = Vector2(0, 40 if route_map.names else 24)
	column.add_child(route_map)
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
	junction_row = HBoxContainer.new()
	junction_row.add_theme_constant_override("separation", 12)
	junction_row.alignment = BoxContainer.ALIGNMENT_CENTER
	junction_row.visible = false
	layout.add_child(junction_row)
	junction_buttons = [
		button("", func(): choose_branch(1), junction_row),
		button("", func(): choose_branch(0), junction_row),
	]
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout.add_child(spacer)
	var controls := GridContainer.new()
	controls_grid = controls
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
	box.add_theme_constant_override("separation", 6 if short_screen else 14)
	overlay.add_child(box)
	overlay_title = label(box, 20 if short_screen else (25 if compact else 34), Color("ffd766"))
	overlay_text = label(box, 13 if short_screen else (15 if compact else 18))
	overlay_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var picker := HBoxContainer.new()
	box.add_child(picker)
	level_buttons = []
	for i in range(Route.LEVELS.size()):
		level_buttons.append(button(Route.LEVELS[i]["name"], set_level.bind(i), picker))
	var actions := HBoxContainer.new()
	box.add_child(actions)
	continue_button = button("", continue_journey, actions)
	start_button = button("SAFAR SHURU KAREIN", start_journey, actions)
	start_button.add_theme_stylebox_override("normal", panel_style(Color(0.10, 0.45, 0.25, 0.95), 8))
	refresh_buttons()
	show_intro()

func show_intro() -> void:
	overlay_title.text = "RAIL SAFAR  |  Rampur se Mahanagar"
	overlay_text.text = "STOP board par rokiye, laal signal par rukiye, phatak se pehle horn bajaiye.\nKishanpur junction par raasta chuniye: A = pahadi line, D = main line.\nW/S throttle | Space brake | H horn | C camera | N din/raat | P pause"
	var best: int = SaveData.read(best_key(), 0)
	if best > 0:
		overlay_text.text += "\n%s best score: %d" % [Route.LEVELS[level]["name"], best]
	var saved: Variant = SaveData.read("checkpoint", null)
	continue_button.visible = saved != null
	if saved != null:
		var list: Array = Route.stops(saved.get("level", 0), saved.get("branch", 0))
		continue_button.text = "%s SE JAARI" % list[saved_index(saved, list)]["name"]
	start_button.text = "SAFAR SHURU KAREIN"
	level_buttons[0].get_parent().visible = true
	for i in range(level_buttons.size()):
		level_buttons[i].add_theme_stylebox_override("normal", panel_style(Color(0.85, 0.55, 0.10, 0.95) if i == level else Color(0.10, 0.23, 0.28, 0.9), 8))

## Index of the last station reached, found by distance so that old saves still work.
func saved_index(saved: Dictionary, list: Array) -> int:
	var index: int = 0
	for i in range(list.size()):
		if list[i]["at"] <= saved["distance"] + Route.STOP_WINDOW:
			index = i
	return index

func best_key() -> String:
	return "best_score" if level == 0 else "best_score_%d" % level

func set_level(value: int, remember: bool = true) -> void:
	if train.active:
		return
	if value != level:
		level = value
		train.config = load(Route.LEVELS[level]["config"])
		for car in cars:
			car[0].free()
		cars = TrainModel.build(model, level)
		stations = Route.stops(level, branch)
		view_mode = -1
	if remember:
		SaveData.write("level", level)
		show_intro()

func choose_branch(value: int) -> void:
	if not train.active or train.distance > Route.JUNCTION - 60.0 or value == branch:
		return
	branch = value
	stations = Route.stops(level, branch)
	say("Raasta set: %s" % ("PAHADI line (dheere, +%d bonus)" % Route.HILL_BONUS if branch == 1 else "MAIN line"), 3.0)

func start_journey() -> void:
	if finished:
		reset_game()
	SaveData.write("checkpoint", null)
	overlay.hide()
	train.active = true
	show_departure()

## The guard waves the train off from the station it is standing in.
func show_departure() -> void:
	var at: Dictionary = stations[next_station - 1]
	life.post_guard(Route.lateral(at["at"], at["branch"]), train.distance)
	life.wave(train.distance)

func continue_journey() -> void:
	var saved: Variant = SaveData.read("checkpoint", null)
	if saved == null:
		return
	reset_state()
	set_level(saved.get("level", 0), false)
	branch = saved.get("branch", 0)
	stations = Route.stops(level, branch)
	train.distance = saved["distance"]
	train.elapsed = saved["elapsed"]
	previous_distance = train.distance
	next_station = saved_index(saved, stations) + 1
	score = saved["score"]
	hill_paid = train.distance > Route.MERGED
	for i in range(Route.SIGNALS.size()):
		signal_done[i] = Route.SIGNALS[i]["at"] <= train.distance
	for i in range(Route.CROSSINGS.size()):
		crossing_done[i] = Route.CROSSINGS[i] <= train.distance
	traffic.reset(train.distance)
	obstacles.skip_before(train.distance + 100.0)
	overlay.hide()
	train.active = true
	show_departure()

func sight() -> float:
	# Far enough to stop gently from the line speed.
	var speed: float = Route.LEVELS[level]["limit"] / 3.6
	return speed * speed / (2.0 * train.config.gentle_braking) + 200.0

func reset_lineside() -> void:
	signal_wait.clear()
	signal_done.clear()
	horn_done.clear()
	crossing_done.clear()
	for i in range(Route.SIGNALS.size()):
		# Red lasts a little longer than the run in at line speed, so slowing down pays off.
		var wait: float = sight() / (Route.LEVELS[level]["limit"] / 3.6) + 12.0
		signal_wait.append(wait if Route.SIGNALS[i]["stop"] else 0.0)
		signal_done.append(false)
		lineside.set_aspect(i, Lineside.RED if Route.SIGNALS[i]["stop"] else Lineside.GREEN)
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
	horn_timer = 1.6
	if not train.active:
		return
	obstacles.horn(sight_obstacle(), line_speed())
	for i in range(Route.CROSSINGS.size()):
		var left: float = Route.CROSSINGS[i] - train.distance
		if left > 0.0 and left <= Route.HORN_ZONE:
			horn_done[i] = true

func line_speed() -> float:
	return Route.LEVELS[level]["limit"] / 3.6

## Far enough ahead to stop with the firm brake from line speed.
func sight_obstacle() -> float:
	return line_speed() * line_speed() / (2.0 * train.config.firm_braking) + 200.0

func update_obstacles(delta: float) -> void:
	# A new warning waits until the train is ready to leave the station.
	if boarding > 0.0 and obstacles.current().is_empty():
		return
	match obstacles.update(delta, train.distance, sight_obstacle(), branch):
		"appeared":
			if obstacles.current()["kind"] == Obstacles.COW:
				sound.moo.play()
		"cleared":
			score += Obstacles.CLEAR_POINTS
			say("Patri saaf: +%d" % Obstacles.CLEAR_POINTS)
		"hit":
			# The train is halted just short of it; nothing is hurt.
			train.speed = 0.0
			train.throttle = 0
			score = maxi(0, score - Obstacles.HIT_PENALTY)
			say("Train achanak rokni padi! -%d points" % Obstacles.HIT_PENALTY)

func obstacle_hint() -> String:
	var item: Dictionary = obstacles.current()
	if item.is_empty():
		return ""
	var name: String = Obstacles.title(item["kind"])
	var left: float = item["at"] - train.distance
	if item["left"] < 0.0:
		return "Patri par %s, %.0f m! Horn bajaiye [H]%s" % [name, left, " aur brake lagaiye" if item["kind"] == Obstacles.TRACTOR else ""]
	if item["kind"] == Obstacles.TRACTOR:
		return "%s hat raha hai, %.0f m: brake lagaiye!" % [name, left]
	return "%s hat rahi hai..." % name

func update_lineside(delta: float) -> void:
	var i: int = next_signal()
	if i >= 0:
		var left: float = Route.SIGNALS[i]["at"] - train.distance
		if left <= sight():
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
		var gone: float = -TrainModel.length(cars) - 20.0
		lineside.lowered[k] = left < 700.0 and left > gone
		bell = bell or (left < 250.0 and left > gone)
		if left < 0.0 and not crossing_done[k]:
			crossing_done[k] = true
			if horn_done[k]:
				score += Route.HORN_POINTS
				say("Phatak paar, seeti sahi: +%d" % Route.HORN_POINTS)
			else:
				score = maxi(0, score - Route.HORN_PENALTY)
				say("Phatak par horn nahi bajaya: -%d" % Route.HORN_PENALTY)
	sound.ring(bell and train.active)
	if branch == 1 and not hill_paid and train.distance > Route.MERGED:
		hill_paid = true
		score += Route.HILL_BONUS
		say("Pahadi line paar: +%d bonus" % Route.HILL_BONUS)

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
		say("Station par kaam chal raha hai, %d second rukiye" % ceili(boarding), 2.0)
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
			KEY_A, KEY_LEFT: choose_branch(1)
			KEY_D, KEY_RIGHT: choose_branch(0)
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
	horn_timer = maxf(0.0, horn_timer - delta)
	if train.active:
		traffic.step(delta, train.distance)
	else:
		sound.ring(false)
	if train.active:
		update_journey(delta)
	sound.update(train, delta)
	if not train.active:
		sound.crowd_on(false)
	if train.active:
		var length: float = TrainModel.length(cars)
		var on_bridge: bool = train.distance > Route.BRIDGE_START and train.distance < Route.BRIDGE_END + length
		sound.crowd_on(level != 2 and boarding > 0.0)
		sound.ambience(train.speed, on_bridge, traffic.nearness(train.distance, length))
		if traffic.approaching(train.distance):
			sound.far_horn.play()
	update_hud()
	telemetry_timer += delta
	if OS.has_feature("web") and telemetry_timer > 0.25:
		telemetry_timer = 0.0
		var status: Dictionary = {"speed": train.speed, "distance": train.distance, "throttle": train.throttle, "brake": train.brake, "active": train.active, "camera": camera_mode, "score": score, "next": next_station, "fps": Engine.get_frames_per_second()}
		JavaScriptBridge.eval("window.railSafarState=" + JSON.stringify(status))

func _process(delta: float) -> void:
	# Draw the train between the last two physics steps so motion has no stutter.
	var shown: float = lerpf(previous_distance, train.distance, Engine.get_physics_interpolation_fraction())
	place_train(shown)
	update_tunnel(shown, delta)
	update_camera(shown, delta)
	lineside.animate(delta)
	if train.active:
		life.animate(delta, train.distance)
	lineside.scale_halos(camera.global_position)

## Where the locomotive or a coach at distance d sits: on the chosen line, turned along it.
func track_pose(d: float) -> Transform3D:
	var heading: float = atan2(Route.lateral(d - 5.0, branch) - Route.lateral(d + 5.0, branch), 10.0)
	return Transform3D(Basis(Vector3.UP, heading), Vector3(Route.lateral(d, branch), 0, -d))

## Inside the tunnel the daylight fades and the headlight comes on.
func update_tunnel(d: float, delta: float) -> void:
	var goal: float = 1.0 if Route.in_tunnel(d, branch) else 0.0
	var before: float = tunnel_dark
	tunnel_dark = move_toward(tunnel_dark, goal, delta * 2.0)
	if tunnel_dark == before:
		return
	var look: Dictionary = DayNight.LOOKS[time_of_day]
	RailWorld.env_ref.ambient_light_energy = lerpf(look["energy"], 0.22, tunnel_dark)
	RailWorld.sun_ref.light_energy = lerpf(look["power"], 0.05, tunnel_dark)
	headlight.visible = look["glow"] or tunnel_dark > 0.3

func place_train(d: float) -> void:
	for car in cars:
		car[0].transform = track_pose(d - car[1])
	var pose: Transform3D = track_pose(d)
	headlight.position = pose * Vector3(0, 4.0, -8.0)
	headlight.rotation = Vector3(deg_to_rad(-4.0), pose.basis.get_euler().y, 0)

func update_journey(delta: float) -> void:
	notice_time = maxf(0.0, notice_time - delta)
	if boarding > 0.0:
		boarding = maxf(0.0, boarding - delta)
		if boarding == 0.0:
			sound.chime.play()
			life.wave(train.distance)
			say("Guard ne hari jhandi dikhai, chaliye!")
	# Overspeed costs 5 points for every 3 seconds.
	if train.speed * 3.6 > Route.speed_limit(train.distance, level, branch, TrainModel.length(cars)) + 2:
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
	update_obstacles(delta)
	update_announcements(delta)
	if next_station >= stations.size():
		return
	var station: Dictionary = stations[next_station]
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
	say("%s: %s  +%d  (%.1f m %s)" % [stations[next_station]["name"], verdict, points, absf(error), side], 6.0)
	sound.chime.play()
	boarding = Route.BOARDING_SECONDS
	var here: Dictionary = stations[next_station]
	life.board(Route.lateral(here["at"], here["branch"]), train.distance, cars.map(func(c): return c[1]), level != 2)
	if level != 2:
		announcer.speak("%s स्टेशन पर आपका स्वागत है।" % here["hi"])
		chai_wait = 0.5
	advance()
	if not finished:
		SaveData.write("checkpoint", {"level": level, "branch": branch, "next": next_station, "score": score, "distance": train.distance, "elapsed": train.elapsed})

func advance() -> void:
	next_station += 1
	if next_station >= stations.size():
		finish()

func finish() -> void:
	finished = true
	boarding = 0.0
	train.active = false
	train.speed = 0.0
	var best: int = Route.max_score(level, branch)
	SaveData.write("checkpoint", null)
	if score > SaveData.read(best_key(), 0):
		SaveData.write(best_key(), score)
		notice += "\nNaya best score!"
	sound.ring(false)
	continue_button.visible = false
	level_buttons[0].get_parent().visible = false
	overlay_title.text = "SAFAR POORA!"
	overlay_text.text = "%s\n\nAapka score: %d / %d\nSamay: %02d:%02d" % [notice, score, best, int(train.elapsed) / 60, int(train.elapsed) % 60]
	start_button.text = "DOBARA KHELEIN"
	overlay.show()

func update_hud() -> void:
	var kmh: int = roundi(train.speed * 3.6)
	var limit: int = Route.speed_limit(train.distance, level, branch, TrainModel.length(cars))
	var brake_name: String = "EMERGENCY" if train.emergency else ["-", "Brake", "Tez"][train.brake]
	hud.text = "%d km/h   (limit %d)\nNotch %d/5  |  %s\nScore %d  |  %02d:%02d" % [kmh, limit, train.throttle, brake_name, score, int(train.elapsed) / 60, int(train.elapsed) % 60]
	hud.add_theme_color_override("font_color", Color("ff8370") if kmh > limit + 2 else Color.WHITE)
	update_map()
	var hint: String = ""
	if next_station < stations.size():
		var station: Dictionary = stations[next_station]
		var left: float = station["at"] - train.distance
		station_label.text = "Agla station: %s  |  %s" % [station["name"], ("%.0f m" % left) if absf(left) > 20.0 else ("%.1f m" % left)]
		var i: int = next_signal()
		if i >= 0 and Route.SIGNALS[i]["at"] - train.distance <= sight():
			station_label.text += "\nSignal: %s  %.0f m" % [["LAAL", "PEELA", "HARA"][aspect(i)], Route.SIGNALS[i]["at"] - train.distance]
		if obstacle_hint() != "":
			hint = obstacle_hint()
		elif kmh > limit + 2:
			hint = "Speed zyada hai! Brake lagaiye"
		elif signal_hint() != "":
			hint = signal_hint()
		elif train.speed > 1.0 and left < train.stopping_distance(1) + 40.0 and left > 0.0:
			hint = "Ab brake lagaiye!"
		elif junction_open():
			hint = "Aage Kishanpur junction: raasta chuniye"
		elif crossing_hint() != "":
			hint = crossing_hint()
		elif train.speed < 1.0 and train.throttle == 0 and left < 200.0 and left > Route.STOP_WINDOW:
			hint = "Thoda aur aage: ek notch de kar dheere chaliye"
		elif train.distance < Route.BRIDGE_START and train.distance > Route.BRIDGE_START - 600.0:
			hint = "Aage pul hai: speed %d se kam karein" % Route.LEVELS[level]["bridge"]
	message.text = notice if notice_time > 0.0 and obstacles.current().is_empty() else hint
	emergency_button.text = "RELEASE [E]\nrukne ke baad" if train.emergency else "EMERGENCY\n[E]"
	junction_row.visible = junction_open()
	if junction_row.visible:
		junction_buttons[0].text = ("[ SET ]  " if branch == 1 else "") + "< PAHADI + SURANG [A]"
		junction_buttons[1].text = ("[ SET ]  " if branch == 0 else "") + "MAIN LINE [D] >"
	cab.visible = camera_mode == 0
	if cab.visible:
		if next_station < stations.size():
			cab.next_name = stations[next_station]["name"]
			cab.next_metres = maxf(0.0, stations[next_station]["at"] - train.distance)
		cab.speed_kmh = train.speed * 3.6
		cab.limit_kmh = limit
		cab.dial_max = 140 if level == 1 else 120
		cab.notch = train.throttle
		cab.brake_level = 2 if train.emergency else train.brake
		cab.brake_effort = clampf(train.brake_effort / train.config.emergency_braking, 0.0, 1.0)
		cab.horn_on = horn_timer > 0.0
		cab.night = time_of_day == 2
		cab.bottom_inset = controls_grid.size.y + 16.0
		cab.queue_redraw()

func junction_open() -> bool:
	return train.active and train.distance > Route.JUNCTION - 1500.0 and train.distance < Route.JUNCTION - 60.0

func signal_hint() -> String:
	var i: int = next_signal()
	if i < 0 or aspect(i) != Lineside.RED:
		return ""
	var left: float = Route.SIGNALS[i]["at"] - train.distance
	if left > sight():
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

func update_map() -> void:
	route_map.stations = stations
	route_map.branch = branch
	route_map.distance = train.distance
	var marks: Array = []
	for i in range(Route.SIGNALS.size()):
		if not signal_done[i]:
			var near: bool = Route.SIGNALS[i]["at"] - train.distance <= sight()
			var colour: Color = [Color("ff2a1f"), Color("ffc21a"), Color("2dff62")][aspect(i)]
			marks.append([Route.SIGNALS[i]["at"], colour if near else Color("5b6b72")])
	route_map.signals = marks
	var item: Dictionary = obstacles.current()
	route_map.obstacle_at = -1.0 if item.is_empty() else item["at"]
	route_map.queue_redraw()

## "Train is arriving" once per station, 450 m out; the tea seller calls while it stands.
func update_announcements(delta: float) -> void:
	if next_station < stations.size() and next_station != announced:
		var station: Dictionary = stations[next_station]
		var left: float = station["at"] - train.distance
		if left < 450.0 and left > 100.0:
			announced = next_station
			if level != 2:
				sound.chime.play()
				announcer.speak("यात्रीगण कृपया ध्यान दें। %s गाड़ी थोड़ी ही देर में %s स्टेशन पर पहुँचेगी।" % [["पैसेंजर", "एक्सप्रेस", "माल"][level], station["hi"]])
	if chai_wait > 0.0:
		chai_wait -= delta
		if chai_wait <= 0.0:
			announcer.speak("चाय! चाय! गरम चाय!", 1.35, 1.15)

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
	# There is no room outside the train in the tunnel: look along it instead.
	if camera_mode != 0 and Route.in_tunnel(-z, branch):
		position_goal = Vector3(1.6, 4.6, -17) if camera_mode == 1 else Vector3(0, 5.9, 22)
		look_goal = Vector3(0, 2.4, 4) if camera_mode == 1 else Vector3(0, 3.0, -8)
	# Glide between outside views; cut straight to and from the cab.
	if delta < 0.0 or view_mode < 0 or camera_mode == 0 or view_mode == 0:
		view_offset = position_goal
		view_target = look_goal
	else:
		var blend: float = 1.0 - exp(-delta * 5.0)
		view_offset = view_offset.lerp(position_goal, blend)
		view_target = view_target.lerp(look_goal, blend)
	view_mode = camera_mode
	var pose: Transform3D = track_pose(-z)
	camera.position = pose * view_offset
	camera.look_at(pose * view_target)

func cycle_camera() -> void:
	camera_mode = (camera_mode + 1) % CAMERAS
	SaveData.write("camera", camera_mode)

func toggle_pause() -> void:
	if overlay.visible:
		return
	train.active = not train.active
	if not train.active:
		announcer.hush()
	pause_button.text = "PAUSE [P]" if train.active else "RESUME [P]"
	if not train.active:
		train.set_brake(0)
		brake_touch = 0

func reset_state() -> void:
	train.reset()
	branch = 0
	stations = Route.stops(level, branch)
	next_station = 1
	score = 0
	boarding = 0.0
	finished = false
	overspeed_time = 0.0
	emergency_counted = false
	hill_paid = false
	notice = ""
	notice_time = 0.0
	brake_touch = 0
	previous_distance = 0.0
	view_mode = -1
	reset_lineside()
	traffic.reset(0.0)
	obstacles.reset()
	life.reset()
	sound.ring(false)
	sound.crowd_on(false)
	announcer.hush()
	announced = -1
	chai_wait = 0.0
	tunnel_dark = 0.0
	apply_settings()
	pause_button.text = "PAUSE [P]"

func reset_game() -> void:
	reset_state()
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
