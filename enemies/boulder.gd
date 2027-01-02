class_name Boulder
extends Stone
## The big rock a boulder boss throws. It hits hard, and breaks the rocks you hide behind.


func _on_body_entered(body: Node2D) -> void:
	for other: Node2D in get_overlapping_bodies():
		if other is Rock and other.breakable and not other.is_queued_for_deletion():
			other.smash()
	super(body)
