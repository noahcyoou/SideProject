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
		var row: Button = Button.new()
		row.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.set_meta("upgrade", upgrade)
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
	var next: int = GameState.upgrade_level(upgrade)
	if not GameState.buy_upgrade(upgrade):
		return
	# The game is saved when your shop closes, with today's sales.
	shop.report.spent += upgrade.money[next]
	result.text = "%s! %s: %d" % [upgrade.title, upgrade.effect, GameState.value_of(upgrade)]
	# So that pressing Enter twice doesn't buy the next one by mistake.
	close_button.grab_focus()


## Why you can't buy the next level, or nothing when you can.
func missing(upgrade: UpgradeData) -> String:
	var next: int = GameState.upgrade_level(upgrade)
	if next >= upgrade.max_level():
		return "Fully upgraded"
	if GameState.level < upgrade.needed_levels[next]:
		return "Unlocks at level %d" % upgrade.needed_levels[next]
	if GameState.money < upgrade.money[next]:
		return "Not enough money"
	# What a customer is holding is no longer yours to use.
	if shop.amount_available(upgrade.materials[next]) < upgrade.amounts[next]:
		return "Not enough %s" % upgrade.materials[next].display_name
	return ""


func refresh() -> void:
	if not visible:
		return
	for row: Button in upgrade_rows.get_children():
		var upgrade: UpgradeData = row.get_meta("upgrade")
		var next: int = GameState.upgrade_level(upgrade)
		var problem: String = missing(upgrade)
		if next >= upgrade.max_level():
			row.text = "%s    %s: %d\n%s" % [upgrade.title, upgrade.effect, upgrade.values[next], problem]
		else:
			var material: ItemData = upgrade.materials[next]
			row.text = "%s    %s: %d, then %d\n%d money + %d %s (you have %d)" % [upgrade.title, upgrade.effect, upgrade.values[next], upgrade.values[next + 1], upgrade.money[next], upgrade.amounts[next], material.display_name, maxi(shop.amount_available(material), 0)]
			row.text += "    " + (problem if not problem.is_empty() else "BUY")
		row.disabled = not problem.is_empty()
		row.focus_mode = Control.FOCUS_NONE if row.disabled else Control.FOCUS_ALL
	if get_viewport().gui_get_focus_owner() == null:
		close_button.grab_focus()


func select_first_button() -> void:
	for row: Button in upgrade_rows.get_children():
		if not row.disabled:
			row.grab_focus()
			return
	close_button.grab_focus()
