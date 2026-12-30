extends CanvasLayer
## The bulletin board: choose a mission, or deliver what customers asked for.

signal closed
signal mission_chosen(mission: MissionData)

## The missions on the board. Add your own .tres files here.
@export var missions: Array[MissionData] = []

@onready var mission_rows: VBoxContainer = $Panel/Rows/Scroll/Lists/Missions
@onready var request_rows: VBoxContainer = $Panel/Rows/Scroll/Lists/Requests
@onready var close_button: Button = $Panel/Rows/Close


func _ready() -> void:
	hide()
	close_button.pressed.connect(close)


func open() -> void:
	show()
	refresh()


func close() -> void:
	hide()
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func refresh() -> void:
	clear(mission_rows)
	clear(request_rows)

	for mission: MissionData in missions:
		var button: Button = Button.new()
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		if GameState.level >= mission.required_level:
			button.text = "%s: bring back %d materials, +%d XP\n%s" % [mission.title, mission.goal, mission.xp, mission.description]
			button.pressed.connect(_on_mission_pressed.bind(mission))
		else:
			button.text = "%s: unlocks at level %d" % [mission.title, mission.required_level]
			button.disabled = true
			button.focus_mode = Control.FOCUS_NONE
		mission_rows.add_child(button)

	for request: CustomerRequest in GameState.requests:
		var owned: int = GameState.storage.get(request.item, 0)
		var button: Button = Button.new()
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.text = "%s wants %d %s (you have %d): %d money, +%d XP" % [request.customer, request.amount, request.item.display_name, owned, request.money, request.xp]
		if owned >= request.amount:
			button.text = "DELIVER  " + button.text
			button.pressed.connect(_on_request_pressed.bind(request))
		else:
			button.disabled = true
			button.focus_mode = Control.FOCUS_NONE
		request_rows.add_child(button)

	if GameState.requests.is_empty():
		var label: Label = Label.new()
		label.text = "No requests yet. Customers leave them when your shop is open."
		request_rows.add_child(label)

	select_first_button()


func select_first_button() -> void:
	for button: Node in mission_rows.get_children():
		if button is Button and not button.disabled:
			button.grab_focus()
			return
	close_button.grab_focus()


func clear(rows: VBoxContainer) -> void:
	for row: Node in rows.get_children():
		rows.remove_child(row)
		row.queue_free()


func _on_mission_pressed(mission: MissionData) -> void:
	mission_chosen.emit(mission)


func _on_request_pressed(request: CustomerRequest) -> void:
	GameState.deliver(request)
	GameState.save_game()
	refresh()
