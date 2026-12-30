extends Node2D
## Your ship: read the board, sell what you found, and sleep.

@onready var player: Player = $Player
@onready var board_zone: InteractZone = $BoardZone
@onready var shop_zone: InteractZone = $ShopZone
@onready var bed_zone: InteractZone = $BedZone
@onready var shop: Shop = $Shop
@onready var stock_panel: CanvasLayer = $StockPanel
@onready var board_panel: CanvasLayer = $BoardPanel
@onready var message: Label = $Message
@onready var camera: Camera2D = $Camera
@onready var night: ColorRect = $Night/Dark


func _ready() -> void:
	# The ship fits on one screen, so use its fixed camera, not the player's.
	camera.make_current()
	board_zone.used.connect(_on_board_used)
	shop_zone.used.connect(_on_shop_used)
	bed_zone.used.connect(_on_bed_used)
	shop.message.connect(show_message)
	shop.closed.connect(GameState.save_game)
	stock_panel.closed.connect(set_ship_active.bind(true))
	board_panel.closed.connect(set_ship_active.bind(true))
	board_panel.mission_chosen.connect(_on_mission_chosen)

	if not GameState.mission_report.is_empty():
		message.text = GameState.mission_report
		GameState.mission_report = ""
	elif GameState.can_open_shop:
		message.text = "Welcome back! Open your shop at the register."
	# Every time you arrive on the ship, the game is saved.
	GameState.save_game()


func show_message(text: String) -> void:
	message.text = text


func _on_board_used() -> void:
	if shop.is_open:
		message.text = "Close your shop at the register first."
		return
	set_ship_active(false)
	board_panel.open()


func _on_mission_chosen(mission: MissionData) -> void:
	GameState.current_mission = mission
	get_tree().change_scene_to_file(mission.scene)


func _on_shop_used() -> void:
	if shop.has_customer_waiting():
		shop.serve()
	elif shop.is_open or GameState.can_open_shop:
		set_ship_active(false)
		stock_panel.open(shop)
	else:
		message.text = "The shop opens again after your next mission."


func _on_bed_used() -> void:
	if shop.is_open:
		message.text = "Close your shop at the register first."
		return
	if not GameState.can_sleep:
		message.text = "You're not tired. Do a mission first."
		return
	set_ship_active(false)
	GameState.sleep()
	GameState.save_game()

	# Fade to black, then back.
	var tween: Tween = create_tween()
	tween.tween_property(night, "color:a", 1.0, 0.5)
	tween.tween_interval(0.4)
	tween.tween_property(night, "color:a", 0.0, 0.5)
	await tween.finished
	message.text = "Day %d. You feel rested: +1 heart and +25%% XP on your next mission." % GameState.day
	set_ship_active(true)


## Stops the ship while a window is open, so the keys only control the window.
func set_ship_active(active: bool) -> void:
	player.set_physics_process(active)
	board_zone.set_process_unhandled_input(active)
	shop_zone.set_process_unhandled_input(active)
	bed_zone.set_process_unhandled_input(active)
