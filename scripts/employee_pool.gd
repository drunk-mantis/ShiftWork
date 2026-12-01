extends PanelContainer
## Edit layout and hint in scenes/employee_pool.tscn.
const Retro = preload("res://scripts/retro_ui.gd")
const CardScene = preload("res://scenes/employee_card.tscn")
@onready var cards: GridContainer = $Padding/Content/CardsScroll/Cards
@onready var scroll: Control = $Padding/Content/CardsScroll

func _ready() -> void:
	scroll.set("destination", "POOL")
	GameState.roster_changed.connect(refresh)
	GameState.condition_changed.connect(refresh)
	refresh()

func refresh() -> void:
	if cards == null:
		return
	Retro.clear(cards)
	var displayed: Array = GameState.zone_ids("POOL").duplicate()
	# Display only: never add Adeline to the actual roster or eligible capacity.
	if GameState.day >= 11 and GameState.day <= 12 and not displayed.has("Adeline W."):
		displayed.insert(mini(4, displayed.size()), "Adeline W.")
	for employee_id in displayed:
		var card = CardScene.instantiate()
		card.setup(str(employee_id), "POOL")
		cards.add_child(card)

func _can_drop_data(_position: Vector2, data: Variant) -> bool:
	return data is Dictionary and data.has("employee_id") and GameState.can_schedule(str(data["employee_id"]))

func _drop_data(_position: Vector2, data: Variant) -> void:
	GameState.move_employee(str(data["employee_id"]), "POOL")
