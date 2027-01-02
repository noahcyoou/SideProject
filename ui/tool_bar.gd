class_name ToolBar
extends Control
## The small boxes in the corner: your drill, your raygun with its shots, and your medkit.
## It stays empty until you craft something.

const BOX: float = 30.0
const GAP: float = 6.0
const DRILL_ICON: Texture2D = preload("res://player/drill.png")
const SELECTED: Color = Color(1.0, 0.85, 0.4)
const FADED: Color = Color(0.45, 0.48, 0.58)
const SHOT_COLOR: Color = Color(0.45, 1.0, 0.9)

## The mission gives us the player. On the ship there is none.
var player: Player = null


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if not is_instance_valid(player):
		return
	var x: float = 0.0
	if GameState.owns(GameState.RAYGUN):
		draw_box(x, DRILL_ICON, "", not player.has_raygun_out)
		x += BOX + GAP
		draw_box(x, player.raygun.texture, "Q", player.has_raygun_out)
		for i: int in player.max_shots:
			# Full, filling up, or empty.
			var full: float = clampf(player.shots - i, 0.0, 1.0)
			var width: float = BOX / player.max_shots - 2.0
			var place: Vector2 = Vector2(x + 1.0 + i * (width + 2.0), -7.0)
			draw_rect(Rect2(place, Vector2(width, 4.0)), Color(0.1, 0.11, 0.17, 0.9))
			draw_rect(Rect2(place, Vector2(width * full, 4.0)), SHOT_COLOR if full >= 1.0 else FADED)
		x += BOX + GAP
	if GameState.owns(GameState.MEDKIT):
		draw_box(x, GameState.MEDKIT.icon, "F", false)


func draw_box(x: float, icon: Texture2D, key: String, is_selected: bool) -> void:
	var box: Rect2 = Rect2(x, 0.0, BOX, BOX)
	draw_rect(box, Color(0.1, 0.11, 0.17, 0.85))
	draw_rect(box, SELECTED if is_selected else FADED, false, 2.0)
	draw_texture(icon, (box.get_center() - icon.get_size() / 2.0).round())
	if not key.is_empty():
		draw_string(get_theme_default_font(), Vector2(x + 3.0, BOX + 11.0), key, HORIZONTAL_ALIGNMENT_CENTER, BOX - 6.0, 11)
