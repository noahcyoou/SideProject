class_name RayBeam
extends Node2D
## The burning beam of the better rayguns. It hits at once, in a straight line, and stops at rocks.

const WIDTH: float = 8.0
## How long you see it. It only hurts at the start.
const SECONDS: float = 0.28
const GLOW: Color = Color(1.0, 0.12, 0.15)
const CORE: Color = Color(1.0, 0.85, 0.8)

## How far it reaches, in pixels. One tile is 16.
@export var reach: float = 150.0

var direction: Vector2 = Vector2.RIGHT
var power: float = 3.0
## Off: it stops at the first enemy. On: it goes through all of them.
var pierces: bool = false
var length: float = 0.0
var time_left: float = SECONDS


func _ready() -> void:
	rotation = direction.angle()
	length = free_length()
	var targets: Array[Enemy] = enemies_in_the_way()
	if not pierces and not targets.is_empty():
		# Only the closest one, and the beam ends there.
		targets = [targets[0]]
		length = minf(length, distance_to(targets[0]))
	for enemy: Enemy in targets:
		enemy.hit(direction, power)


func _process(delta: float) -> void:
	time_left -= delta
	if time_left <= 0.0:
		queue_free()
	queue_redraw()


## How far it goes before a rock stops it.
func free_length() -> float:
	var query: PhysicsRayQueryParameters2D = PhysicsRayQueryParameters2D.create(position, position + direction * reach, 1)
	query.hit_from_inside = true
	var player: Player = get_tree().get_first_node_in_group("player")
	if player != null:
		query.exclude = [player.get_rid()]
	var found: Dictionary = get_world_2d().direct_space_state.intersect_ray(query)
	return reach if found.is_empty() else position.distance_to(found.position)


## Every enemy the beam touches, the closest one first.
func enemies_in_the_way() -> Array[Enemy]:
	var shape: RectangleShape2D = RectangleShape2D.new()
	shape.size = Vector2(maxf(length, 1.0), WIDTH)
	var query: PhysicsShapeQueryParameters2D = PhysicsShapeQueryParameters2D.new()
	query.shape = shape
	query.transform = Transform2D(rotation, position + direction * length / 2.0)
	query.collision_mask = 2
	var found: Array[Enemy] = []
	for result: Dictionary in get_world_2d().direct_space_state.intersect_shape(query):
		if result.collider is Enemy:
			found.append(result.collider)
	found.sort_custom(func(a: Enemy, b: Enemy) -> bool: return distance_to(a) < distance_to(b))
	return found


func distance_to(enemy: Enemy) -> float:
	return maxf((enemy.position - position).dot(direction), 0.0)


func _draw() -> void:
	# It starts wide and bright, then burns out. It trembles a little.
	var fade: float = clampf(time_left / SECONDS, 0.0, 1.0)
	var wide: float = (1.5 if pierces else 1.0) * fade * randf_range(0.8, 1.2)
	var end: Vector2 = Vector2(length, 0.0)
	draw_line(Vector2.ZERO, end, Color(GLOW, 0.25), 16.0 * wide)
	draw_line(Vector2.ZERO, end, Color(GLOW, 0.8), 7.0 * wide)
	draw_line(Vector2.ZERO, end, CORE, 2.5 * wide)
	draw_circle(Vector2.ZERO, 5.0 * wide, CORE)
	draw_circle(end, 9.0 * wide, Color(GLOW, 0.6))
	draw_circle(end, 4.0 * wide, CORE)
