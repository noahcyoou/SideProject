extends Node
## Plays the core loop automatically and checks that each part works.
## In Godot, open core_loop_test.tscn and press F6 to run it.

const MINE_PATH: String = "res://missions/mining/mining_level.tscn"
const SHIP_PATH: String = "res://ship/ship.tscn"

var failures: int = 0
var shots_folder: String = ""


func _ready() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--shots="):
			shots_folder = argument.trim_prefix("--shots=")
	# Move next to the current scene, so this test survives scene changes.
	leave_scene.call_deferred()


func leave_scene() -> void:
	reparent(get_tree().root)
	get_tree().current_scene = null
	await run()
	print("RESULT: ", "ALL PASSED" if failures == 0 else "%d FAILED" % failures)
	get_tree().quit(failures)


func run() -> void:
	get_tree().change_scene_to_file("res://main/main.tscn")
	await wait(0.2)
	await shot("title")
	await tap(KEY_ENTER)
	check("Enter starts the game", scene_path() == SHIP_PATH)

	# Movement, using the real keys.
	var player: Player = scene().get_node("Player")
	var before: Vector2 = player.position
	await hold(KEY_D, 0.5)
	check("D moves right", player.position.x > before.x + 30.0)
	before = player.position
	await hold(KEY_LEFT, 0.5)
	check("Left arrow moves left", player.position.x < before.x - 30.0)
	await hold(KEY_S, 1.0)
	check("The wall stops the player", player.position.y <= 254.5)

	player.position = Vector2(220, 160)
	await wait(0.2)
	await tap(KEY_E)
	check("The shop is closed before a mission", not scene().get_node("ShopPanel").visible)
	await shot("ship")

	await start_mission()
	check("The mission pad opens the mine", scene_path() == MINE_PATH)
	await shot("mine")
	var first_layout: Array[Vector2] = layout()

	await check_mining()

	# Back to the ship.
	var carried: int = GameState.backpack_count()
	scene().get_node("Player").position = scene().get_node("ExitZone").position
	await wait(0.2)
	await tap(KEY_E)
	check("The exit goes back to the ship", scene_path() == SHIP_PATH)
	check("The backpack is emptied", GameState.backpack_count() == 0)
	var stored: int = 0
	for amount: int in GameState.storage.values():
		stored += amount
	check("Everything reaches the ship", stored == carried and carried > 0)

	await check_shop()

	await start_mission()
	check("You can go again", scene_path() == MINE_PATH)
	check("The second mine is different", layout() != first_layout)


func check_mining() -> void:
	var player: Player = scene().get_node("Player")

	# Dig down like a real player: hold the down key and the mine key.
	var start_y: float = player.position.y
	send_key(KEY_SPACE, true)
	await hold(KEY_S, 8.0)
	send_key(KEY_SPACE, false)
	check("You can dig your way down", player.position.y > start_y + 160.0)
	await shot("digging")
	GameState.backpack.clear()

	var with_ore: Array[Rock] = []
	var edge: Rock = null
	for rock: Rock in scene().get_node("Rocks").get_children():
		if not rock.breakable and rock.position.x > 100.0 and edge == null:
			edge = rock
		elif rock.item != null and rock.position.y > 100.0:
			with_ore.append(rock)
	check("The mine has enough ore", with_ore.size() > GameState.BACKPACK_SIZE)

	var item: ItemData = with_ore[0].item
	await mine_rock(player, with_ore[0])
	await shot("mining")
	check("Mining gives the right material", GameState.backpack.get(item, 0) == 1)
	check("The rock disappears", not is_instance_valid(with_ore[0]))

	await mine_rock(player, edge, Vector2.DOWN)
	check("The edge can't be broken", is_instance_valid(edge))

	while not GameState.is_backpack_full():
		GameState.add_to_backpack(item)
	await mine_rock(player, with_ore[1])
	check("A full backpack keeps the ore in the rock", is_instance_valid(with_ore[1]))
	check("The backpack never goes over its limit", GameState.backpack_count() == GameState.BACKPACK_SIZE)
	await shot("backpack_full")


func check_shop() -> void:
	var player: Player = scene().get_node("Player")
	var panel: CanvasLayer = scene().get_node("ShopPanel")
	panel.open_seconds = 3.0
	var second: ItemData = load("res://items/star_gold.tres")
	if GameState.storage.has(second):
		second = load("res://items/scrap_iron.tres")
	GameState.storage[second] = 3
	player.position = Vector2(220, 160)
	await wait(0.2)
	await tap(KEY_E)
	check("The shop opens after a mission", panel.visible)
	await shot("shop")

	var item: ItemData = GameState.storage.keys()[0]
	var amount: int = GameState.storage[item]
	await tap(KEY_ENTER)
	check("Selling pays the price", GameState.money == item.price)
	check("Selling removes one item", GameState.storage.get(item, 0) == amount - 1)
	await tap(KEY_DOWN)
	await tap(KEY_ENTER)
	await tap(KEY_ENTER)
	check("The selection stays on the same material", GameState.storage.get(second, 0) == 1)
	var before: Vector2 = player.position
	await hold(KEY_D, 0.2)
	check("The player stays still while selling", player.position == before)

	await wait(3.0)
	check("The timer closes the shop", not panel.visible)
	check("Unsold materials stay", not GameState.storage.is_empty())
	await tap(KEY_E)
	check("The shop opens once per mission", not panel.visible)


func start_mission() -> void:
	scene().get_node("Player").position = Vector2(420, 160)
	await wait(0.2)
	await tap(KEY_E)
	await wait(0.2)


## Stands next to the rock, faces it, and holds the mine key.
func mine_rock(player: Player, rock: Rock, side: Vector2 = Vector2.UP) -> void:
	# Clear the spot first: the player can't stand inside another rock.
	var spot: Vector2 = rock.position + side * 16.0
	for other: Rock in scene().get_node("Rocks").get_children():
		if other.position == spot:
			other.queue_free()
	await wait(0.05)
	player.position = rock.position + side * 15.0
	player.face(-side)
	await hold(KEY_SPACE, 1.4)


func layout() -> Array[Vector2]:
	var positions: Array[Vector2] = []
	for rock: Rock in scene().get_node("Rocks").get_children():
		positions.append(rock.position)
	return positions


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
