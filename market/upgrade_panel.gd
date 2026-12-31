extends CanvasLayer
## The window of one market shop, with everything you can improve there.

signal closed

var shop: Shop = null

@onready var title_label: Label = $Panel/Rows/Title
@onready var upgrade_rows: VBoxContainer = $Panel/Rows/Upgrades
@onready var result: Label = $Panel/Rows/Result
@onready var close_button: Button = $Panel/Rows/Close


func _ready() -> void:
	hide()
	close_button.pressed.connect(close)
	# Your money and materials can change while this window is open.
	GameState.changed.connect(refresh)


func open(title: String, upgrades: Array[UpgradeData], new_shop: Shop) -> void:
	shop = new_shop
	title_label.text = title
	result.text = "You keep your upgrades forever."
	for row: Node in upgrade_rows.get_children():
		upgrade_rows.remove_child(row)
		row.queue_free()
	for upgrade: UpgradeData in upgrades:
		var row: UpgradeRow = UpgradeRow.new()
		row.upgrade = upgrade
		row.pressed.connect(buy.bind(upgrade))
		upgrade_rows.add_child(row)
	show()
	refresh()
	select_first_button()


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
	if get_viewport().gui_get_focus_owner() == null:
		close_button.grab_focus()


func select_first_button() -> void:
	for row: UpgradeRow in upgrade_rows.get_children():
		if not row.disabled:
			row.grab_focus()
			return
	close_button.grab_focus()
