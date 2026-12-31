class_name UpgradeData
extends Resource
## One thing you can improve. Each .tres file in this folder is one upgrade.
## Open a .tres file in Godot to change its prices without touching code.
##
## The lists go together: the first money price, the first material and the
## first level needed are for the first upgrade you buy, and so on.

@export var title: String = "New upgrade"
## What the number means, for example "Hearts".
@export var effect: String = "Power"
## The number before any upgrade, then after each one.
@export var values: Array[float] = [1.0, 2.0]
@export var money: Array[int] = [100]
@export var materials: Array[ItemData] = []
@export var amounts: Array[int] = [1]
## The XP level you need.
@export var needed_levels: Array[int] = [1]


## How many times you can buy it.
func max_level() -> int:
	return values.size() - 1
