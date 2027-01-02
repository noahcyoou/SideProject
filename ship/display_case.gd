extends Node2D
## The glass case. It shows what you put on sale.

const GEM: Texture2D = preload("res://items/gem.png")
const SLOT_WIDTH: float = 38.0
const CASE_WIDTH: float = 148.0

@export var shop: Shop

@onready var slots: Node2D = $Slots


func _ready() -> void:
	shop.stock_changed.connect(refresh)


func refresh() -> void:
	for slot: Node in slots.get_children():
		slot.queue_free()

	var x: float = 10.0
	# With many materials, they move closer together to fit behind the glass.
	var width: float = minf(SLOT_WIDTH, CASE_WIDTH / maxi(shop.for_sale.size(), 1))
	for item: ItemData in shop.for_sale:
		var gem: Sprite2D = Sprite2D.new()
		gem.texture = GEM
		gem.modulate = item.color
		gem.position = Vector2(x, 13.0)
		slots.add_child(gem)

		var label: Label = Label.new()
		label.text = "x%d" % shop.for_sale[item]
		label.add_theme_font_size_override("font_size", 12)
		label.position = Vector2(x + 6.0, 4.0)
		slots.add_child(label)
		x += width
