class_name UpgradeRow
extends Button
## One line of a market shop: a piece of gear, its 5 steps and the next price.

const DONE_COLOR: Color = Color(0.45, 0.9, 0.5)
const EMPTY_COLOR: Color = Color(0.3, 0.33, 0.42)
## The 5th step is the big one.
const BIG_COLOR: Color = Color(1.0, 0.8, 0.35)

var upgrade: UpgradeData = null


func _ready() -> void:
	alignment = HORIZONTAL_ALIGNMENT_LEFT


## "problem" is why you can't buy it, or nothing when you can.
func refresh(problem: String, owned: int) -> void:
	var step: int = GameState.upgrade_step(upgrade)
	var now: String = UpgradeData.pretty(upgrade.values[step])
	text = "%s    %s: %s" % [upgrade.names[upgrade.version(step)], upgrade.effect, now]
	if step < upgrade.max_steps():
		text += ", then %s" % UpgradeData.pretty(upgrade.values[step + 1])
		if upgrade.is_big(step):
			text += "    NEXT: %s!" % upgrade.names[upgrade.version(step) + 1]
		text += "\n%d money + %d %s (you have %d)    %s" % [upgrade.price(step), upgrade.material_amount(step), upgrade.material(step).display_name, owned, problem if not problem.is_empty() else "BUY"]
	else:
		text += "\n" + problem
	disabled = not problem.is_empty()
	focus_mode = Control.FOCUS_NONE if disabled else Control.FOCUS_ALL
	queue_redraw()


## Draws the 5 steps as small boxes on the right.
func _draw() -> void:
	var step: int = GameState.upgrade_step(upgrade)
	var filled: int = step % UpgradeData.STEPS
	if step >= upgrade.max_steps():
		filled = UpgradeData.STEPS
	for i: int in UpgradeData.STEPS:
		var is_last: bool = i == UpgradeData.STEPS - 1
		var side: float = 12.0 if is_last else 8.0
		var box: Rect2 = Rect2(size.x - 72.0 + i * 12.0, 12.0 - side / 2.0, side, side)
		if i < filled:
			draw_rect(box, DONE_COLOR)
		else:
			draw_rect(box, BIG_COLOR if is_last else EMPTY_COLOR, not is_last)
