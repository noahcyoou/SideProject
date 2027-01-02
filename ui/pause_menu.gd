class_name PauseMenu
extends CanvasLayer
## The menu that opens with Esc. The whole game stands still behind it.
## Choosing a button on the left shows its page on the right.
## It is the first node of a scene on purpose: the other windows get the Esc key before it.

const ICON: Texture2D = preload("res://items/gem.png")
const FADED: Color = Color(1.0, 1.0, 1.0, 0.5)
const GOLD: Color = Color(1.0, 0.85, 0.4)
const GREEN: Color = Color(0.5, 1.0, 0.5)

## The mine turns this off while you die or teleport.
var can_open: bool = true
## The ship fills this in, so the menu knows when your shop is open.
var shop: Shop = null
## The button that waits for a second press, or null.
var asked: Button = null
## What was selected in the window behind, to give it back.
var old_focus: Control = null

@onready var resume_button: Button = $Panel/Columns/Buttons/Resume
@onready var inventory_button: Button = $Panel/Columns/Buttons/Inventory
@onready var gear_button: Button = $Panel/Columns/Buttons/Gear
@onready var mission_button: Button = $Panel/Columns/Buttons/Mission
@onready var map_button: Button = $Panel/Columns/Buttons/Map
@onready var controls_button: Button = $Panel/Columns/Buttons/Controls
@onready var settings_button: Button = $Panel/Columns/Buttons/Settings
@onready var give_up_button: Button = $Panel/Columns/Buttons/GiveUp
@onready var quit_button: Button = $Panel/Columns/Buttons/Quit

@onready var pages: MarginContainer = $Panel/Columns/Pages
@onready var inventory_page: Control = $Panel/Columns/Pages/Inventory
@onready var gear_page: VBoxContainer = $Panel/Columns/Pages/Gear
@onready var mission_page: VBoxContainer = $Panel/Columns/Pages/Mission
@onready var map_page: Control = $Panel/Columns/Pages/Map
@onready var controls_page: Control = $Panel/Columns/Pages/Controls
@onready var settings_page: Control = $Panel/Columns/Pages/Settings
## Explains what "Give up" and "Quit to title" do, before you press them.
@onready var warning_page: Label = $Panel/Columns/Pages/Warning

@onready var backpack_list: VBoxContainer = $Panel/Columns/Pages/Inventory/Backpack
@onready var ship_list: VBoxContainer = $Panel/Columns/Pages/Inventory/Ship
@onready var map: MineMap = $Panel/Columns/Pages/Map/Picture
@onready var legend: Label = $Panel/Columns/Pages/Map/Legend
@onready var full_screen_switch: CheckButton = $Panel/Columns/Pages/Settings/FullScreen
@onready var away_switch: CheckButton = $Panel/Columns/Pages/Settings/PauseWhenAway


func _ready() -> void:
	hide()
	resume_button.pressed.connect(close)
	# With the arrows or with the mouse: both show the page.
	inventory_button.focus_entered.connect(show_page.bind(inventory_page))
	gear_button.focus_entered.connect(show_page.bind(gear_page))
	mission_button.focus_entered.connect(show_page.bind(mission_page))
	map_button.focus_entered.connect(show_page.bind(map_page))
	controls_button.focus_entered.connect(show_page.bind(controls_page))
	settings_button.focus_entered.connect(show_page.bind(settings_page))
	settings_button.pressed.connect(full_screen_switch.grab_focus)
	full_screen_switch.toggled.connect(_on_full_screen_toggled)
	away_switch.toggled.connect(_on_away_toggled)
	for button: Button in [give_up_button, quit_button]:
		button.focus_entered.connect(show_warning.bind(button))
		button.focus_exited.connect(forget_question)
	give_up_button.pressed.connect(_on_give_up_pressed)
	quit_button.pressed.connect(_on_quit_pressed)


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"):
		return
	if visible:
		get_viewport().set_input_as_handled()
		close()
	elif can_open:
		get_viewport().set_input_as_handled()
		open()


## Godot sends messages like this one to every node. Here: you clicked on another window.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready():
		if Settings.pause_when_away and can_open and not visible:
			open()


func open() -> void:
	# Everything stops: enemies, customers, timers. Only this menu keeps working,
	# because its process mode is "Always".
	get_tree().paused = true
	old_focus = get_viewport().gui_get_focus_owner()
	fill_list(backpack_list, "Backpack %d/%d" % [GameState.places_used(), GameState.backpack_size()], GameState.backpack)
	if GameState.owns(GameState.MEDKIT):
		add_text(backpack_list, "+ Medkit: hold F to use it", GREEN)
	fill_list(ship_list, "Safe on your ship", GameState.storage)
	fill_gear()
	fill_mission()
	legend.text = "White: your cave    Blinking dot: you    Green: the ship\nBlue: visited    Grey: not visited\nRed: the boss    Yellow: a chest"
	if not is_in_mission():
		legend.text = "The map shows the caves during a mission."
	full_screen_switch.set_pressed_no_signal(Settings.full_screen)
	away_switch.set_pressed_no_signal(Settings.pause_when_away)
	give_up_button.visible = is_in_mission()
	forget_question()
	show_page(inventory_page)
	show()
	resume_button.grab_focus()


func close() -> void:
	hide()
	get_tree().paused = false
	if is_instance_valid(old_focus) and old_focus.is_visible_in_tree():
		old_focus.grab_focus()
	old_focus = null


func show_page(page: Control) -> void:
	for other: Control in pages.get_children():
		other.visible = other == page


func is_in_mission() -> bool:
	return not map.rooms.is_empty()


# --- Inventory, gear and mission ---

## Writes a title, one line for each material, and what it is all worth.
func fill_list(list: VBoxContainer, title: String, items: Dictionary[ItemData, int]) -> void:
	clear(list)
	add_text(list, title)
	if items.is_empty():
		add_text(list, "Nothing yet", FADED)
		return
	var worth: int = 0
	for item: ItemData in items:
		worth += items[item] * GameState.price_of(item)
		var line: HBoxContainer = HBoxContainer.new()
		var icon: TextureRect = TextureRect.new()
		icon.texture = ICON
		icon.modulate = item.color
		icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		line.add_child(icon)
		add_text(line, "%s x%d" % [item.display_name, items[item]])
		list.add_child(line)
	add_text(list, "Worth about %d" % worth, GOLD)


## Two lines for each piece of gear: its version, what it gives, and the next big step.
func fill_gear() -> void:
	clear(gear_page)
	for upgrade: UpgradeData in GameState.ALL_UPGRADES:
		if not GameState.is_for_sale(upgrade):
			continue
		var step: int = GameState.upgrade_step(upgrade)
		var version: int = GameState.upgrade_version(upgrade)
		add_text(gear_page, "%s    %s: %s" % [upgrade.names[version], upgrade.effect, UpgradeData.pretty(upgrade.values[step])])
		if step >= upgrade.max_steps():
			add_text(gear_page, "    Fully upgraded", GREEN)
		else:
			add_text(gear_page, "    Step %d of %d to %s" % [step % UpgradeData.STEPS, UpgradeData.STEPS, upgrade.names[version + 1]], FADED)


func fill_mission() -> void:
	clear(mission_page)
	var mission: MissionData = GameState.current_mission
	if mission == null:
		add_text(mission_page, "No mission now. Choose one at the bulletin board.")
	else:
		var found: int = GameState.backpack_count()
		add_text(mission_page, mission.title)
		if found >= mission.goal:
			add_text(mission_page, "Goal reached: %d/%d. Now get back alive!" % [found, mission.goal], GREEN)
		else:
			add_text(mission_page, "Goal: bring back %d materials (%d/%d)" % [mission.goal, found, mission.goal])
		add_text(mission_page, "Reward: +%d XP" % GameState.mission_xp(mission), GOLD)
	add_text(mission_page, "")
	add_text(mission_page, "Customer requests")
	if GameState.requests.is_empty():
		add_text(mission_page, "None yet", FADED)
	for request: CustomerRequest in GameState.requests:
		# What you carry counts too, so you know if you can go home.
		var owned: int = GameState.storage.get(request.item, 0) + GameState.backpack.get(request.item, 0)
		var text: String = "%s: %d %s (you have %d), %d money" % [request.customer, request.amount, request.item.display_name, owned, request.money]
		add_text(mission_page, text, GREEN if owned >= request.amount else Color.WHITE)


func clear(list: VBoxContainer) -> void:
	for line: Node in list.get_children():
		list.remove_child(line)
		line.queue_free()


func add_text(parent: Node, text: String, color: Color = Color.WHITE) -> void:
	var label: Label = Label.new()
	label.text = text
	label.modulate = color
	parent.add_child(label)


# --- Settings ---

func _on_full_screen_toggled(is_on: bool) -> void:
	Settings.full_screen = is_on
	Settings.save_and_apply()


func _on_away_toggled(is_on: bool) -> void:
	Settings.pause_when_away = is_on
	Settings.save_and_apply()


# --- Giving up and quitting ---

func show_warning(button: Button) -> void:
	if button == give_up_button:
		warning_page.text = "Stop this mission now.\n\nYou wake up on your ship, but you lose everything in your backpack, like when you die."
	elif is_in_mission():
		warning_page.text = "Go back to the title screen.\n\nYou are in a mission: quitting is giving up, so you lose everything in your backpack."
	elif shop != null and shop.is_open:
		warning_page.text = "Save and go back to the title screen.\n\nYour shop is open: quitting ends this day. What you didn't sell stays on your ship."
	else:
		warning_page.text = "Save and go back to the title screen."
	show_page(warning_page)


## True on the second press. The first one only asks.
func is_sure(button: Button) -> bool:
	if asked == button:
		return true
	asked = button
	button.text = "Sure? Again!"
	return false


func forget_question() -> void:
	asked = null
	give_up_button.text = "Give up"
	quit_button.text = "Quit to title"


func _on_give_up_pressed() -> void:
	if not is_sure(give_up_button):
		return
	GameState.fail_mission("You gave up")
	leave("res://ship/ship.tscn")


func _on_quit_pressed() -> void:
	var loses_something: bool = is_in_mission() or (shop != null and shop.is_open)
	if loses_something and not is_sure(quit_button):
		return
	if is_in_mission():
		GameState.fail_mission("You gave up")
	GameState.save_game()
	leave("res://main/main.tscn")


func leave(scene_path: String) -> void:
	can_open = false
	close()
	get_tree().change_scene_to_file(scene_path)
