class_name GameTest
extends Node
## Tools shared by all the automatic tests. Each test fills in run().

const MINE_PATH: String = "res://missions/mining/mining_level.tscn"
const SHIP_PATH: String = "res://ship/ship.tscn"

var failures: int = 0
var shots_folder: String = ""


func _ready() -> void:
	# Never touch the real save: each test uses its own file.
	GameState.save_path = "user://test_save_%d.json" % OS.get_process_id()
	Settings.path = "user://test_settings_%d.cfg" % OS.get_process_id()
	# You can use other windows while a test runs.
	Settings.pause_when_away = false
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--shots="):
			shots_folder = argument.trim_prefix("--shots=")
	# Move next to the current scene, so this test survives scene changes.
	leave_scene.call_deferred()


func leave_scene() -> void:
	reparent(get_tree().root)
	get_tree().current_scene = null
	await run()
	for ending: String in ["", ".tmp", ".broken"]:
		if FileAccess.file_exists(GameState.save_path + ending):
			DirAccess.remove_absolute(GameState.save_path + ending)
	if FileAccess.file_exists(Settings.path):
		DirAccess.remove_absolute(Settings.path)
	print("RESULT: ", "ALL PASSED" if failures == 0 else "%d FAILED" % failures)
	get_tree().quit(failures)


func run() -> void:
	pass


func go_to(path: String) -> void:
	get_tree().change_scene_to_file(path)
	await wait(0.2)


## Stands on a pad of the ship and presses E.
func use_pad(pad_name: String) -> void:
	scene().get_node("Player").position = scene().get_node(pad_name).position
	await wait(0.2)
	await tap(KEY_E)


func scene() -> Node:
	return get_tree().current_scene


func scene_path() -> String:
	return scene().scene_file_path


func check(what: String, passed: bool) -> void:
	print("ok    " if passed else "FAIL  ", what)
	if not passed:
		failures += 1


func wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func hold(key: Key, seconds: float) -> void:
	send_key(key, true)
	await wait(seconds)
	send_key(key, false)
	await wait(0.05)


func tap(key: Key) -> void:
	await hold(key, 0.05)
	await wait(0.1)


func send_key(key: Key, pressed: bool) -> void:
	var event: InputEventKey = InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = pressed
	Input.parse_input_event(event)


func shot(file_name: String) -> void:
	if shots_folder.is_empty():
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(shots_folder.path_join(file_name + ".png"))
