extends CanvasLayer
## The information that stays on screen while you play.

const HEARTS_RIGHT_EDGE: float = 630.0

@export var hint: String = ""

@onready var money_label: Label = $Money
@onready var backpack_label: Label = $Backpack
@onready var hint_label: Label = $Hint
@onready var tool_bar: ToolBar = $ToolBar
@onready var hearts: TextureRect = $Hearts
@onready var lost_hearts: TextureRect = $LostHearts


func _ready() -> void:
	hint_label.text = hint
	GameState.changed.connect(refresh)
	refresh()


func refresh() -> void:
	money_label.text = "Day %d   Level %d   XP %d/%d   Money: %d" % [GameState.day, GameState.level, GameState.xp, GameState.xp_for_next_level(), GameState.money]
	if GameState.is_rested:
		money_label.text += "   Rested"
	var text: String = "Backpack: %d/%d" % [GameState.places_used(), GameState.backpack_size()]
	if GameState.is_backpack_full():
		text += "  FULL: return to the ship"
	if GameState.current_mission != null:
		text += "\nGoal: %d/%d" % [GameState.backpack_count(), GameState.current_mission.goal]
	for item: ItemData in GameState.backpack:
		text += "\n%s x%d" % [item.display_name, GameState.backpack[item]]
	backpack_label.text = text


## Missions call this to show the hearts and the tools. The ship doesn't need them.
func follow_health(player: Player) -> void:
	player.health_changed.connect(show_health.bind(player))
	show_health(player)
	tool_bar.player = player


func show_health(player: Player) -> void:
	# The heart picture repeats, so a wider box shows more hearts.
	# Health is in half hearts, so each point is half a picture.
	var half_heart: float = hearts.texture.get_width() / 2.0
	lost_hearts.size.x = half_heart * GameState.max_health()
	# Keep them against the right edge, however many you have.
	lost_hearts.position.x = HEARTS_RIGHT_EDGE - lost_hearts.size.x * lost_hearts.scale.x
	hearts.position.x = lost_hearts.position.x
	lost_hearts.show()
	hearts.size.x = half_heart * player.health
	hearts.visible = player.health > 0
