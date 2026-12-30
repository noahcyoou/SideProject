extends CanvasLayer
## The shop window. It is open for a limited time.
## Customers come one by one, and you change your prices while they do.

signal closed

## What the current customer is doing.
enum Step { AWAY, LOOKING, REACTING }

const ROW_SCENE: PackedScene = preload("res://ship/price_row.tscn")

## How long the shop stays open, in seconds. 180 is 3 minutes.
@export var open_seconds: float = 180.0
## The species that can visit. Add your own .tres files here.
@export var species_list: Array[SpeciesData] = []
@export var seconds_between_customers: float = 0.6
@export var seconds_looking: float = 1.2
@export var seconds_reacting: float = 1.2

var step: Step = Step.AWAY
var species: SpeciesData = null
var wanted: ItemData = null
var customers_today: int = 0
var had_request_today: bool = false
var money_at_opening: int = 0

@onready var timer: Timer = $Timer
@onready var customer_timer: Timer = $CustomerTimer
@onready var time_label: Label = $Panel/Margin/Rows/Time
@onready var item_rows: VBoxContainer = $Panel/Margin/Rows/Columns/Scroll/Items
@onready var portrait: TextureRect = $Panel/Margin/Rows/Columns/Customer/Portrait
@onready var customer_name: Label = $Panel/Margin/Rows/Columns/Customer/Name
@onready var speech: Label = $Panel/Margin/Rows/Columns/Customer/Speech
@onready var close_button: Button = $Panel/Margin/Rows/Close


func _ready() -> void:
	hide()
	timer.timeout.connect(close)
	customer_timer.timeout.connect(_on_customer_timer_timeout)
	close_button.pressed.connect(close)


func open() -> void:
	customers_today = 0
	had_request_today = false
	money_at_opening = GameState.money
	show()
	add_rows()
	timer.start(open_seconds)
	customer_leaves()


func close() -> void:
	timer.stop()
	customer_timer.stop()
	hide()
	closed.emit()


func _process(_delta: float) -> void:
	if visible:
		var seconds: int = ceili(timer.time_left)
		# %02d always shows two digits, so you see 2:05 and not 2:5.
		time_label.text = "Closing in %d:%02d     Earned today: %d" % [seconds / 60, seconds % 60, GameState.money - money_at_opening]


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func add_rows() -> void:
	for row: Node in item_rows.get_children():
		item_rows.remove_child(row)
		row.queue_free()
	for item: ItemData in GameState.storage:
		var row: PriceRow = ROW_SCENE.instantiate()
		row.item = item
		item_rows.add_child(row)

	if item_rows.get_child_count() > 0:
		(item_rows.get_child(0) as PriceRow).plus_button.grab_focus()
	else:
		close_button.grab_focus()


# --- Customers ---

# Each customer goes through the same steps: arrive and look, react, leave.
func _on_customer_timer_timeout() -> void:
	match step:
		Step.AWAY:
			customer_arrives()
		Step.LOOKING:
			customer_decides()
		Step.REACTING:
			customer_leaves()


func customer_arrives() -> void:
	customers_today += 1
	var sold_out: bool = GameState.storage.is_empty()

	# Once a day, a customer asks for something instead of buying.
	# It's the second one, or the first if there is nothing to buy.
	if not had_request_today and (customers_today >= 2 or sold_out):
		had_request_today = true
		if GameState.requests.size() < GameState.MAX_REQUESTS:
			show_customer(species_list.pick_random())
			make_request()
			return

	if sold_out:
		speech.text = "Nothing left to sell.\nYou can close the shop."
		return

	show_customer(species_list.pick_random())
	wanted = choose_item()
	speech.text = "Hmm... %s for %d?" % [wanted.display_name, GameState.price_of(wanted)]
	next_step(Step.LOOKING, seconds_looking)


## Most customers want a favorite, when you have one.
func choose_item() -> ItemData:
	var available: Array[ItemData] = GameState.storage.keys()
	var liked: Array[ItemData] = available.filter(func(item: ItemData) -> bool: return item in species.favorites)
	if not liked.is_empty() and randf() < 0.7:
		return liked.pick_random()
	return available.pick_random()


func customer_decides() -> void:
	# Read the price now, in case you changed it while they were looking.
	var price: int = GameState.price_of(wanted)
	var reaction: SpeciesData.Reaction = species.react(wanted, price)
	var summary: String = ""
	var color: Color = Color.WHITE
	match reaction:
		SpeciesData.Reaction.BARGAIN:
			speech.text = "Only %d? What a bargain!" % price
			summary = "Too cheap?"
			color = Color(0.45, 0.85, 1.0)
		SpeciesData.Reaction.FAIR:
			speech.text = "%d is fair. I'll take it." % price
			summary = "Fair"
			color = Color(0.5, 1.0, 0.5)
		SpeciesData.Reaction.TOO_EXPENSIVE:
			speech.text = "%d? Too expensive for me." % price
			summary = "Too expensive"
			color = Color(1.0, 0.8, 0.35)
		SpeciesData.Reaction.OUTRAGEOUS:
			speech.text = "%d?! That's robbery!" % price
			summary = "Robbery!"
			color = Color(1.0, 0.45, 0.4)

	if SpeciesData.buys(reaction):
		GameState.sell(wanted)
	for row: PriceRow in item_rows.get_children():
		if row.item == wanted:
			row.show_reaction("%s: %s" % [species.display_name, summary], color)
	next_step(Step.REACTING, seconds_reacting)


func make_request() -> void:
	var request: CustomerRequest = CustomerRequest.create(species)
	GameState.add_request(request)
	speech.text = "Can you find me %d %s? I left a note on your board." % [request.amount, request.item.display_name]
	# Give more time to read this one.
	next_step(Step.REACTING, seconds_reacting * 2.0)


func customer_leaves() -> void:
	portrait.modulate = Color.TRANSPARENT
	customer_name.text = ""
	speech.text = "Waiting for a customer..."
	next_step(Step.AWAY, seconds_between_customers)


func show_customer(new_species: SpeciesData) -> void:
	species = new_species
	portrait.modulate = species.color
	customer_name.text = species.display_name


func next_step(new_step: Step, seconds: float) -> void:
	step = new_step
	customer_timer.start(seconds)
