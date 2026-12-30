extends Node2D
## Your ship: sell what you found, then leave for the next mission.

@onready var player: Player = $Player
@onready var mission_zone: InteractZone = $MissionZone
@onready var shop_zone: InteractZone = $ShopZone
@onready var shop_panel: CanvasLayer = $ShopPanel
@onready var message: Label = $Message
@onready var camera: Camera2D = $Camera


func _ready() -> void:
	# The ship fits on one screen, so use its fixed camera, not the player's.
	camera.make_current()
	mission_zone.used.connect(_on_mission_used)
	shop_zone.used.connect(_on_shop_used)
	shop_panel.closed.connect(_on_shop_closed)
	if GameState.can_open_shop:
		message.text = "Welcome back! Open your shop at the counter."


func _on_mission_used() -> void:
	get_tree().change_scene_to_file("res://missions/mining/mining_level.tscn")


func _on_shop_used() -> void:
	if not GameState.can_open_shop:
		message.text = "The shop opens again after your next mission."
		return
	GameState.can_open_shop = false
	message.text = ""
	# Stop the ship while the shop is open, so the keys only control the shop.
	set_ship_active(false)
	shop_panel.open()


func _on_shop_closed() -> void:
	set_ship_active(true)
	message.text = "Shop closed. Unsold materials stay on the ship."


func set_ship_active(active: bool) -> void:
	player.set_physics_process(active)
	mission_zone.set_process_unhandled_input(active)
	shop_zone.set_process_unhandled_input(active)
