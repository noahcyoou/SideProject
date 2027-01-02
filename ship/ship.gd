extends Node2D
## Your ship: read the board, sell what you found, visit the market, and sleep.

@onready var player: Player = $Player
@onready var board_zone: InteractZone = $BoardZone
@onready var shop_zone: InteractZone = $ShopZone
@onready var case_zone: InteractZone = $CaseZone
@onready var bed_zone: InteractZone = $BedZone
@onready var market_zone: InteractZone = $MarketZone
@onready var shop: Shop = $Shop
@onready var pause_menu: PauseMenu = $PauseMenu
@onready var market: Market = $Market
@onready var stock_panel: CanvasLayer = $StockPanel
@onready var board_panel: CanvasLayer = $BoardPanel
@onready var report_panel: CanvasLayer = $ReportPanel
@onready var message: Label = $Message
@onready var camera: Camera2D = $Camera
@onready var night: ColorRect = $Night/Dark

var is_in_market: bool = false


func _ready() -> void:
	# The ship fits on one screen, so use its fixed camera, not the player's.
	camera.make_current()
	board_zone.used.connect(_on_board_used)
	shop_zone.used.connect(_on_shop_used)
	case_zone.used.connect(_on_case_used)
	bed_zone.used.connect(_on_bed_used)
	market_zone.used.connect(enter_market)
	market.setup(shop)
	pause_menu.shop = shop
	market.left.connect(leave_market)
	shop.hours_ended.connect(_on_hours_ended)
	shop.message.connect(show_message)
	shop.closed.connect(_on_shop_closed)
	report_panel.closed.connect(set_ship_active.bind(true))
	stock_panel.closed.connect(set_ship_active.bind(true))
	board_panel.closed.connect(set_ship_active.bind(true))
	board_panel.mission_chosen.connect(_on_mission_chosen)

	if not GameState.mission_report.is_empty():
		message.text = GameState.mission_report
		GameState.mission_report = ""
	elif GameState.can_open_shop:
		message.text = "Welcome back! Fill your display case, then open your shop."
	# Every time you arrive on the ship, the game is saved.
	GameState.save_game()


func show_message(text: String) -> void:
	message.text = text


func _on_board_used() -> void:
	if shop.is_open:
		message.text = "Close your shop at the display case first."
		return
	set_ship_active(false)
	board_panel.open()


func _on_mission_chosen(mission: MissionData) -> void:
	GameState.current_mission = mission
	get_tree().change_scene_to_file(mission.scene)


func _on_shop_used() -> void:
	if shop.has_customer_waiting():
		shop.serve()
		message.text = ""
	elif shop.is_open:
		message.text = "Nobody is at the register. You can close early at the display case."
	elif not GameState.can_open_shop:
		message.text = "The shop opens again after your next mission."
	elif shop.for_sale.is_empty() and not GameState.storage.is_empty():
		message.text = "Put something in the display case first."
	else:
		shop.open()


func _on_case_used() -> void:
	if not shop.is_open and not GameState.can_open_shop:
		message.text = "The shop opens again after your next mission."
		return
	set_ship_active(false)
	stock_panel.open(shop)


# --- The market ---

func enter_market() -> void:
	if not shop.is_open or shop.hours_timer.is_stopped():
		message.text = "The market has the same hours as your shop."
		if GameState.can_open_shop:
			message.text += " Open yours first."
		return
	is_in_market = true
	set_ship_active(false)
	player.position = market.position + market.entrance.position
	market.camera.make_current()
	market.set_active(true)


func leave_market() -> void:
	is_in_market = false
	market.close_shop()
	market.set_active(false)
	player.position = market_zone.position + Vector2(0, -32)
	camera.make_current()
	set_ship_active(true)


func _on_hours_ended() -> void:
	if is_in_market:
		leave_market()


func _on_shop_closed(report: DayReport) -> void:
	GameState.save_game()
	# The day can end while you are changing prices.
	if stock_panel.visible:
		stock_panel.close()
	set_ship_active(false)
	report_panel.open(report)


func _on_bed_used() -> void:
	if shop.is_open:
		message.text = "Close your shop at the display case first."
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
	case_zone.set_process_unhandled_input(active)
	bed_zone.set_process_unhandled_input(active)
	market_zone.set_process_unhandled_input(active)
