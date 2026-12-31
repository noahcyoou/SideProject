class_name MineMap
extends Control
## The small map under your hearts. It shows the caves you saw,
## and in grey the ones next to them.

const CELL: Vector2 = Vector2(17, 12)
const RIGHT_EDGE: float = 630.0
const TOP_EDGE: float = 34.0

var rooms: Array[MineRoom] = []
var current: MineRoom = null


func show_rooms(all_rooms: Array[MineRoom], here: MineRoom) -> void:
	rooms = all_rooms
	current = here
	queue_redraw()


func _draw() -> void:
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
	var corner: Vector2 = Vector2(RIGHT_EDGE - (most.x - least.x + 1) * CELL.x, TOP_EDGE)

	# A dark plate behind it, so you can read it on top of the rocks.
	draw_rect(Rect2(corner - Vector2(5, 5), Vector2(most - least + Vector2i.ONE) * CELL + Vector2(7, 7)), Color(0.05, 0.04, 0.08, 0.8))
	for room: MineRoom in rooms:
		if not known.has(room.cell):
			continue
		var box: Rect2 = Rect2(corner + Vector2(room.cell - least) * CELL, CELL - Vector2(3, 3))
		var color: Color = Color(0.3, 0.3, 0.36)
		if room == current:
			color = Color.WHITE
		elif room.visited:
			color = Color(0.5, 0.75, 0.9) if room.steps > 0 else Color(0.4, 0.9, 0.5)
		draw_rect(box, color)
		if room.visited:
			for side: Vector2i in room.doors:
				draw_rect(Rect2(box.get_center() + Vector2(side) * CELL / 2.0 - Vector2(1.5, 1.5), Vector2(3, 3)), color)
			if room.chest != null and not room.chest.is_empty:
				draw_rect(Rect2(box.get_center() - Vector2(2, 2), Vector2(4, 4)), Color(1.0, 0.7, 0.1))
