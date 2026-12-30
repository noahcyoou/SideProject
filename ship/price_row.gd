class_name PriceRow
extends HBoxContainer
## One line of the shop: a material, its price, and buttons to change it.

var item: ItemData = null

@onready var name_label: Label = $Name
@onready var minus_button: Button = $Minus
@onready var price_label: Label = $Price
@onready var plus_button: Button = $Plus
@onready var reaction_label: Label = $Reaction


func _ready() -> void:
	minus_button.pressed.connect(change_price.bind(-1))
	plus_button.pressed.connect(change_price.bind(1))
	GameState.changed.connect(refresh)
	refresh()


## Expensive materials change in bigger steps, about 10% each time.
func change_price(direction: int) -> void:
	var step: int = maxi(1, roundi(item.price * 0.1))
	GameState.set_price(item, GameState.price_of(item) + step * direction)


func refresh() -> void:
	name_label.text = "%s x%d" % [item.display_name, GameState.storage.get(item, 0)]
	price_label.text = str(GameState.price_of(item))


func show_reaction(text: String, color: Color) -> void:
	reaction_label.text = text
	reaction_label.modulate = color
