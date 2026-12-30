class_name Shop
extends Node2D
## Runs your shop: you put materials on sale, then serve customers at the register.

signal closed
## Something to show on the ship's message line.
signal message(text: String)

const CUSTOMER_SCENE: PackedScene = preload("res://customers/customer.tscn")

## How long the shop stays open, in seconds. 180 is 3 minutes.
## The player never sees this number.
@export var open_seconds: float = 180.0
## How long before closing the "getting late" message appears.
@export var warning_seconds: float = 25.0
## The time between two customers is random, between these two values.
@export var min_wait: float = 3.0
@export var max_wait: float = 9.0
## The species that can visit. Add your own .tres files here.
@export var species_list: Array[SpeciesData] = []

var is_open: bool = false
## What you put on sale: material -> how many.
var for_sale: Dictionary[ItemData, int] = {}
## The last thing a customer thought of each price.
var last_reactions: Dictionary[ItemData, String] = {}
var customer: Customer = null
var customers_today: int = 0
var had_request_today: bool = false
var has_warned: bool = false
var money_at_opening: int = 0

@onready var hours_timer: Timer = $HoursTimer
@onready var arrival_timer: Timer = $ArrivalTimer
@onready var register_spot: Marker2D = $RegisterSpot
@onready var door_spot: Marker2D = $DoorSpot


func _ready() -> void:
	arrival_timer.timeout.connect(_on_arrival_timer_timeout)
	hours_timer.timeout.connect(_on_hours_timer_timeout)


func _process(_delta: float) -> void:
	if is_open and not has_warned and hours_timer.time_left < warning_seconds:
		has_warned = true
		message.emit("It's getting late...")


# --- What is on sale ---

func amount_for_sale(item: ItemData) -> int:
	return for_sale.get(item, 0)


## Puts more (or less) on sale. You can't offer more than you own.
func change_amount(item: ItemData, change: int) -> void:
	var amount: int = clampi(amount_for_sale(item) + change, 0, GameState.storage.get(item, 0))
	if amount == 0:
		for_sale.erase(item)
	else:
		for_sale[item] = amount
	# Customers stop coming when the shelves are empty, so call them back.
	if is_open and customer == null and arrival_timer.is_stopped():
		wait_for_next_customer()


# --- Opening and closing ---

func open() -> void:
	is_open = true
	customers_today = 0
	had_request_today = false
	has_warned = false
	money_at_opening = GameState.money
	GameState.can_open_shop = false
	hours_timer.start(open_seconds)
	message.emit("You're open! Wait at the register for customers.")
	wait_for_next_customer()


func close() -> void:
	if not is_open:
		return
	is_open = false
	hours_timer.stop()
	arrival_timer.stop()
	for_sale.clear()
	if customer != null:
		customer.queue_free()
		customer = null
	message.emit("The shop is closed. You earned %d today." % (GameState.money - money_at_opening))
	closed.emit()


func _on_hours_timer_timeout() -> void:
	# Let the last customer finish first.
	if customer == null:
		close()


# --- Customers ---

func wait_for_next_customer() -> void:
	arrival_timer.start(randf_range(min_wait, max_wait))


func can_ask_for_something() -> bool:
	return not had_request_today and GameState.requests.size() < GameState.MAX_REQUESTS


func _on_arrival_timer_timeout() -> void:
	if for_sale.is_empty() and not can_ask_for_something():
		message.emit("Your shelves are empty. Press E at the register to add more or close.")
		return

	customers_today += 1
	customer = CUSTOMER_SCENE.instantiate()
	customer.species = species_list.pick_random()
	customer.register_position = register_spot.position
	customer.door_position = door_spot.position
	customer.arrived.connect(_on_customer_arrived)
	customer.left.connect(_on_customer_left)
	add_child(customer)


func _on_customer_arrived() -> void:
	# Once a day, a customer asks for something instead of buying.
	# It's the second one, or the first if your shelves are empty.
	if can_ask_for_something() and (customers_today >= 2 or for_sale.is_empty()):
		had_request_today = true
		customer.request = CustomerRequest.create(customer.species)
		customer.speech.text = "Could you find me %d %s?" % [customer.request.amount, customer.request.item.display_name]
	elif for_sale.is_empty():
		customer.say("Oh, nothing left?")
	else:
		customer.wanted = choose_item(customer.species)
		customer.speech.text = "%s, please! How much?" % customer.wanted.display_name


## Most customers want a favorite, when you have one on sale.
func choose_item(species: SpeciesData) -> ItemData:
	var available: Array[ItemData] = for_sale.keys()
	var liked: Array[ItemData] = available.filter(func(item: ItemData) -> bool: return item in species.favorites)
	if not liked.is_empty() and randf() < 0.7:
		return liked.pick_random()
	return available.pick_random()


func has_customer_waiting() -> bool:
	return customer != null and customer.is_waiting()


## You press E at the register while a customer is waiting.
func serve() -> void:
	if customer.request != null:
		GameState.add_request(customer.request)
		customer.say("Thank you! I left a note on your board.")
		return

	var item: ItemData = customer.wanted
	if amount_for_sale(item) == 0:
		customer.say("Oh, you don't sell it anymore?")
		return

	var price: int = GameState.price_of(item)
	var reaction: SpeciesData.Reaction = customer.species.react(item, price)
	var opinion: String = ""
	match reaction:
		SpeciesData.Reaction.BARGAIN:
			customer.say("Only %d? What a bargain!" % price, Color(0.45, 0.85, 1.0))
			opinion = "Too cheap?"
		SpeciesData.Reaction.FAIR:
			customer.say("%d is fair. I'll take it." % price, Color(0.5, 1.0, 0.5))
			opinion = "Fair"
		SpeciesData.Reaction.TOO_EXPENSIVE:
			customer.say("%d? Too expensive for me." % price, Color(1.0, 0.8, 0.35))
			opinion = "Too expensive"
		SpeciesData.Reaction.OUTRAGEOUS:
			customer.say("%d?! That's robbery!" % price, Color(1.0, 0.45, 0.4))
			opinion = "Robbery!"
	last_reactions[item] = "%s at %d: %s" % [customer.species.display_name, price, opinion]

	if SpeciesData.buys(reaction):
		GameState.sell(item)
		change_amount(item, -1)


func _on_customer_left() -> void:
	customer = null
	if hours_timer.is_stopped():
		close()
	else:
		wait_for_next_customer()
