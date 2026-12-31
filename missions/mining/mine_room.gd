class_name MineRoom
extends RefCounted
## One cave of the mine. It fills the whole screen.

## The size of a cave, in tiles, walls included.
const TILES: Vector2i = Vector2i(40, 23)
const TILE: int = 16

## Its place on the map. The first cave is at (0, 0).
var cell: Vector2i = Vector2i.ZERO
## The sides with an opening: Vector2i.UP, DOWN, LEFT or RIGHT.
var doors: Array[Vector2i] = []
## How many caves you cross to get here from the ship.
var steps: int = 0
## How far you are between the ship (0) and the last cave (1).
var progress: float = 0.0
## 0 is the surface, 1 is the deepest. Deeper means rarer materials.
var depth: float = 0.0
## The furthest cave holds the biggest treasure.
var is_last: bool = false
var visited: bool = false
## True when all its enemies are beaten.
var is_cleared: bool = false
var enemies: Array[Enemy] = []
var chest: Chest = null


## The first tile of this cave, counted in the whole mine.
func first_tile() -> Vector2i:
	return cell * TILES


## The cave's rectangle, in pixels.
func area() -> Rect2:
	return Rect2(cell * TILES * TILE, TILES * TILE)


## The middle of an opening, counted in this cave's own tiles.
static func door_tile(side: Vector2i) -> Vector2i:
	return Vector2i(20 + side.x * 19 - (1 if side.x < 0 else 0), 11 + side.y * 11)


## Creates connected caves in a random shape. The first one is where you land.
static func make_map(count: int, start_depth: float) -> Array[MineRoom]:
	var rooms: Array[MineRoom] = [MineRoom.new()]
	var by_cell: Dictionary[Vector2i, MineRoom] = {Vector2i.ZERO: rooms[0]}
	var sides: Array[Vector2i] = [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]
	while rooms.size() < count:
		# Grow from a random cave to a random free side. The newest caves are
		# picked more often, so the mine has long paths and a few dead ends.
		var from: MineRoom = rooms.pick_random() if randf() < 0.35 else rooms.back()
		var side: Vector2i = sides.pick_random()
		if by_cell.has(from.cell + side):
			from = rooms.pick_random()
			if by_cell.has(from.cell + side):
				continue
		var room: MineRoom = MineRoom.new()
		room.cell = from.cell + side
		room.steps = from.steps + 1
		from.doors.append(side)
		room.doors.append(-side)
		rooms.append(room)
		by_cell[room.cell] = room

	var last: MineRoom = rooms[0]
	for room: MineRoom in rooms:
		if room.steps > last.steps:
			last = room
	last.is_last = true
	for room: MineRoom in rooms:
		room.progress = room.steps / float(last.steps)
		room.depth = lerpf(start_depth, 1.0, room.progress)
	return rooms


## The obstacles of a cave: true where a rock stands. x and y are this cave's own tiles.
## Add your own shapes here.
const SHAPES: int = 7

static func has_obstacle(shape: int, x: int, y: int, noise: float) -> bool:
	# The distance to the middle of the cave.
	var side: float = absf(x - 19.5)
	var up: float = absf(y - 11.0)
	match shape:
		0: # Pillars.
			return posmod(x - 4, 8) < 2 and posmod(y - 3, 6) < 2
		1: # A broken ring.
			var ring: float = pow(side / 13.0, 2) + pow(up / 7.0, 2)
			return ring > 0.75 and ring < 1.25 and side > 3.0 and up > 2.0
		2: # Two long walls lying down.
			return (y in [6, 7] and x >= 6 and x <= 24) or (y in [15, 16] and x >= 15 and x <= 33)
		3: # Two long walls standing up.
			return (x in [12, 13] and y < 15) or (x in [26, 27] and y > 7)
		4: # Loose rocks.
			return noise > 0.15
		5: # Four corners.
			return (side > 8.0 and side < 10.0 and up >= 4.0) or (up >= 4.0 and up <= 5.0 and side > 8.0 and side < 14.0)
		_: # An open arena.
			return false
