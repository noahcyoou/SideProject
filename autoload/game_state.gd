extends Node
## Remembers everything that must survive when the scene changes,
## and saves it to a file. Any script can use it by writing "GameState".

## Sent whenever something here changes, so the screen can update itself.
signal changed

const MAX_REQUESTS: int = 3
## A good sleep gives one more heart and 25% more XP on the next mission.
const RESTED_BONUS: float = 1.25

const DRILL_POWER: UpgradeData = preload("res://upgrades/drill_power.tres")
const DRILL_SPEED: UpgradeData = preload("res://upgrades/drill_speed.tres")
const SUIT: UpgradeData = preload("res://upgrades/suit.tres")
const BOOTS: UpgradeData = preload("res://upgrades/boots.tres")
const BACKPACK: UpgradeData = preload("res://upgrades/backpack.tres")
const DISPLAY_CASE: UpgradeData = preload("res://upgrades/display_case.tres")
## Only for sale once you have crafted the raygun.
const RAYGUN_POWER: UpgradeData = preload("res://upgrades/raygun_power.tres")
const ALL_UPGRADES: Array[UpgradeData] = [DRILL_POWER, DRILL_SPEED, RAYGUN_POWER, SUIT, BOOTS, BACKPACK, DISPLAY_CASE]

const RAYGUN: RecipeData = preload("res://crafting/raygun.tres")
const MEDKIT: RecipeData = preload("res://crafting/medkit.tres")
const ALL_RECIPES: Array[RecipeData] = [RAYGUN, MEDKIT]

## Enemies grow with your raygun. 0.1 means 10% more, as soon as you own one...
const ENEMY_HEALTH_START: float = 0.1
const ENEMY_SPEED_START: float = 0.05
## ...then this much more for each small step you buy...
const ENEMY_HEALTH_STEP: float = 0.04
const ENEMY_SPEED_STEP: float = 0.01
## ...and their hits hurt this much more with each new version.
const ENEMY_DAMAGE_VERSION: float = 0.25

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
## Upgrade -> how many steps you bought. You never lose these.
var upgrades: Dictionary[UpgradeData, int] = {}
## What you crafted and still have.
var crafted: Array[RecipeData] = []

## You can open the shop, and sleep, once after each mission.
var can_open_shop: bool = false
var can_sleep: bool = false
var is_rested: bool = false

var current_mission: MissionData = null
## What happened in the last mission, to show on the ship.
var mission_report: String = ""


# --- Materials ---

## How many materials you carry. Rare ones take no room, so they are not counted.
func backpack_count() -> int:
	var total: int = 0
	for item: ItemData in backpack:
		if item.takes_room:
			total += backpack[item]
	return total


## Materials, plus the things you crafted that travel in your backpack.
func places_used() -> int:
	return backpack_count() + crafted.filter(func(recipe: RecipeData) -> bool: return recipe.is_used_up).size()


func backpack_size() -> int:
	return int(value_of(BACKPACK))


func is_backpack_full() -> bool:
	return places_used() >= backpack_size()


## Returns false when there is no room left.
func add_to_backpack(item: ItemData) -> bool:
	if item.takes_room and is_backpack_full():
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


# --- Upgrades ---

## How many steps you have bought.
func upgrade_step(upgrade: UpgradeData) -> int:
	return mini(upgrades.get(upgrade, 0), upgrade.max_steps())


## Which version you own: 0 is Mk 1, 1 is Mk 2...
func upgrade_version(upgrade: UpgradeData) -> int:
	return upgrade.version(upgrade_step(upgrade))


## What an upgrade gives you right now, for example 16 places in the backpack.
func value_of(upgrade: UpgradeData) -> float:
	return upgrade.values[upgrade_step(upgrade)]


## You can't improve a raygun you don't have.
func is_for_sale(upgrade: UpgradeData) -> bool:
	return upgrade != RAYGUN_POWER or owns(RAYGUN)


## Pays for the next step. Returns false when something is missing.
func buy_upgrade(upgrade: UpgradeData) -> bool:
	var step: int = upgrade_step(upgrade)
	if not is_for_sale(upgrade) or step >= upgrade.max_steps() or level < upgrade.needed_level(step) or money < upgrade.price(step):
		return false
	if not remove_from_storage(upgrade.material(step), upgrade.material_amount(step)):
		return false
	money -= upgrade.price(step)
	upgrades[upgrade] = step + 1
	changed.emit()
	return true


# --- Crafting ---

func owns(recipe: RecipeData) -> bool:
	return recipe in crafted


## Pays for the recipe and gives you the thing. Returns false when something is missing.
func craft(recipe: RecipeData) -> bool:
	if owns(recipe) or level < recipe.needed_level or money < recipe.price:
		return false
	# Check everything first, so you never pay half of it.
	for item: ItemData in recipe.materials:
		if storage.get(item, 0) < recipe.materials[item]:
			return false
	for item: ItemData in recipe.materials:
		remove_from_storage(item, recipe.materials[item])
	money -= recipe.price
	crafted.append(recipe)
	changed.emit()
	return true


## You used it, so it is gone.
func use_up(recipe: RecipeData) -> void:
	crafted.erase(recipe)
	changed.emit()


# --- Enemies ---

# 1 is normal. 1.1 is 10% more.

func enemy_health() -> float:
	return 1.0 + ENEMY_HEALTH_START + ENEMY_HEALTH_STEP * upgrade_step(RAYGUN_POWER) if owns(RAYGUN) else 1.0


func enemy_speed() -> float:
	return 1.0 + ENEMY_SPEED_START + ENEMY_SPEED_STEP * upgrade_step(RAYGUN_POWER) if owns(RAYGUN) else 1.0


func enemy_damage() -> float:
	return 1.0 + ENEMY_DAMAGE_VERSION * upgrade_version(RAYGUN_POWER) if owns(RAYGUN) else 1.0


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
			var earned: int = mission_xp(current_mission)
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


## The XP you get for this mission. A good sleep gives more.
func mission_xp(mission: MissionData) -> int:
	return roundi(mission.xp * RESTED_BONUS) if is_rested else mission.xp


## You died, or gave up: you lose everything you were carrying. What is on your ship is safe.
func fail_mission(what_happened: String = "You died") -> void:
	var lost: int = 0
	for amount: int in backpack.values():
		lost += amount
	backpack.clear()
	var losses: Array[String] = []
	if lost > 0:
		losses.append("%d %s" % [lost, "material" if lost == 1 else "materials"])
	# What you crafted to use once was in your backpack too. Your weapons stay.
	for recipe: RecipeData in crafted.duplicate():
		if recipe.is_used_up:
			crafted.erase(recipe)
			losses.append("your " + recipe.display_name.to_lower())
	if not losses.is_empty():
		what_happened += " and lost " + " and ".join(losses)
	mission_report = what_happened + ". You are back on your ship."
	is_rested = false
	current_mission = null
	can_open_shop = true
	can_sleep = true
	changed.emit()


## Your suit gives the hearts. Health is counted in half hearts, so 4 hearts is 8.
func max_health() -> int:
	var hearts: float = value_of(SUIT)
	if is_rested:
		hearts += 1
	return roundi(hearts * 2.0)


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
	var upgrade_levels: Dictionary = {}
	for upgrade: UpgradeData in upgrades:
		upgrade_levels[upgrade.resource_path] = upgrades[upgrade]
	return {
		"version": 1,
		"money": money,
		"day": day,
		"level": level,
		"xp": xp,
		"storage": items_to_data(storage),
		"prices": items_to_data(prices),
		"requests": request_list,
		"upgrades": upgrade_levels,
		"crafted": crafted.map(func(recipe: RecipeData) -> String: return recipe.resource_path),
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

	upgrades.clear()
	var upgrade_levels: Dictionary = data.get("upgrades", {})
	for upgrade: UpgradeData in ALL_UPGRADES:
		if upgrade_levels.has(upgrade.resource_path):
			upgrades[upgrade] = int(upgrade_levels[upgrade.resource_path])

	crafted.clear()
	var crafted_paths: Array = data.get("crafted", [])
	for recipe: RecipeData in ALL_RECIPES:
		if recipe.resource_path in crafted_paths:
			crafted.append(recipe)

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
