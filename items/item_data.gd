class_name ItemData
extends Resource
## One kind of material. Each .tres file in this folder is one ItemData.
## Open a .tres file in Godot to change its values without touching code.

@export var display_name: String = "New material"
## Money you get for selling one.
@export var price: int = 5
## Tints the ore, so each material looks different.
@export var color: Color = Color.WHITE
## How many hits it takes to break a rock holding this material.
@export var hits: int = 2
## Where it starts to appear: 0 is the top of the mine, 1 is the bottom.
@export_range(0.0, 1.0) var min_depth: float = 0.0
## How common it is. 10 appears twice as often as 5.
@export var weight: float = 10.0
## Rare materials take no room, so a full backpack never makes you leave one behind.
@export var takes_room: bool = true
