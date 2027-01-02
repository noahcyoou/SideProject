class_name RecipeRow
extends Button
## One line of the Craft page: what you can make, and what it needs.

var recipe: RecipeData = null


func _ready() -> void:
	alignment = HORIZONTAL_ALIGNMENT_LEFT
	icon = recipe.icon


## "problem" is why you can't craft it, or nothing when you can.
func refresh(problem: String, shop: Shop) -> void:
	# For each material: how many you have / how many it needs.
	var needs: Array[String] = []
	for item: ItemData in recipe.materials:
		needs.append("%s %d/%d" % [item.display_name, maxi(shop.amount_available(item), 0), recipe.materials[item]])
	needs.append("Money %d/%d" % [GameState.money, recipe.price])
	text = "%s    %s\n%s\n%s" % [recipe.display_name, recipe.description, "    ".join(needs), problem if not problem.is_empty() else "CRAFT"]
	disabled = not problem.is_empty()
	focus_mode = Control.FOCUS_NONE if disabled else Control.FOCUS_ALL
