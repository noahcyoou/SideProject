extends Node
## Remembers everything that must survive when the scene changes.
## Any script can use it by writing "GameState".

## Sent whenever money or materials change, so the screen can update itself.
signal changed

const BACKPACK_SIZE: int = 12

var money: int = 0
## What you carry during a mission: material -> how many.
var backpack: Dictionary[ItemData, int] = {}
## What is safe on the ship, ready to sell.
var storage: Dictionary[ItemData, int] = {}
## You can open the shop once after each mission.
var can_open_shop: bool = false


func backpack_count() -> int:
	var total: int = 0
	for amount: int in backpack.values():
		total += amount
	return total


func is_backpack_full() -> bool:
	return backpack_count() >= BACKPACK_SIZE


## Returns false when there is no room left.
func add_to_backpack(item: ItemData) -> bool:
	if is_backpack_full():
		return false
	backpack[item] = backpack.get(item, 0) + 1
	changed.emit()
	return true


## Moves everything from the backpack to the ship.
func finish_mission() -> void:
	for item: ItemData in backpack:
		storage[item] = storage.get(item, 0) + backpack[item]
	backpack.clear()
	can_open_shop = true
	changed.emit()


## Sells one item. Returns false when there is none left.
func sell(item: ItemData) -> bool:
	if storage.get(item, 0) <= 0:
		return false
	storage[item] -= 1
	if storage[item] == 0:
		storage.erase(item)
	money += item.price
	changed.emit()
	return true
