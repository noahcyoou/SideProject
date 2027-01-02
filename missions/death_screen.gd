class_name DeathScreen
extends Node2D
## What you see when you die: the mine goes dark, only you are left,
## and what you were carrying pops out of you. Then you wake up on your ship.

## Sent when you press the button to continue.
signal finished

const FALL_SECONDS: float = 0.6
const DARK_SECONDS: float = 1.4
## The camera ends a bit above you, so the text fits over your body.
const CAMERA_OFFSET: Vector2 = Vector2(0, -80)

const ICON: Texture2D = preload("res://items/gem.png")
const ICON_SCALE: float = 2.0
## The icons land at random between these two heights above you.
const LOWEST: float = -38.0
const HIGHEST: float = -112.0
## More icons spread wider: this much to each side, plus a bit for each icon.
const SPREAD: float = 45.0
const SPREAD_PER_ICON: float = 4.0
## They try to stay this far from each other, so you can count them.
const ICON_SPACE: float = 21.0
const POP_SECONDS: float = 0.5
## All the icons are out after this long, even with a huge backpack.
const ALL_OUT_SECONDS: float = 0.9

var can_continue: bool = false

@onready var darkness: ColorRect = $Darkness
@onready var loot: Node2D = $Loot
@onready var words: CanvasLayer = $Words
@onready var title: Label = $Words/Title
@onready var hint: Label = $Words/Hint


## "lost" is what was in your backpack: material -> how many. Your medkit is lost too.
func play(player: Player, lost: Dictionary[ItemData, int], lost_medkit: bool = false) -> void:
	position = player.position
	# The darkness covers the mine and its texts (they are on 10), but not you.
	z_index = 19
	player.z_index = 20
	player.modulate = Color(1.0, 0.45, 0.45)

	# Let the camera leave the edges of the mine, without a jump.
	var camera: Camera2D = player.get_node("Camera2D")
	var center: Vector2 = camera.get_screen_center_position()
	camera.limit_left = -100000
	camera.limit_top = -100000
	camera.limit_right = 100000
	camera.limit_bottom = 100000
	camera.offset = center - player.position

	# A tween changes values smoothly over time. These four happen together.
	var fall: Tween = create_tween().set_parallel()
	fall.tween_property(player.get_node("Sprite2D"), "rotation", PI / 2.0, FALL_SECONDS).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	var tool: Sprite2D = player.raygun if player.has_raygun_out else player.drill
	fall.tween_property(tool, "position", Vector2(16, 6), FALL_SECONDS)
	fall.tween_property(darkness, "color:a", 1.0, DARK_SECONDS)
	fall.tween_property(camera, "offset", CAMERA_OFFSET, DARK_SECONDS).set_trans(Tween.TRANS_SINE)
	pop_out(lost, lost_medkit)
	await fall.finished

	# Then the words appear one after the other.
	words.show()
	var appear: Tween = create_tween()
	for label: Label in [title, hint]:
		label.modulate.a = 0.0
		appear.tween_property(label, "modulate:a", 1.0, 0.5)
	await appear.finished
	can_continue = true


## One icon for each material you lost, flying out one after the other.
func pop_out(lost: Dictionary[ItemData, int], lost_medkit: bool) -> void:
	var icons: Array[Sprite2D] = []
	for item: ItemData in lost:
		for n: int in lost[item]:
			icons.append(make_icon(ICON, item.color))
	if lost_medkit:
		icons.append(make_icon(GameState.MEDKIT.icon, Color.WHITE))
	icons.shuffle()
	var places: Array[Vector2] = random_places(icons.size())
	for i: int in icons.size():
		var icon: Sprite2D = icons[i]
		icon.scale = Vector2.ZERO
		loot.add_child(icon)
		var delay: float = FALL_SECONDS * 0.5 + ALL_OUT_SECONDS * i / icons.size()
		pop_icon(icon, places[i], delay)


func make_icon(texture: Texture2D, color: Color) -> Sprite2D:
	var icon: Sprite2D = Sprite2D.new()
	icon.texture = texture
	icon.modulate = color
	return icon


## Random spots above you that don't touch each other.
func random_places(amount: int) -> Array[Vector2]:
	var places: Array[Vector2] = []
	var side: float = SPREAD + SPREAD_PER_ICON * amount
	for i: int in amount:
		var best: Vector2 = Vector2.ZERO
		var best_space: float = -1.0
		# Try random spots until one is free. If none is, keep the emptiest one.
		for attempt: int in 60:
			var spot: Vector2 = Vector2(randf_range(-side, side), randf_range(HIGHEST, LOWEST))
			var space: float = INF
			for place: Vector2 in places:
				space = minf(space, spot.distance_to(place))
			if space > best_space:
				best = spot
				best_space = space
			if space >= ICON_SPACE:
				break
		places.append(best)
	return places


func pop_icon(icon: Sprite2D, place: Vector2, delay: float) -> void:
	# TRANS_BACK goes a little too far and comes back, which makes it "pop".
	var pop: Tween = create_tween().set_parallel().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	pop.tween_property(icon, "position", place, POP_SECONDS).set_delay(delay)
	pop.tween_property(icon, "scale", Vector2.ONE * ICON_SCALE, POP_SECONDS).set_delay(delay)
	await pop.finished
	# Then it floats up and down forever. They left one by one, so it looks like a wave.
	var idle: Tween = create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	idle.tween_property(icon, "offset:y", -2.0, 0.6)
	idle.tween_property(icon, "offset:y", 0.0, 0.6)


func _unhandled_input(event: InputEvent) -> void:
	if can_continue and (event.is_action_pressed("interact") or event.is_action_pressed("ui_accept")):
		can_continue = false
		get_viewport().set_input_as_handled()
		finished.emit()
