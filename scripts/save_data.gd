class_name SaveData
extends RefCounted
## Settings, best score and a station checkpoint. On the web this lives in the browser's storage.

static var path: String = "user://rail_safar.cfg"

static func read(key: String, fallback: Variant) -> Variant:
	var file := ConfigFile.new()
	if file.load(path) != OK or not file.has_section_key("safar", key):
		return fallback
	return file.get_value("safar", key)

static func write(key: String, value: Variant) -> void:
	var file := ConfigFile.new()
	file.load(path) # a missing file is fine on first run
	file.set_value("safar", key, value) # a null value removes the key
	file.save(path)
