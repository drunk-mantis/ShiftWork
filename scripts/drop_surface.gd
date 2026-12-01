extends Control

@export var destination: String = "POOL"

func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
    return data is Dictionary and data.has("employee_id") and GameState.can_schedule(str(data["employee_id"]))

func _drop_data(_at_position: Vector2, data: Variant) -> void:
    GameState.move_employee(str(data["employee_id"]), destination)
