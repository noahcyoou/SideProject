class_name Shop
extends Node2D
## Runs your shop. Aliens look at the display case, take what they like,
## and line up at the register, where you serve them.

signal closed(report: DayReport)
## The 3 minutes are over. The last customers can still be inside.
signal hours_ended
## Something to show on the ship's message line.
signal message(text: String)
## Sent when the display case changes.
signal stock_changed

const CUSTOMER_SCENE: PackedScene = preload("res://customers/customer.tscn")
## After this many refusals in a row, the next visitor is one who will buy,
## if any species accepts one of your prices. It avoids long streaks of bad luck.
const MAX_REFUSALS: int = 2
const FIRST_LOOK_SPOTS: int = 3
## The line goes down, then turns right when it reaches the wall.
const LINE_TURNS_AFTER: int = 3

## How long the shop stays open, in seconds. 180 is 3 minutes.
@export var open_seconds: float = 180.0
## The time between two customers is random, between these two values.
@export var min_wait: float = 2.0
@export var max_wait: float = 7.0
## How many can be in the ship at the same time, before you upgrade the case.
@export var max_customers: int = 4
## The species that can visit. Add your own .tres files here.
@export var species_list: Array[SpeciesData] = []

var is_open: bool = false
## What is in the display case: material -> how many.
var for_sale: Dictionary[ItemData, int] = {}
## The last thing a customer thought of each price.
var last_reactions: Dictionary[ItemData, String] = {}
## Everyone in the ship.
var customers: Array[Customer] = []
## Only those lining up at the register. The first one is number 0.
var line: Array[Customer] = []
var had_request_today: bool = false
var refusals_in_a_row: int = 0
var report: DayReport = DayReport.new()

@onready var hours_timer: Timer = $HoursTimer
@onready var arrival_timer: Timer = $ArrivalTimer
@onready var register_spot: Marker2D = $RegisterSpot
@onready var door_spot: Marker2D = $DoorSpot
@onready var look_spots: Node2D = $LookSpots


func _ready() -> void:
	arrival_timer.timeout.connect(_on_arrival_timer_timeout)
	hours_timer.timeout.connect(_on_hours_timer_timeout)
	GameState.changed.connect(remove_missing_stock)


func _process(_delta: float) -> void:
	# The first in line speaks when they reach the register.
	if has_customer_waiting() and line[0].speech.text.is_empty():
		if line[0].is_asking:
			line[0].speech.text = "Hello! I need something special..."
		else:
			line[0].speech.text = "The %s, please! %d, right?" % [line[0].carrying.display_name, line[0].price]


## 0 when you open, 1 at closing time.
func day_progress() -> float:
	return 1.0 - hours_timer.time_left / open_seconds


# --- The display case ---

func amount_for_sale(item: ItemData) -> int:
	return for_sale.get(item, 0)


## What you own, minus what customers are already holding.
func amount_available(item: ItemData) -> int:
	var amount: int = GameState.storage.get(item, 0)
	for customer: Customer in customers:
		if customer.carrying == item:
			amount -= 1
	return amount


## Puts more (or less) in the case. You can't offer more than you have.
func change_amount(item: ItemData, change: int) -> void:
	var amount: int = clampi(amount_for_sale(item) + change, 0, maxi(amount_available(item), 0))
	if amount == 0:
		for_sale.erase(item)
	else:
		for_sale[item] = amount
	stock_changed.emit()
	# Customers stop coming when the case is empty, so call them back.
	if is_open and not hours_timer.is_stopped() and arrival_timer.is_stopped():
		wait_for_next_customer()


## Delivering a request can use materials that were in the case.
func remove_missing_stock() -> void:
	for item: ItemData in for_sale.keys():
		if amount_for_sale(item) > amount_available(item):
			change_amount(item, 0)


# --- Opening and closing ---

func open() -> void:
	is_open = true
	had_request_today = false
	refusals_in_a_row = 0
	report = DayReport.new()
	GameState.can_open_shop = false
	hours_timer.start(open_seconds)
	message.emit("You're open! Serve customers at the register.")
	# The first one doesn't make you wait.
	arrival_timer.start(1.0)


func close() -> void:
	if not is_open:
		return
	is_open = false
	hours_timer.stop()
	arrival_timer.stop()
	for customer: Customer in customers:
		customer.queue_free()
	customers.clear()
	line.clear()
	for_sale.clear()
	stock_changed.emit()
	message.emit("The shop is closed.")
	closed.emit(report)


func _on_hours_timer_timeout() -> void:
	hours_ended.emit()
	# Nobody else comes in, but those inside can finish.
	arrival_timer.stop()
	if customers.is_empty():
		close()
	else:
		message.emit("Closing time! Serve the last customers.")


# --- Customers ---

## Each new version of the display case lets one more alien look at once.
func extra_customers() -> int:
	return GameState.upgrade_version(GameState.DISPLAY_CASE)


func wait_for_next_customer() -> void:
	# A better case also attracts more visitors. 120 means 20% more.
	arrival_timer.start(randf_range(min_wait, max_wait) / (GameState.value_of(GameState.DISPLAY_CASE) / 100.0))


func _on_arrival_timer_timeout() -> void:
	var spot: Marker2D = find_free_spot()
	if customers.size() >= max_customers + extra_customers() or spot == null:
		wait_for_next_customer()
		return

	# Once a day, someone comes to ask for something instead of buying.
	# It's the second visitor, or the first if the case is empty.
	var is_asking: bool = (
		not had_request_today
		and GameState.requests.size() < GameState.MAX_REQUESTS
		and (report.visitors >= 1 or for_sale.is_empty())
	)
	if for_sale.is_empty() and not is_asking:
		message.emit("Your display case is empty. Add more, or close for today.")
		return

	var customer: Customer = CUSTOMER_SCENE.instantiate()
	customer.species = species_list.pick_random()
	customer.is_asking = is_asking
	if refusals_in_a_row >= MAX_REFUSALS and not is_asking:
		var buyers: Array[SpeciesData] = species_list.filter(func(species: SpeciesData) -> bool: return not affordable_items(species).is_empty())
		if buyers.is_empty():
			message.emit("Nobody accepts these prices. Lower them at the display case.")
		else:
			customer.species = buyers.pick_random()
			customer.is_sure_to_buy = true
			refusals_in_a_row = 0
	customer.target = spot.position
	customer.door_position = door_spot.position
	customer.finished_looking.connect(_on_customer_finished_looking)
	customer.gave_up.connect(_on_customer_gave_up)
	customer.left.connect(_on_customer_left)
	customers.append(customer)
	add_child(customer)

	had_request_today = had_request_today or is_asking
	report.visitors += 1
	wait_for_next_customer()


## A place in front of the glass where nobody stands, or null.
func find_free_spot() -> Marker2D:
	# The last spots are only for bigger cases.
	for spot: Marker2D in look_spots.get_children().slice(0, FIRST_LOOK_SPOTS + extra_customers()):
		var is_free: bool = true
		for customer: Customer in customers:
			if customer.target == spot.position:
				is_free = false
		if is_free:
			return spot
	return null


func _on_customer_finished_looking(customer: Customer) -> void:
	# You closed at that very moment: they are already on their way out.
	if not is_open:
		return
	if customer.is_asking:
		add_to_line(customer)
	elif for_sale.is_empty():
		customer.say_and_leave(customer.thought, "All gone?")
	else:
		decide(customer)


## The customer picks something behind the glass and thinks about the price.
func decide(customer: Customer) -> void:
	var choices: Array[ItemData] = for_sale.keys()
	if customer.is_sure_to_buy:
		var affordable: Array[ItemData] = affordable_items(customer.species)
		# It can be empty if you changed the prices while they were looking.
		if not affordable.is_empty():
			choices = affordable
	var item: ItemData = choose_item(customer.species, choices)
	var price: int = GameState.price_of(item)
	var reaction: SpeciesData.Reaction = customer.species.react(item, price)
	var opinion: String = ""
	var color: Color = Color.WHITE
	match reaction:
		SpeciesData.Reaction.BARGAIN:
			opinion = "Bargain!"
			color = Color(0.45, 0.85, 1.0)
		SpeciesData.Reaction.FAIR:
			opinion = "Fair"
			color = Color(0.5, 1.0, 0.5)
		SpeciesData.Reaction.TOO_EXPENSIVE:
			opinion = "Too much"
			color = Color(1.0, 0.8, 0.35)
		SpeciesData.Reaction.OUTRAGEOUS:
			opinion = "Robbery!"
			color = Color(1.0, 0.45, 0.4)
	last_reactions[item] = "%s at %d: %s" % [customer.species.display_name, price, opinion]

	if not SpeciesData.buys(reaction):
		report.found_too_expensive += 1
		refusals_in_a_row += 1
		customer.say_and_leave(customer.thought, opinion, color)
		stock_changed.emit()
		return

	# They keep the price they saw, even if you change it now.
	refusals_in_a_row = 0
	customer.carrying = item
	customer.price = price
	customer.thought.text = opinion
	customer.thought.modulate = color
	change_amount(item, -1)
	add_to_line(customer)


## What is in the case at a price this species accepts.
func affordable_items(species: SpeciesData) -> Array[ItemData]:
	return for_sale.keys().filter(func(item: ItemData) -> bool: return SpeciesData.buys(species.react(item, GameState.price_of(item))))


## Most customers want a favorite, when there is one to choose.
func choose_item(species: SpeciesData, available: Array[ItemData]) -> ItemData:
	var liked: Array[ItemData] = available.filter(func(item: ItemData) -> bool: return item in species.favorites)
	if not liked.is_empty() and randf() < 0.7:
		return liked.pick_random()
	return available.pick_random()


# --- The line at the register ---

func add_to_line(customer: Customer) -> void:
	line.append(customer)
	customer.join_line()
	update_line()


## Gives everyone in line their place, one behind the other.
func update_line() -> void:
	for place: int in line.size():
		var down: int = mini(place, LINE_TURNS_AFTER)
		line[place].target = register_spot.position + Vector2(32 * (place - down), 32 * down)


func has_customer_waiting() -> bool:
	return not line.is_empty() and line[0].position == register_spot.position


## You press E at the register while a customer is there.
func serve() -> void:
	var customer: Customer = line.pop_front()
	if customer.is_asking:
		var request: CustomerRequest = CustomerRequest.create(customer.species)
		GameState.add_request(request)
		report.new_requests += 1
		customer.say_and_leave(customer.speech, "Find me %d %s? See your board!" % [request.amount, request.item.display_name])
	else:
		var item: ItemData = customer.carrying
		customer.carrying = null
		GameState.sell(item, customer.price)
		report.add_sale(item, customer.price)
		customer.say_and_leave(customer.speech, "+%d  Thank you!" % customer.price, Color(0.5, 1.0, 0.5))
	update_line()


func _on_customer_gave_up(customer: Customer) -> void:
	if not is_open:
		return
	line.erase(customer)
	report.gave_up += 1
	if customer.carrying != null:
		# They put it back in the case.
		var item: ItemData = customer.carrying
		customer.carrying = null
		change_amount(item, 1)
	customer.say_and_leave(customer.speech, "This is taking too long!", Color(1.0, 0.8, 0.35))
	update_line()


func _on_customer_left(customer: Customer) -> void:
	customers.erase(customer)
	if hours_timer.is_stopped() and customers.is_empty():
		close()
