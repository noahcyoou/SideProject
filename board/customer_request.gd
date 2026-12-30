class_name CustomerRequest
extends RefCounted
## A customer wants some materials, and pays well for them.

var customer: String = ""
var item: ItemData = null
var amount: int = 1
var money: int = 0
var xp: int = 0


## Invents a request that suits this species.
static func create(species: SpeciesData) -> CustomerRequest:
	var request: CustomerRequest = CustomerRequest.new()
	request.customer = species.display_name
	request.item = species.favorites.pick_random()
	request.amount = randi_range(2, 4)
	# Better than the best price in the shop, because you have to find it.
	request.money = roundi(species.max_price(request.item) * request.amount * 1.25)
	request.xp = request.amount * 5
	return request
