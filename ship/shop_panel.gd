extends CanvasLayer
## The shop window. It is open for a limited time.

signal closed

## How long the shop stays open, in seconds.
@export var open_seconds: float = 30.0

@onready var timer: Timer = $Timer
@onready var time_label: Label = $Panel/Margin/Rows/Time
@onready var item_rows: VBoxContainer = $Panel/Margin/Rows/Items
@onready var close_button: Button = $Panel/Margin/Rows/Close


func _ready() -> void:
	hide()
	timer.timeout.connect(close)
	close_button.pressed.connect(close)


func open() -> void:
	show()
	timer.start(open_seconds)
	refresh()


func close() -> void:
	timer.stop()
	hide()
	closed.emit()


func _process(_delta: float) -> void:
	if visible:
		time_label.text = "Closing in %d s" % ceili(timer.time_left)


## Rebuilds the list: one row for each material you own.
## "selected_row" is the row to select afterwards.
func refresh(selected_row: int = 0) -> void:
	for row: Node in item_rows.get_children():
		item_rows.remove_child(row)
		row.queue_free()

	if GameState.storage.is_empty():
		var empty_label: Label = Label.new()
		empty_label.text = "Nothing left to sell."
		item_rows.add_child(empty_label)
		close_button.grab_focus()
		return

	for item: ItemData in GameState.storage:
		var button: Button = Button.new()
		button.text = "Sell 1 %s for %d  (you have %d)" % [item.display_name, item.price, GameState.storage[item]]
		# bind() tells the function which item and row this button is for.
		button.pressed.connect(_on_sell_pressed.bind(item, item_rows.get_child_count()))
		item_rows.add_child(button)
	# The last row may just have sold out, so don't go past the end.
	selected_row = mini(selected_row, item_rows.get_child_count() - 1)
	(item_rows.get_child(selected_row) as Button).grab_focus()


func _on_sell_pressed(item: ItemData, row: int) -> void:
	GameState.sell(item)
	refresh(row)
