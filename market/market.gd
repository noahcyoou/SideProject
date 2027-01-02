class_name Market
extends Node2D
## The market: three shops where you improve your gear. The weaponsmith also crafts new things.
## It is a second room of the ship scene, so your own shop keeps running.

## Sent when you walk back to your ship.
signal left

@export var weaponsmith_upgrades: Array[UpgradeData] = []
@export var armourer_upgrades: Array[UpgradeData] = []
@export var shipyard_upgrades: Array[UpgradeData] = []
## What the weaponsmith can make for you.
@export var recipes: Array[RecipeData] = []

var shop: Shop = null

@onready var weaponsmith_zone: InteractZone = $WeaponsmithZone
@onready var armourer_zone: InteractZone = $ArmourerZone
@onready var shipyard_zone: InteractZone = $ShipyardZone
@onready var exit_zone: InteractZone = $ExitZone
@onready var sky_window: ColorRect = $SkyWindow
@onready var register_label: Label = $RegisterLabel
@onready var entrance: Marker2D = $Entrance
@onready var camera: Camera2D = $Camera
@onready var upgrade_panel: CanvasLayer = $UpgradePanel


func _ready() -> void:
	weaponsmith_zone.used.connect(open_shop.bind("WEAPONSMITH", weaponsmith_upgrades, recipes))
	armourer_zone.used.connect(open_shop.bind("ARMOURER", armourer_upgrades))
	shipyard_zone.used.connect(open_shop.bind("SHIPYARD", shipyard_upgrades))
	exit_zone.used.connect(left.emit)
	upgrade_panel.closed.connect(set_active.bind(true))
	set_active(false)


## The ship calls this once, so the market knows your shop.
func setup(new_shop: Shop) -> void:
	shop = new_shop
	sky_window.shop = new_shop


func _process(_delta: float) -> void:
	# While you spend, your customers wait. This tells you how many.
	var waiting: int = shop.line.size() if shop != null else 0
	register_label.text = "At your register: %s" % ("nobody" if waiting == 0 else "%d waiting!" % waiting)
	register_label.modulate = Color(1.0, 0.8, 0.35) if waiting > 0 else Color(1.0, 1.0, 1.0, 0.6)


func open_shop(title: String, upgrades: Array[UpgradeData], shop_recipes: Array[RecipeData] = []) -> void:
	set_active(false)
	upgrade_panel.open(title, upgrades, shop, shop_recipes)


func close_shop() -> void:
	if upgrade_panel.visible:
		upgrade_panel.close()


## The pads only work while you are in the market with no window open.
func set_active(active: bool) -> void:
	for zone: InteractZone in [weaponsmith_zone, armourer_zone, shipyard_zone, exit_zone]:
		zone.set_process_unhandled_input(active)
	# The player stops too while a window is open.
	var player: Player = get_tree().get_first_node_in_group("player")
	if player != null and shop != null:
		player.set_physics_process(active)
