class_name DayReport
extends RefCounted
## Counts what happens while your shop is open.

## Material -> how many you sold, and material -> money it earned.
var sold: Dictionary[ItemData, int] = {}
var earned: Dictionary[ItemData, int] = {}
var visitors: int = 0
## Left because of your prices.
var found_too_expensive: int = 0
## Left because nobody served them.
var gave_up: int = 0
var new_requests: int = 0
## Money you spent at the market.
var spent: int = 0


func add_sale(item: ItemData, price: int) -> void:
	sold[item] = sold.get(item, 0) + 1
	earned[item] = earned.get(item, 0) + price


func total() -> int:
	var sum: int = 0
	for money: int in earned.values():
		sum += money
	return sum


## What the same materials would have earned at their normal price.
func normal_total() -> int:
	var sum: int = 0
	for item: ItemData in sold:
		sum += item.price * sold[item]
	return sum
