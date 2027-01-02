extends CanvasLayer
## The window of one market shop, with everything you can improve there.
## The weaponsmith has a second page, where you craft new things.

signal closed

var shop: Shop = null
var upgrades: Array[UpgradeData] = []

@onready var title_label: Label = $Panel/Rows/Title
@onready var upgrade_rows: VBoxContainer = $Panel/Rows/Upgrades
@onready var recipe_rows: VBoxContainer = $Panel/Rows/Recipes
@onready var result: Label = $Panel/Rows/Result
@onready var change_page_button: Button = $Panel/Rows/ChangePage
@onready var close_button: Button = $Panel/Rows/Close


func _ready() -> void:
	hide()
	close_button.pressed.connect(close)
	change_page_button.pressed.connect(_on_change_page_pressed)
	# Your money and materials can change while this window is open.
	GameState.changed.connect(refresh)


func open(title: String, new_upgrades: Array[UpgradeData], new_shop: Shop, recipes: Array[RecipeData] = []) -> void:
	shop = new_shop
	upgrades = new_upgrades
	title_label.text = title
	clear(recipe_rows)
	for recipe: RecipeData in recipes:
		var row: RecipeRow = RecipeRow.new()
		row.recipe = recipe
		row.pressed.connect(craft.bind(recipe))
		recipe_rows.add_child(row)
	change_page_button.visible = not recipes.is_empty()
	show()
	show_recipes(false)


func clear(rows: VBoxContainer) -> void:
	for row: Node in rows.get_children():
		rows.remove_child(row)
		row.queue_free()


## The raygun only has a line once you have crafted it.
func fill_upgrades() -> void:
	clear(upgrade_rows)
	for upgrade: UpgradeData in upgrades:
		if GameState.is_for_sale(upgrade):
			var row: UpgradeRow = UpgradeRow.new()
			row.upgrade = upgrade
			row.pressed.connect(buy.bind(upgrade))
			upgrade_rows.add_child(row)


## Shows the Craft page, or the upgrades.
func show_recipes(is_crafting: bool) -> void:
	fill_upgrades()
	recipe_rows.visible = is_crafting
	upgrade_rows.visible = not is_crafting
	change_page_button.text = "Back to upgrades" if is_crafting else "Craft something new"
	result.text = "You lose a medkit when you die. You keep your weapons." if is_crafting else "You keep your upgrades forever."
	refresh()
	select_first_button()


func _on_change_page_pressed() -> void:
	show_recipes(not recipe_rows.visible)


func close() -> void:
	hide()
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func buy(upgrade: UpgradeData) -> void:
	if not missing(upgrade).is_empty():
		refresh()
		return
	var step: int = GameState.upgrade_step(upgrade)
	if not GameState.buy_upgrade(upgrade):
		return
	# The game is saved when your shop closes, with today's sales.
	shop.report.spent += upgrade.price(step)
	var version: String = upgrade.names[GameState.upgrade_version(upgrade)]
	var value: String = UpgradeData.pretty(GameState.value_of(upgrade))
	if upgrade.is_big(step):
		result.text = "YOU GOT THE %s!   %s: %s" % [version.to_upper(), upgrade.effect, value]
	else:
		result.text = "%s improved.   %s: %s" % [version, upgrade.effect, value]
	if upgrade == GameState.RAYGUN_POWER:
		result.text += "   Enemies get stronger too!"



func craft(recipe: RecipeData) -> void:
	if not missing_for(recipe).is_empty() or not GameState.craft(recipe):
		refresh()
		return
	shop.report.spent += recipe.price
	var how: String = "Hold F in the mine to use it." if recipe.is_used_up else "Q: switch in the mine.   Enemies get stronger too!"
	result.text = "YOU MADE A %s!   %s" % [recipe.display_name.to_upper(), how]


## Why you can't craft this, or nothing when you can.
func missing_for(recipe: RecipeData) -> String:
	if GameState.owns(recipe):
		return "You can only carry one" if recipe.is_used_up else "You have it"
	if GameState.level < recipe.needed_level:
		return "Unlocks at level %d" % recipe.needed_level
	for item: ItemData in recipe.materials:
		if shop.amount_available(item) < recipe.materials[item]:
			return "Not enough %s" % item.display_name
	if GameState.money < recipe.price:
		return "Not enough money"
	return ""


## Why you can't buy the next step, or nothing when you can.
func missing(upgrade: UpgradeData) -> String:
	var step: int = GameState.upgrade_step(upgrade)
	if step >= upgrade.max_steps():
		return "Fully upgraded"
	if GameState.level < upgrade.needed_level(step):
		return "Unlocks at level %d" % upgrade.needed_level(step)
	if GameState.money < upgrade.price(step):
		return "Not enough money"
	# What a customer is holding is no longer yours to use.
	if shop.amount_available(upgrade.material(step)) < upgrade.material_amount(step):
		return "Not enough %s" % upgrade.material(step).display_name
	return ""


func refresh() -> void:
	if not visible:
		return
	for row: UpgradeRow in upgrade_rows.get_children():
		var step: int = mini(GameState.upgrade_step(row.upgrade), row.upgrade.max_steps() - 1)
		row.refresh(missing(row.upgrade), maxi(shop.amount_available(row.upgrade.material(step)), 0))
	for row: RecipeRow in recipe_rows.get_children():
		row.refresh(missing_for(row.recipe), shop)
	if get_viewport().gui_get_focus_owner() == null:
		close_button.grab_focus()


func select_first_button() -> void:
	for row: Button in upgrade_rows.get_children() + recipe_rows.get_children():
		if row.is_visible_in_tree() and not row.disabled:
			row.grab_focus()
			return
	close_button.grab_focus()
