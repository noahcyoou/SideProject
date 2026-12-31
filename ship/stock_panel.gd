extends CanvasLayer
## The window where you choose what to sell, and at what price.

signal closed

const ROW_SCENE: PackedScene = preload("res://ship/stock_row.tscn")

var shop: Shop = null
var was_warned: bool = false

@onready var title: Label = $Panel/Rows/Title
@onready var item_rows: VBoxContainer = $Panel/Rows/Scroll/Items
@onready var hint: Label = $Panel/Rows/Hint
@onready var main_button: Button = $Panel/Rows/Buttons/Main
@onready var close_shop_button: Button = $Panel/Rows/Buttons/CloseShop


func _ready() -> void:
	hide()
	main_button.pressed.connect(_on_main_pressed)
	close_shop_button.pressed.connect(_on_close_shop_pressed)


func open(new_shop: Shop) -> void:
	shop = new_shop
	was_warned = false
	title.text = "Your shop is open" if shop.is_open else "What goes in the display case?"
	main_button.text = "Back" if shop.is_open else "Open the shop"
	close_shop_button.visible = shop.is_open
	hint.text = "Arrows: choose    Enter: press    Esc: back"
	show()

	for row: Node in item_rows.get_children():
		item_rows.remove_child(row)
		row.queue_free()
	for item: ItemData in GameState.storage:
		var row: StockRow = ROW_SCENE.instantiate()
		row.item = item
		row.shop = shop
		item_rows.add_child(row)

	if item_rows.get_child_count() > 0:
		(item_rows.get_child(0) as StockRow).more_button.grab_focus()
	else:
		hint.text = "You have nothing to sell, but a customer may still visit."
		main_button.grab_focus()


func close() -> void:
	hide()
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func _on_main_pressed() -> void:
	if not shop.is_open:
		# Opening with empty shelves by mistake would waste the day, so ask first.
		if shop.for_sale.is_empty() and not GameState.storage.is_empty() and not was_warned:
			was_warned = true
			hint.text = "Nothing is on sale. Press again to open just for the market."
			return
		shop.open()
	close()


func _on_close_shop_pressed() -> void:
	close()
	shop.close()
