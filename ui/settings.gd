class_name Settings
## Your choices for this computer, kept in their own file, apart from your save.
## "static" means there is only one of each, and any script can use it: Settings.full_screen

## Tests use another file, so they never change yours.
static var path: String = "user://settings.cfg"

static var full_screen: bool = false
## Pause by itself when you click on another window.
static var pause_when_away: bool = true


static func load_and_apply() -> void:
	var file: ConfigFile = ConfigFile.new()
	# The first time, there is no file yet: keep the values above.
	if file.load(path) == OK:
		full_screen = file.get_value("settings", "full_screen", full_screen)
		pause_when_away = file.get_value("settings", "pause_when_away", pause_when_away)
	apply()


static func save_and_apply() -> void:
	var file: ConfigFile = ConfigFile.new()
	file.set_value("settings", "full_screen", full_screen)
	file.set_value("settings", "pause_when_away", pause_when_away)
	if file.save(path) != OK:
		push_warning("Could not save the settings.")
	apply()


static func apply() -> void:
	var is_full: bool = DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	if full_screen != is_full:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if full_screen else DisplayServer.WINDOW_MODE_WINDOWED)
