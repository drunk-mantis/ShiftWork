extends ScrollContainer
## Make the blank space inside a scrollable staff area accept a portrait drop
var destination: String = "POOL"

func _can_drop_data(_position: Vector2, data: Variant) -> bool:
    return data is Dictionary and data.has("employee_id") and not GameState.day_approved and not GameState.week_finished

func _drop_data(_position: Vector2, data: Variant) -> void:
    GameState.move_employee(str(data["employee_id"]), destination)
