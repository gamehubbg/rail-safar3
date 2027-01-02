class_name DayNight
extends RefCounted
## Din, shaam and raat lighting.

const G = preload("res://scripts/geometry.gd")
const NAMES: Array = ["DIN", "SHAAM", "RAAT"]
const LOOKS: Array = [
	{"top": Color(0.27, 0.53, 0.80), "horizon": Color(0.82, 0.85, 0.84), "cloud": Color(0.97, 0.96, 0.94), "stars": 0.0,
		"ambient": Color("c3d0de"), "energy": 0.45, "fog": Color("cfd8d4"), "sun": Color("ffedc4"), "power": 0.85, "pitch": -36.0, "glow": false},
	{"top": Color(0.22, 0.24, 0.50), "horizon": Color(0.98, 0.56, 0.30), "cloud": Color(0.98, 0.68, 0.52), "stars": 0.0,
		"ambient": Color("c49aa0"), "energy": 0.42, "fog": Color("d99a78"), "sun": Color("ff9a52"), "power": 0.8, "pitch": -12.0, "glow": true},
	{"top": Color(0.01, 0.02, 0.07), "horizon": Color(0.06, 0.09, 0.17), "cloud": Color(0.09, 0.11, 0.18), "stars": 0.9,
		"ambient": Color("53679a"), "energy": 0.32, "fog": Color("0e1526"), "sun": Color("8fa8e0"), "power": 0.14, "pitch": -50.0, "glow": true},
]

static func apply(mode: int, headlight: Light3D) -> void:
	var look: Dictionary = LOOKS[mode]
	RailWorld.sky_ref.set_shader_parameter("top_color", look["top"])
	RailWorld.sky_ref.set_shader_parameter("horizon_color", look["horizon"])
	RailWorld.sky_ref.set_shader_parameter("cloud_color", look["cloud"])
	RailWorld.sky_ref.set_shader_parameter("stars", look["stars"])
	RailWorld.env_ref.ambient_light_color = look["ambient"]
	RailWorld.env_ref.ambient_light_energy = look["energy"]
	RailWorld.env_ref.fog_light_color = look["fog"]
	RailWorld.sun_ref.light_color = look["sun"]
	RailWorld.sun_ref.light_energy = look["power"]
	RailWorld.sun_ref.rotation_degrees.x = look["pitch"]
	G.lamp().emission_enabled = look["glow"]
	G.window().emission_enabled = look["glow"]
	headlight.visible = look["glow"]
