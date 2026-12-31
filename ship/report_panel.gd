extends CanvasLayer
## The report you see when your shop closes.

signal closed

@onready var sales: GridContainer = $Panel/Rows/Sales
@onready var total_label: Label = $Panel/Rows/Total
@onready var compare_label: Label = $Panel/Rows/Compare
@onready var visitors_label: Label = $Panel/Rows/Visitors
@onready var ok_button: Button = $Panel/Rows/Ok


func _ready() -> void:
	hide()
	ok_button.pressed.connect(close)


func open(report: DayReport) -> void:
	for cell: Node in sales.get_children():
		sales.remove_child(cell)
		cell.queue_free()
	for item: ItemData in report.sold:
		add_cell("%s x%d" % [item.display_name, report.sold[item]], HORIZONTAL_ALIGNMENT_LEFT)
		add_cell("+%d" % report.earned[item], HORIZONTAL_ALIGNMENT_RIGHT)
	if report.sold.is_empty():
		add_cell("Nothing sold today.", HORIZONTAL_ALIGNMENT_LEFT)

	total_label.text = "Profit today: %d" % report.total()
	var difference: int = report.total() - report.normal_total()
	if report.sold.is_empty():
		compare_label.text = ""
	elif difference > 0:
		compare_label.text = "Your prices earned you %d more than normal prices!" % difference
	elif difference < 0:
		compare_label.text = "Normal prices would have earned %d more." % -difference
	else:
		compare_label.text = "The same as with normal prices."

	visitors_label.text = "Visitors: %d    Found it too expensive: %d    Waited too long: %d\nNew requests on your board: %d" % [report.visitors, report.found_too_expensive, report.gave_up, report.new_requests]
	if report.spent > 0:
		visitors_label.text += "    Spent at the market: %d" % report.spent
	show()
	ok_button.grab_focus()


func add_cell(text: String, alignment: HorizontalAlignment) -> void:
	var label: Label = Label.new()
	label.text = text
	label.horizontal_alignment = alignment
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sales.add_child(label)


func close() -> void:
	hide()
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
