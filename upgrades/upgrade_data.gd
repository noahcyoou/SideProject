class_name UpgradeData
extends Resource
## One piece of gear you can improve. Each .tres file in this folder is one.
## Open a .tres file in Godot to change it without touching code.
##
## You improve gear in small steps. The 5th step is the big one: it gives you
## the next version, for example Drill Mk 2. It costs more and needs rarer materials.

const STEPS: int = 5

## The name of each version, for example "Drill Mk 1", "Drill Mk 2"...
@export var names: Array[String] = ["Gear Mk 1", "Gear Mk 2"]
## What the number means, for example "Hearts".
@export var effect: String = "Power"
## The number at the start, then after each step: 5 more for each new version.
@export var values: Array[float] = [1.0, 1.1, 1.2, 1.3, 1.4, 2.0]

@export_group("Price")
@export var first_price: int = 50
## Each step costs this much more than the one before. 1.25 is 25% more.
@export var price_growth: float = 1.25
## The big step costs this many times more.
@export var big_step_price: float = 2.0

@export_group("Small steps, for each version")
@export var materials: Array[ItemData] = []
@export var amounts: Array[int] = [2]
@export var needed_levels: Array[int] = [1]

@export_group("Big step, for each version")
@export var big_materials: Array[ItemData] = []
@export var big_amounts: Array[int] = [5]
@export var big_needed_levels: Array[int] = [3]


# "step" is how many steps you already have, so step 0 is the first one you buy.

func max_steps() -> int:
	return values.size() - 1


## Which version you have after this many steps. 0 is the first.
func version(step: int) -> int:
	return step / STEPS


func is_big(step: int) -> bool:
	return step % STEPS == STEPS - 1


func price(step: int) -> int:
	var amount: float = first_price * pow(price_growth, step)
	if is_big(step):
		amount *= big_step_price
	# Round to 5, because 125 is nicer than 122.
	return roundi(amount / 5.0) * 5


func material(step: int) -> ItemData:
	return big_materials[version(step)] if is_big(step) else materials[version(step)]


func material_amount(step: int) -> int:
	return big_amounts[version(step)] if is_big(step) else amounts[version(step)]


func needed_level(step: int) -> int:
	return big_needed_levels[version(step)] if is_big(step) else needed_levels[version(step)]


## Writes 4 as "4" and 4.5 as "4.5".
static func pretty(value: float) -> String:
	return ("%.2f" % value).rstrip("0").rstrip(".")
