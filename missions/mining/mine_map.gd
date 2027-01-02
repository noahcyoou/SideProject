class_name MineMap
extends Control
## The small map under your hearts. It shows the caves you saw,
## in grey the ones next to them, and in red the cave of the boss. The little blinking ship marks the way home,
## and the blinking blue dot is the cave you are in.

const CELL: Vector2 = Vector2(17, 12)
const RIGHT_EDGE: float = 630.0
const TOP_EDGE: float = 34.0
## One blink, in seconds: how long the ship shows, then how long it is gone.
const BLINK_ON: float = 0.6
const BLINK_OFF: float = 0.35

## The pause menu shows the same map, as big as it can.
@export var is_big: bool = false

var rooms: Array[MineRoom] = []
var current: MineRoom = null
var blink_time: float = 0.0
var ship_shows: bool = true


func _process(delta: float) -> void:
	blink_time = fmod(blink_time + delta, BLINK_ON + BLINK_OFF)
	var shows: bool = blink_time < BLINK_ON
	# Only draw the map again when something appears or disappears.
	if shows != ship_shows:
		ship_shows = shows
		queue_redraw()


func show_rooms(all_rooms: Array[MineRoom], here: MineRoom) -> void:
	rooms = all_rooms
	current = here
	queue_redraw()


func _draw() -> void:
	if rooms.is_empty():
		return
	# What you know about: visited caves and their neighbours.
	var known: Dictionary[Vector2i, bool] = {}
	for room: MineRoom in rooms:
		if room.visited:
			known[room.cell] = true
			for side: Vector2i in room.doors:
				known[room.cell + side] = true

	var most: Vector2i = Vector2i(-99, -99)
	var least: Vector2i = Vector2i(99, 99)
	for cell: Vector2i in known:
		most = most.max(cell)
		least = least.min(cell)
	var map_size: Vector2 = Vector2(most - least + Vector2i.ONE) * CELL
	var corner: Vector2 = Vector2(RIGHT_EDGE - map_size.x, TOP_EDGE)
	if is_big:
		# Everything drawn after this line is bigger, and starts from the new place.
		var zoom: float = minf(4.0, minf(size.x / (map_size.x + 10.0), size.y / (map_size.y + 10.0)))
		draw_set_transform((size - map_size * zoom) / 2.0, 0.0, Vector2(zoom, zoom))
		corner = Vector2.ZERO

	# A dark plate behind it, so you can read it on top of the rocks.
	draw_rect(Rect2(corner - Vector2(5, 5), map_size + Vector2(7, 7)), Color(0.05, 0.04, 0.08, 0.8))
	for room: MineRoom in rooms:
		if not known.has(room.cell):
			continue
		var box: Rect2 = Rect2(corner + Vector2(room.cell - least) * CELL, CELL - Vector2(3, 3))
		var color: Color = Color(0.3, 0.3, 0.36)
		if room.is_last and not room.is_cleared:
			color = Color(0.75, 0.15, 0.2) # The boss is in there.
		if room == current:
			color = Color.WHITE
		elif room.visited and (room.is_cleared or not room.is_last):
			color = Color(0.5, 0.75, 0.9) if room.steps > 0 else Color(0.4, 0.9, 0.5)
		draw_rect(box, color)
		if room.steps == 0 and ship_shows:
			draw_ship(box.get_center())
		if room.visited:
			for side: Vector2i in room.doors:
				draw_rect(Rect2(box.get_center() + Vector2(side) * CELL / 2.0 - Vector2(1.5, 1.5), Vector2(3, 3)), color)
			if room.chest != null and not room.chest.is_empty:
				draw_rect(Rect2(box.get_center() - Vector2(2, 2), Vector2(4, 4)), Color(1.0, 0.7, 0.1))
		# In the first cave, the dot and the ship take turns, so you see both.
		if room == current and ship_shows != (room.steps == 0):
			# A white edge, so it stands out from the chest.
			draw_rect(Rect2(box.get_center() - Vector2(2.5, 2.5), Vector2(5, 5)), Color.WHITE)
			draw_rect(Rect2(box.get_center() - Vector2(1.5, 1.5), Vector2(3, 3)), Color(0.1, 0.6, 1.0))


## A tiny rocket: a pointed body with a fin on each side.
func draw_ship(middle: Vector2) -> void:
	var dark: Color = Color(0.05, 0.1, 0.15)
	draw_rect(Rect2(middle + Vector2(-0.5, -4), Vector2(1, 1)), dark)
	draw_rect(Rect2(middle + Vector2(-1.5, -3), Vector2(3, 5)), dark)
	draw_rect(Rect2(middle + Vector2(-3.5, 0), Vector2(7, 2)), dark)
	draw_rect(Rect2(middle + Vector2(-3.5, 2), Vector2(2, 1)), dark)
	draw_rect(Rect2(middle + Vector2(1.5, 2), Vector2(2, 1)), dark)
