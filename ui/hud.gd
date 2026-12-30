extends CanvasLayer
## The information that stays on screen while you play.

@export var hint: String = ""

@onready var money_label: Label = $Money
@onready var backpack_label: Label = $Backpack
@onready var hint_label: Label = $Hint


func _ready() -> void:
	hint_label.text = hint
	GameState.changed.connect(refresh)
	refresh()


func refresh() -> void:
	money_label.text = "Day %d   Level %d   XP %d/%d   Money: %d" % [GameState.day, GameState.level, GameState.xp, GameState.xp_for_next_level(), GameState.money]
	if GameState.is_rested:
		money_label.text += "   Rested"
	var text: String = "Backpack: %d/%d" % [GameState.backpack_count(), GameState.BACKPACK_SIZE]
	if GameState.is_backpack_full():
		text += "  FULL"
	if GameState.current_mission != null:
		text += "\nGoal: %d/%d" % [GameState.backpack_count(), GameState.current_mission.goal]
	for item: ItemData in GameState.backpack:
		text += "\n%s x%d" % [item.display_name, GameState.backpack[item]]
	backpack_label.text = text
