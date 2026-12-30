extends Node
## Remembers everything that must survive when the scene changes,
## and saves it to a file. Any script can use it by writing "GameState".

## Sent whenever something here changes, so the screen can update itself.
signal changed

const BACKPACK_SIZE: int = 12
const MAX_REQUESTS: int = 3
const BASE_HEARTS: int = 4
## A good sleep gives one more heart and 25% more XP on the next mission.
const RESTED_BONUS: float = 1.25

## "user://" is a folder Godot keeps for each game, outside the project.
var save_path: String = "user://save.json"

var money: int = 0
var day: int = 1
var level: int = 1
## XP earned since the last level up.
var xp: int = 0

## What you carry during a mission: material -> how many.
var backpack: Dictionary[ItemData, int] = {}
## What is safe on the ship, ready to sell.
var storage: Dictionary[ItemData, int] = {}
## The prices you chose. Materials without one use their normal price.
var prices: Dictionary[ItemData, int] = {}
var requests: Array[CustomerRequest] = []

## You can open the shop, and sleep, once after each mission.
var can_open_shop: bool = false
var can_sleep: bool = false
var is_rested: bool = false

var current_mission: MissionData = null
## What happened in the last mission, to show on the ship.
var mission_report: String = ""


# --- Materials ---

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


## Takes materials from the ship. Returns false when there are not enough.
func remove_from_storage(item: ItemData, amount: int) -> bool:
	if storage.get(item, 0) < amount:
		return false
	storage[item] -= amount
	if storage[item] == 0:
		storage.erase(item)
	changed.emit()
	return true


# --- Shop ---

func price_of(item: ItemData) -> int:
	return prices.get(item, item.price)


func set_price(item: ItemData, price: int) -> void:
	prices[item] = clampi(price, 1, 999)
	changed.emit()


## Sells one item. Returns false when there is none left.
func sell(item: ItemData, price: int) -> bool:
	if not remove_from_storage(item, 1):
		return false
	money += price
	changed.emit()
	return true


# --- Requests ---

## Returns false when the board is already full.
func add_request(request: CustomerRequest) -> bool:
	if requests.size() >= MAX_REQUESTS:
		return false
	requests.append(request)
	changed.emit()
	return true


## Gives the materials and gets the reward. Returns false when you don't have enough.
func deliver(request: CustomerRequest) -> bool:
	if request not in requests or not remove_from_storage(request.item, request.amount):
		return false
	requests.erase(request)
	money += request.money
	add_xp(request.xp)
	return true


# --- Missions, XP and sleep ---

## Moves everything from the backpack to the ship, and gives XP if you reached the goal.
func finish_mission() -> void:
	var found: int = backpack_count()
	for item: ItemData in backpack:
		storage[item] = storage.get(item, 0) + backpack[item]
	backpack.clear()

	if current_mission != null:
		if found >= current_mission.goal:
			var earned: int = current_mission.xp
			if is_rested:
				earned = roundi(earned * RESTED_BONUS)
			mission_report = "Mission complete! +%d XP" % earned
			if add_xp(earned):
				mission_report += "   LEVEL UP! You are level %d" % level
		else:
			mission_report = "Goal not reached (%d/%d), so no XP this time." % [found, current_mission.goal]

	is_rested = false
	current_mission = null
	can_open_shop = true
	can_sleep = true
	changed.emit()


## You ran out of health: you lose what you were carrying, and nothing else.
func fail_mission() -> void:
	var lost: int = backpack_count()
	backpack.clear()
	mission_report = "You passed out and lost %d materials. Your money and XP are safe." % lost
	is_rested = false
	current_mission = null
	can_open_shop = true
	can_sleep = true
	changed.emit()


## Health is counted in half hearts, so 4 hearts is 8.
func max_health() -> int:
	var hearts: int = BASE_HEARTS
	if is_rested:
		hearts += 1
	return hearts * 2


## Each level needs more XP than the one before.
func xp_for_next_level() -> int:
	return 50 * level


## Returns true when you gained at least one level.
func add_xp(amount: int) -> bool:
	var old_level: int = level
	xp += amount
	while xp >= xp_for_next_level():
		xp -= xp_for_next_level()
		level += 1
	changed.emit()
	return level > old_level


func sleep() -> void:
	day += 1
	is_rested = true
	can_sleep = false
	changed.emit()


# --- Saving ---

func has_save() -> bool:
	return FileAccess.file_exists(save_path)


## Goes back to the start. The old save stays until the next save_game().
func new_game() -> void:
	from_data({})


func save_game() -> bool:
	# Write a second file first, then swap them. If the game stops halfway,
	# the old save is still there.
	var temporary_path: String = save_path + ".tmp"
	var file: FileAccess = FileAccess.open(temporary_path, FileAccess.WRITE)
	if file == null:
		push_warning("Could not save the game.")
		return false
	file.store_string(JSON.stringify(to_data(), "\t"))
	file.close()
	return DirAccess.rename_absolute(temporary_path, save_path) == OK


## Returns false when there is no save, or when it can't be read.
func load_game() -> bool:
	if not has_save():
		return false
	var json: JSON = JSON.new()
	var error: Error = json.parse(FileAccess.get_file_as_string(save_path))
	if error != OK or not json.data is Dictionary:
		# Keep the damaged file under another name instead of losing it.
		DirAccess.rename_absolute(save_path, save_path + ".broken")
		return false
	from_data(json.data)
	return true


## Turns the game into simple values that fit in a text file.
func to_data() -> Dictionary:
	var request_list: Array[Dictionary] = []
	for request: CustomerRequest in requests:
		request_list.append({
			"customer": request.customer,
			"item": request.item.resource_path,
			"amount": request.amount,
			"money": request.money,
			"xp": request.xp,
		})
	return {
		"version": 1,
		"money": money,
		"day": day,
		"level": level,
		"xp": xp,
		"storage": items_to_data(storage),
		"prices": items_to_data(prices),
		"requests": request_list,
		"can_open_shop": can_open_shop,
		"can_sleep": can_sleep,
		"is_rested": is_rested,
	}


## The opposite of to_data(). Anything missing gets its starting value.
func from_data(data: Dictionary) -> void:
	money = data.get("money", 0)
	day = data.get("day", 1)
	level = data.get("level", 1)
	xp = data.get("xp", 0)
	storage = items_from_data(data.get("storage", {}))
	prices = items_from_data(data.get("prices", {}))
	can_open_shop = data.get("can_open_shop", false)
	can_sleep = data.get("can_sleep", false)
	is_rested = data.get("is_rested", false)

	requests.clear()
	for entry: Dictionary in data.get("requests", []):
		var item: ItemData = load_item(entry["item"])
		if item == null:
			continue
		var request: CustomerRequest = CustomerRequest.new()
		request.customer = entry["customer"]
		request.item = item
		request.amount = entry["amount"]
		request.money = entry["money"]
		request.xp = entry["xp"]
		requests.append(request)

	backpack.clear()
	current_mission = null
	mission_report = ""
	changed.emit()


## A text file can't hold a material, so we write its file path instead.
func items_to_data(items: Dictionary[ItemData, int]) -> Dictionary:
	var data: Dictionary = {}
	for item: ItemData in items:
		data[item.resource_path] = items[item]
	return data


func items_from_data(data: Dictionary) -> Dictionary[ItemData, int]:
	var items: Dictionary[ItemData, int] = {}
	for path: String in data:
		var item: ItemData = load_item(path)
		if item != null:
			items[item] = int(data[path])
	return items


## Returns null when the material no longer exists in the game.
func load_item(path: String) -> ItemData:
	if not path.begins_with("res://items/") or not ResourceLoader.exists(path):
		return null
	return load(path) as ItemData
