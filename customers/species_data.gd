class_name SpeciesData
extends Resource
## One alien species. Each .tres file in this folder is one species.
## Open a .tres file in Godot to change it without touching code.

## How a customer feels about a price, from happiest to angriest.
enum Reaction { BARGAIN, FAIR, TOO_EXPENSIVE, OUTRAGEOUS }

@export var display_name: String = "New species"
## Tints the picture, so each species looks different.
@export var color: Color = Color.WHITE
## The materials this species pays more for.
@export var favorites: Array[ItemData] = []
## 1.5 means they pay 50% more for a favorite.
@export var favorite_bonus: float = 1.5


## The most this species accepts to pay.
func max_price(item: ItemData) -> int:
	if item in favorites:
		return roundi(item.price * favorite_bonus)
	return item.price


func react(item: ItemData, price: int) -> Reaction:
	# 1.0 means the price is exactly the most they accept to pay.
	var ratio: float = float(price) / max_price(item)
	if ratio <= 0.7:
		return Reaction.BARGAIN
	if ratio <= 1.0:
		return Reaction.FAIR
	if ratio <= 1.4:
		return Reaction.TOO_EXPENSIVE
	return Reaction.OUTRAGEOUS


## Customers buy when the price is fair or better.
static func buys(reaction: Reaction) -> bool:
	return reaction == Reaction.BARGAIN or reaction == Reaction.FAIR
