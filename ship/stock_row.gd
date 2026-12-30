class_name StockRow
extends HBoxContainer
## One line of the stock window: how many to sell, and at what price.

var item: ItemData = null
var shop: Shop = null

@onready var name_label: Label = $Name
@onready var less_button: Button = $Less
@onready var amount_label: Label = $Amount
@onready var more_button: Button = $More
@onready var all_button: Button = $All
@onready var cheaper_button: Button = $Cheaper
@onready var price_label: Label = $Price
@onready var pricier_button: Button = $Pricier
@onready var reaction_label: Label = $Reaction


func _ready() -> void:
	# bind() gives the function its value in advance.
	less_button.pressed.connect(change_amount.bind(-1))
	more_button.pressed.connect(change_amount.bind(1))
	all_button.pressed.connect(change_amount.bind(9999))
	cheaper_button.pressed.connect(change_price.bind(-1))
	pricier_button.pressed.connect(change_price.bind(1))
	# Customers can take things while this window is open.
	shop.stock_changed.connect(refresh)
	refresh()


func change_amount(change: int) -> void:
	shop.change_amount(item, change)


## Expensive materials change in bigger steps, about 10% each time.
func change_price(direction: int) -> void:
	var step: int = maxi(1, roundi(item.price * 0.1))
	GameState.set_price(item, GameState.price_of(item) + step * direction)
	refresh()


func refresh() -> void:
	name_label.text = item.display_name
	amount_label.text = "%d / %d" % [shop.amount_for_sale(item), GameState.storage.get(item, 0)]
	price_label.text = str(GameState.price_of(item))
	reaction_label.text = shop.last_reactions.get(item, "")
