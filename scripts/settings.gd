extends RefCounted
## Player settings. Applied to the engine and kept between sessions.

const DEFAULT_VOLUME := 100.0

static var path := "user://settings.cfg"


## Master volume as a percentage, 0 to 100.
static func volume() -> float:
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return DEFAULT_VOLUME
	return clampf(float(cfg.get_value("audio", "volume", DEFAULT_VOLUME)), 0.0, 100.0)


static func set_volume(percent: float) -> void:
	var cfg := ConfigFile.new()
	cfg.load(path)
	cfg.set_value("audio", "volume", percent)
	cfg.save(path)
	apply()


static func apply() -> void:
	var percent := volume()
	var master := AudioServer.get_bus_index("Master")
	AudioServer.set_bus_mute(master, percent <= 0.0)
	if percent > 0.0:
		AudioServer.set_bus_volume_db(master, linear_to_db(percent / 100.0))
